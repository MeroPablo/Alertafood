package com.example.alertafood.f2probe

internal enum class LoopLane { SYNC, ASYNC }
internal enum class LoopStep { STARTED, UNSUPPORTED, SENT, POSTED, RECEIVED, POST_REJECTED, STOPPED }
internal enum class LoopStop { DEADLINE, ACTIVITY_RESUMED, CLOCK_FAILED, POST_FAILED, TIMER_FAILED }
internal data class LoopEvent(
    val step: LoopStep,
    val pair: Int = 0,
    val lane: LoopLane? = null,
    val sentAtMs: Long? = null,
    val receivedAtMs: Long? = null,
    val reason: LoopStop? = null,
)

/** Sondas propias solamente: nunca modifica la cola ajena ni el worker. */
internal class MainLoopProbe(
    private val supported: Boolean,
    private val clock: () -> Long,
    private val post: (LoopLane, () -> Unit) -> Boolean,
    private val cancelOwn: () -> Unit,
    private val sink: (LoopEvent) -> Unit,
) {
    private var begun = false
    private var active = false
    private var startedAt = 0L
    private var previousTime = 0L
    private var pairs = 0
    private var lastPairAt = 0L
    private val pending = mutableSetOf<Pair<Int, LoopLane>>()

    @Synchronized
    fun start(): Boolean {
        if (begun) return false
        begun = true
        if (!supported) {
            emit(LoopEvent(LoopStep.UNSUPPORTED))
            cancel()
            return false
        }
        active = true
        val now = now() ?: return false
        startedAt = now
        emit(LoopEvent(LoopStep.STARTED))
        return true
    }

    @Synchronized
    fun tick() {
        if (!active) return
        val time = now() ?: return
        if (time - startedAt >= 150_000) { stop(LoopStop.DEADLINE); return }
        if (pairs >= 12) return
        // Como maximo una pareja por 10s; nunca recuperar ticks con una rafaga.
        if (pairs > 0 && time - lastPairAt < 10_000L) return
        val pair = ++pairs
        lastPairAt = time
        for (lane in LoopLane.entries) {
            if (!active) break
            val sent = now() ?: break
            if (sent - startedAt >= 150_000) { stop(LoopStop.DEADLINE); break }
            pending.add(pair to lane)
            emit(LoopEvent(LoopStep.SENT, pair, lane, sent)) // Instante por lane, no compartido por pareja.
            try {
                if (post(lane) { receive(pair, lane, sent) }) {
                    emit(LoopEvent(LoopStep.POSTED, pair, lane, sent))
                } else {
                    pending.remove(pair to lane)
                    emit(LoopEvent(LoopStep.POST_REJECTED, pair, lane, sent))
                }
            } catch (_: Exception) { stop(LoopStop.POST_FAILED) }
        }
    }

    @Synchronized
    private fun receive(pair: Int, lane: LoopLane, sent: Long) {
        if (!active || !pending.remove(pair to lane)) return
        val time = now() ?: return
        if (time - startedAt >= 150_000) { stop(LoopStop.DEADLINE); return }
        emit(LoopEvent(LoopStep.RECEIVED, pair, lane, sent, time))
    }

    @Synchronized
    fun stop(reason: LoopStop) {
        if (!active) return // El primer resumed, previo al armado, no consume la sonda.
        active = false
        pending.clear()
        cancel()
        emit(LoopEvent(LoopStep.STOPPED, reason = reason))
    }

    private fun now(): Long? = try {
        val value = clock()
        if (value < previousTime || value < 0) { stop(LoopStop.CLOCK_FAILED); null }
        else { previousTime = value; value }
    } catch (_: Exception) { stop(LoopStop.CLOCK_FAILED); null }

    private fun emit(event: LoopEvent) {
        try { sink(event) } catch (_: Exception) { /* Sin excepciones ni reintentos. */ }
    }
    private fun cancel() {
        try { cancelOwn() } catch (_: Exception) { /* receive descarta callbacks tardios. */ }
    }
}
