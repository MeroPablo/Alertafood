package com.example.alertafood.f2probe

import android.app.Activity
import android.app.Application
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit

/** Adaptador exclusivo debug. API26/27 declara UNSUPPORTED, sin reflexion. */
internal class AndroidMainLoopProbe(application: Application, log: NativeProbeLog) : Application.ActivityLifecycleCallbacks {
    private val token = Any()
    private val sync = Handler(Looper.getMainLooper())
    private val async = if (Build.VERSION.SDK_INT >= 28) Handler.createAsync(Looper.getMainLooper()) else null
    private val timer = Executors.newSingleThreadScheduledExecutor { runnable ->
        Thread(runnable, "f2-looper-timer").apply { isDaemon = true }
    }
    private val probe = MainLoopProbe(async != null, SystemClock::elapsedRealtime,
        post = { lane, callback ->
            val handler = if (lane == LoopLane.SYNC) sync else async
            handler?.postAtTime(Runnable { callback() }, token, SystemClock.uptimeMillis()) ?: false
        },
        cancelOwn = {
            sync.removeCallbacksAndMessages(token)
            async?.removeCallbacksAndMessages(token)
            timer.shutdownNow()
            application.unregisterActivityLifecycleCallbacks(this)
        },
        sink = log::mainLoopEvent,
    )

    init { application.registerActivityLifecycleCallbacks(this) }

    fun start() {
        if (!probe.start()) return
        try {
            timer.scheduleWithFixedDelay({ probe.tick() }, 0, 10, TimeUnit.SECONDS)
        } catch (_: Exception) { probe.stop(LoopStop.TIMER_FAILED) }
    }

    override fun onActivityResumed(activity: Activity) { probe.stop(LoopStop.ACTIVITY_RESUMED) }
    override fun onActivityCreated(activity: Activity, state: Bundle?) {}
    override fun onActivityStarted(activity: Activity) {}
    override fun onActivityPaused(activity: Activity) {}
    override fun onActivityStopped(activity: Activity) {}
    override fun onActivitySaveInstanceState(activity: Activity, state: Bundle) {}
    override fun onActivityDestroyed(activity: Activity) {}
}
