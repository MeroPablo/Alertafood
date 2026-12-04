package com.example.alertafood.f2probe

internal const val PROBE_WORKER_CLASS = "dev.fluttercommunity.workmanager.BackgroundWorker"

/** Contrato puro. Lee solo cuatro strings conocidos, no decodifica ni exporta payloads. */
internal class WorkerFactoryProbe(private val log: () -> NativeProbeLog?) {
    fun observe(workerClass: String, readString: (String) -> String?): Nothing? {
        try {
            if (workerClass != PROBE_WORKER_CLASS) return null
            val logger = log() ?: return null
            val task = readString("dev.fluttercommunity.workmanager.DART_TASK")
            if (task != "alertafood.f2_09.probe") return null
            val input = mapOf("run" to readString("payload_run"), "stage" to readString("payload_stage"))
            val uniqueName = readString("dev.fluttercommunity.workmanager.UNIQUE_NAME")
            logger.workerFactoryInvoked(workerClass, task, input, uniqueName)
        } catch (_: Exception) { /* Nunca impedir fallback ni exportar errores. */ }
        return null // No fabrica, envuelve, inicia ni reutiliza ningun worker.
    }
}
