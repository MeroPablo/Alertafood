package com.example.alertafood.f2probe

/** Contrato puro: nunca serializa payloads, mensajes de error ni inventario. */
internal class NativeProbeLog(
    private val run: String,
    private val processId: Int,
    private val session: String,
    private val utcMillis: () -> Long,
    private val monotonicMillis: () -> Long,
    private val uptimeMillis: () -> Long,
    private val sink: (String, Map<String, Any>) -> Unit,
) {
    private var sequence = 0
    init {
        require(Regex("f2_09_probe_[1-9][0-9]{12,19}").matches(run))
        require(processId > 0 && Regex("[a-f0-9]{32}").matches(session))
    }

    @Synchronized
    fun applicationStarted() = record("application_started", null, "ok")

    @Synchronized
    fun workerFactoryInvoked(workerClass: String, task: String?, input: Map<String, Any?>?, uniqueName: String?) {
        if (workerClass != PROBE_WORKER_CLASS || task == null) return
        val phase = phase(task, input, uniqueName) ?: return
        record("worker_factory_invoked", phase, "ok") // No significa construido/RUNNING/startWork.
    }

    @Synchronized
    fun taskStatus(task: String, input: Map<String, Any?>?, uniqueName: String?, status: String, reportedStartUtcMillis: Long? = null): String? {
        val phase = phase(task, input, uniqueName) ?: return null
        val event = when (status) {
            "SCHEDULED" -> "native_scheduled"
            "STARTED" -> "native_started"
            "COMPLETED" -> "native_completed"
            "FAILED" -> "native_failed"
            "CANCELLED" -> "native_cancelled"
            "RETRYING" -> "native_retrying"
            "RESCHEDULED" -> "native_rescheduled"
            else -> return null
        }
        // Metadata retrospectiva del plugin, solo STARTED; nunca del payload ni SCHEDULED.
        // No comparar con utc actual: un ajuste del reloj civil puede invertir el orden.
        val extra = if (status == "STARTED" && reportedStartUtcMillis != null && reportedStartUtcMillis > 0) {
            mapOf<String, Any>("reportedWorkerStartUtcMillis" to reportedStartUtcMillis)
        } else emptyMap()
        record(event, phase, "ok", extra) // COMPLETED no equivale a entrega de aviso.
        return phase
    }

    @Synchronized
    fun mainLoopEvent(value: LoopEvent) {
        val message = value.step in setOf(LoopStep.SENT, LoopStep.POSTED, LoopStep.RECEIVED, LoopStep.POST_REJECTED)
        val extra = linkedMapOf<String, Any>()
        if (message) {
            if (value.pair !in 1..12 || value.lane == null || value.sentAtMs == null || value.sentAtMs < 0 || value.reason != null) return
            if (value.step == LoopStep.RECEIVED) {
                val received = value.receivedAtMs ?: return
                if (received < value.sentAtMs) return
                extra["receivedElapsedMs"] = received
                extra["delayMs"] = received - value.sentAtMs
            } else if (value.receivedAtMs != null) return
            extra["probePair"] = value.pair
            extra["probeLane"] = value.lane.name.lowercase()
            extra["sentElapsedMs"] = value.sentAtMs
        } else {
            if (value.pair != 0 || value.lane != null || value.sentAtMs != null || value.receivedAtMs != null) return
            if (value.step == LoopStep.STOPPED) extra["stopReason"] = (value.reason ?: return).name.lowercase()
            else if (value.reason != null) return
        }
        record("looper_${value.step.name.lowercase()}", null, "ok", extra)
    }

    @Synchronized
    fun exception(task: String?, input: Map<String, Any?>?, uniqueName: String?, invalidState: Boolean) {
        val phase = task?.let { phase(it, input, uniqueName) }
        // Sin identidad valida: scope build, NUNCA atribuir a una tarea.
        record("native_exception", phase, if (invalidState) "invalid_state" else "native_error")
    }

    private fun phase(task: String, input: Map<String, Any?>?, uniqueName: String?): String? {
        if (task != "alertafood.f2_09.probe" || input?.get("run") != run) return null
        val phase = input["stage"] as? String ?: return null
        if (phase !in setOf("first", "second") || (uniqueName != null && uniqueName != "${run}_$phase")) return null
        return phase
    }

    private fun record(event: String, phase: String?, code: String, extra: Map<String, Any> = emptyMap()) {
        if (sequence >= 128) return
        val current = ++sequence
        try {
            val utc = utcMillis()
            val monotonic = monotonicMillis()
            // Lecturas secuenciales: uptime queda acotado entre ambas muestras
            // elapsedRealtime. No exigir uptime <= primera lectura (puede avanzar).
            val uptime = uptimeMillis()
            val after = monotonicMillis()
            if (utc <= 0 || monotonic < 0 || uptime < 0 || after < monotonic || uptime > after) return
            sink("${run}_native_${processId}_${session}_${current}_$event.json", linkedMapOf(
                "schema" to 4, "buildRun" to run,
                "scope" to if (phase == null) "build" else "task",
                "phase" to (phase ?: "unassigned"), "event" to event, "code" to code,
                "processId" to processId, "session" to session, "sequence" to current,
                "utcMillis" to utc, "elapsedRealtimeMillis" to monotonic,
                "uptimeMillis" to uptime, "elapsedRealtimeAfterMillis" to after,
                "clockSampleSpanMs" to after - monotonic,
            ) + extra)
        } catch (_: Exception) { /* Best effort, sin reintentos del worker. */ }
    }
}
