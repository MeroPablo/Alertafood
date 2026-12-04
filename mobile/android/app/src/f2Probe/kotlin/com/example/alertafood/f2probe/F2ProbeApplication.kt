package com.example.alertafood.f2probe

import android.app.Application
import android.content.Context
import android.os.Process
import android.os.SystemClock
import androidx.work.Configuration
import com.example.alertafood.BuildConfig
import dev.fluttercommunity.workmanager.TaskDebugInfo
import dev.fluttercommunity.workmanager.TaskResult
import dev.fluttercommunity.workmanager.WorkmanagerDebug
import dev.fluttercommunity.workmanager.pigeon.TaskStatus
import org.json.JSONObject
import java.io.File
import java.util.UUID
import java.util.concurrent.ArrayBlockingQueue
import java.util.concurrent.ThreadPoolExecutor
import java.util.concurrent.TimeUnit

/** Solo opt-in debug/manual: instala el handler antes de crear motores Flutter. */
class F2ProbeApplication : Application(), Configuration.Provider {
    @Volatile private var probeLog: NativeProbeLog? = null

    // No WorkManager.initialize: getInstance(context) usa el Provider bajo demanda.
    // lazy sincronizado conserva UNA configuracion incluso ante llamadas concurrentes.
    override val workManagerConfiguration: Configuration by lazy {
        Configuration.Builder().setWorkerFactory(ProbeWorkerFactory { probeLog }).build()
    }

    override fun onCreate() {
        super.onCreate()
        try {
            val run = BuildConfig.F2_PROBE_RUN
            val folder = File(codeCacheDir, "f2_09_native")
            val files = NativeProbeFiles(folder, run)
            val executor = ThreadPoolExecutor(1, 1, 10, TimeUnit.SECONDS,
                ArrayBlockingQueue(64), { runnable -> Thread(runnable, "f2-probe-log").apply { isDaemon = true } },
                ThreadPoolExecutor.DiscardPolicy()).apply { allowCoreThreadTimeOut(true) }
            val log = NativeProbeLog(run, Process.myPid(), UUID.randomUUID().toString().replace("-", ""),
                System::currentTimeMillis, SystemClock::elapsedRealtime, SystemClock::uptimeMillis) { name, values ->
                executor.execute {
                    try {
                        files.write(name, JSONObject(values).toString().toByteArray(Charsets.UTF_8))
                    } catch (_: Exception) { /* Conservar parciales; no borrar ni propagar. */ }
                }
            }
            probeLog = log
            val looperProbe = AndroidMainLoopProbe(this, log)
            WorkmanagerDebug.setCurrent(object : WorkmanagerDebug() {
                override fun onTaskStatusUpdate(context: Context, taskInfo: TaskDebugInfo, status: TaskStatus, result: TaskResult?) {
                    try {
                        val reportedStart = if (status == TaskStatus.STARTED) taskInfo.startTime else null
                        val phase = log.taskStatus(taskInfo.taskName, taskInfo.inputData, taskInfo.uniqueName, status.name, reportedStart)
                        if (phase == "first" && status == TaskStatus.SCHEDULED) looperProbe.start()
                    }
                    catch (_: Exception) { /* No afectar el callback. */ }
                }
                override fun onExceptionEncountered(context: Context, taskInfo: TaskDebugInfo?, exception: Throwable) {
                    try { log.exception(taskInfo?.taskName, taskInfo?.inputData, taskInfo?.uniqueName, exception is IllegalStateException) }
                    catch (_: Exception) { /* Nunca persistir excepcion/message/stack. */ }
                }
            })
            log.applicationStarted() // Scope build: no acredita inicio de tarea.
        } catch (_: Exception) { /* El logger no debe impedir el arranque. */ }
    }
}
