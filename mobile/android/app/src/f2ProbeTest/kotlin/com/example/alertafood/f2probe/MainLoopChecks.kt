package com.example.alertafood.f2probe

private class LoopFixture(supported: Boolean = true) {
    var time = 1_000L
    var cancelled = 0
    var rejectSync = false
    var throwPost = false
    var throwClock = false
    var throwSink = false
    var throwCancel = false
    var postCostMs = 0L
    val events = mutableListOf<LoopEvent>()
    val callbacks = mutableListOf<Pair<LoopLane, () -> Unit>>()
    val probe = MainLoopProbe(supported,
        clock = { if (throwClock) error("PRIVATE_CLOCK"); time },
        post = { lane, callback ->
            if (throwPost) error("PRIVATE_POST")
            if (lane == LoopLane.SYNC && rejectSync) false
            else { callbacks.add(lane to callback); time += postCostMs; true }
        },
        cancelOwn = { cancelled++; if (throwCancel) error("PRIVATE_CANCEL") },
        sink = { if (throwSink) error("PRIVATE_SINK"); events.add(it) },
    )
    fun received(lane: LoopLane) = events.filter { it.step == LoopStep.RECEIVED && it.lane == lane }
}

internal fun runMainLoopChecks(): Int {
    var passed = 0
    fun verify(name: String, body: () -> Unit) { body(); passed++; println("PASS $name") }
    verify("idle tick and initial resumed do not arm or consume probe") {
        val f = LoopFixture()
        f.probe.tick(); f.probe.stop(LoopStop.ACTIVITY_RESUMED)
        check(f.events.isEmpty() && f.cancelled == 0 && f.probe.start())
    }
    verify("unsupported capability recorded once, no posting or restart") {
        val f = LoopFixture(false)
        check(!f.probe.start() && !f.probe.start())
        f.probe.tick()
        check(f.events.single().step == LoopStep.UNSUPPORTED && f.callbacks.isEmpty() && f.cancelled == 1)
    }
    verify("one arm only, paired lanes preserve send and receive timing") {
        val f = LoopFixture()
        check(f.probe.start() && !f.probe.start()); f.probe.tick()
        check(f.callbacks.map { it.first } == listOf(LoopLane.SYNC, LoopLane.ASYNC))
        f.time += 20; f.callbacks[1].second()
        f.time += 180; f.callbacks[0].second()
        check(f.received(LoopLane.ASYNC).single().let { it.pair == 1 && it.sentAtMs == 1000L && it.receivedAtMs == 1020L })
        check(f.received(LoopLane.SYNC).single().receivedAtMs == 1200L)
    }
    verify("delayed sync is observable without inferring scheduler state") {
        val f = LoopFixture(); f.probe.start(); f.probe.tick()
        f.callbacks[1].second()
        f.time += 90_000; f.callbacks[0].second()
        check(f.received(LoopLane.ASYNC).size == 1 && f.received(LoopLane.SYNC).size == 1)
        check(f.received(LoopLane.SYNC).single().receivedAtMs!! - f.received(LoopLane.SYNC).single().sentAtMs!! == 90_000L)
    }
    verify("each lane captures its own send instant and rechecks deadline") {
        val f = LoopFixture(); f.postCostMs = 7; f.probe.start(); f.probe.tick()
        val sends = f.events.filter { it.step == LoopStep.SENT }
        check(sends.map { it.sentAtMs } == listOf(1000L, 1007L))
        val g = LoopFixture(); g.postCostMs = 150_000; g.probe.start(); g.probe.tick()
        check(g.callbacks.size == 1 && g.events.last().reason == LoopStop.DEADLINE)
    }
    verify("no burst after late tick or concurrent repeated ticks") {
        val f = LoopFixture(); f.probe.start(); f.probe.tick()
        f.time += 100_000
        val threads = (1..8).map { Thread { f.probe.tick() } }
        threads.forEach { it.start() }; threads.forEach { it.join() }
        check(f.callbacks.size == 4)
    }
    verify("at most twelve pairs, no unbounded pending callbacks") {
        val f = LoopFixture(); f.probe.start()
        repeat(15) { f.probe.tick(); f.time += 10_000 }
        check(f.callbacks.size == 24)
        check(f.events.filter { it.step == LoopStep.SENT }.map { it.pair }.toSet() == (1..12).toSet())
        f.probe.tick()
        check(f.events.last().reason == LoopStop.DEADLINE && f.cancelled == 1)
    }
    verify("deadline rejects callback even if timer never ran again") {
        val f = LoopFixture(); f.probe.start(); f.probe.tick()
        f.time += 150_000; f.callbacks[1].second()
        check(f.events.none { it.step == LoopStep.RECEIVED })
        check(f.events.last().reason == LoopStop.DEADLINE && f.cancelled == 1)
    }
    verify("reopen cancels once, ignores late or duplicate callbacks") {
        val f = LoopFixture(); f.probe.start(); f.probe.tick()
        f.callbacks[1].second(); f.callbacks[1].second()
        check(f.received(LoopLane.ASYNC).size == 1)
        f.probe.stop(LoopStop.ACTIVITY_RESUMED)
        val count = f.events.size
        f.callbacks.forEach { it.second() }; f.probe.tick(); f.probe.stop(LoopStop.ACTIVITY_RESUMED)
        check(f.events.size == count && f.cancelled == 1 && !f.probe.start())
    }
    verify("cancel port failure still suppresses late events") {
        val f = LoopFixture(); f.probe.start(); f.probe.tick(); f.throwCancel = true
        f.probe.stop(LoopStop.ACTIVITY_RESUMED)
        val count = f.events.size; f.callbacks.forEach { it.second() }
        check(f.events.size == count)
    }
    verify("rejected post is not acceptance or receipt") {
        val f = LoopFixture(); f.rejectSync = true; f.probe.start(); f.probe.tick()
        check(f.events.any { it.step == LoopStep.POST_REJECTED && it.lane == LoopLane.SYNC })
        check(f.events.none { it.step == LoopStep.POSTED && it.lane == LoopLane.SYNC })
        check(f.callbacks.single().first == LoopLane.ASYNC)
    }
    verify("throwing post closes without leaking exception text") {
        val f = LoopFixture(); f.throwPost = true; f.probe.start(); f.probe.tick()
        check(f.events.last().reason == LoopStop.POST_FAILED && f.cancelled == 1)
        check(!f.events.toString().contains("PRIVATE"))
    }
    verify("failed and backwards clock close without posting") {
        val f = LoopFixture(); f.probe.start(); f.time = 999; f.probe.tick()
        check(f.events.last().reason == LoopStop.CLOCK_FAILED && f.callbacks.isEmpty())
        val g = LoopFixture(); g.throwClock = true
        check(!g.probe.start() && g.cancelled == 1)
    }
    verify("sink failure cannot bypass pair cap or cancellation") {
        val f = LoopFixture(); f.throwSink = true; check(f.probe.start())
        repeat(16) { f.probe.tick(); f.time += 10_000 }
        check(f.callbacks.size == 24 && f.cancelled == 1)
    }
    verify("timer scheduling failure cancels pending probe") {
        val f = LoopFixture(); f.probe.start(); f.probe.stop(LoopStop.TIMER_FAILED); f.probe.tick()
        check(f.events.last().reason == LoopStop.TIMER_FAILED && f.callbacks.isEmpty() && f.cancelled == 1)
    }
    verify("closed looper contract stays build-scoped and validates fields") {
        val events = mutableListOf<Map<String, Any>>()
        val log = NativeProbeLog("f2_09_probe_1796000000000001", 1, "a".repeat(32), { 1000 }, { 500 }, { 400 }) { _, event -> events.add(event) }
        log.mainLoopEvent(LoopEvent(LoopStep.RECEIVED, 1, LoopLane.SYNC, 100, 500))
        check(events.single()["delayMs"] == 400L && events.single()["scope"] == "build" && events.single()["phase"] == "unassigned")
        check(events.single()["probeLane"] == "sync")
        log.mainLoopEvent(LoopEvent(LoopStep.RECEIVED, 13, LoopLane.SYNC, 100, 500))
        log.mainLoopEvent(LoopEvent(LoopStep.RECEIVED, 1, LoopLane.SYNC, 500, 100))
        log.mainLoopEvent(LoopEvent(LoopStep.SENT, 1, LoopLane.SYNC, 100, 500))
        log.mainLoopEvent(LoopEvent(LoopStep.STOPPED))
        check(events.size == 1)
        log.mainLoopEvent(LoopEvent(LoopStep.STOPPED, reason = LoopStop.ACTIVITY_RESUMED))
        check(events.last()["stopReason"] == "activity_resumed")
    }
    verify("only validated first task phase can arm adapter") {
        val log = NativeProbeLog("f2_09_probe_1796000000000001", 1, "a".repeat(32), { 1000 }, { 500 }, { 400 }) { _, _ -> }
        check(log.taskStatus("other", null, null, "SCHEDULED") == null)
        check(log.taskStatus("alertafood.f2_09.probe", mapOf("run" to "f2_09_probe_1796000000000001", "stage" to "second"), null, "SCHEDULED") == "second")
        check(log.taskStatus("alertafood.f2_09.probe", mapOf("run" to "f2_09_probe_1796000000000001", "stage" to "first"), null, "SCHEDULED") == "first")
    }
    println("LOOPER_JVM_CHECKS_PASSED=$passed; fake clocks/queues only")
    return passed
}
