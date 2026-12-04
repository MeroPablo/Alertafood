package com.example.alertafood.f2probe

import android.content.Context
import androidx.work.ListenableWorker
import androidx.work.WorkerFactory
import androidx.work.WorkerParameters

/** Solo diagnostico: null preserva la construccion por reflexion de WorkManager. */
internal class ProbeWorkerFactory(log: () -> NativeProbeLog?) : WorkerFactory() {
    private val probe = WorkerFactoryProbe(log)

    override fun createWorker(
        appContext: Context,
        workerClassName: String,
        workerParameters: WorkerParameters,
    ): ListenableWorker? = probe.observe(workerClassName) { key ->
        workerParameters.inputData.getString(key)
    }
}
