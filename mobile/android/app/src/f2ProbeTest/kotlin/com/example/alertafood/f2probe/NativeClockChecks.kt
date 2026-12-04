package com.example.alertafood.f2probe

/** Relojes falsos: no prueba suspension real de Android ni clasifica causas. */
internal fun runNativeClockChecks(): Int {
    val run = "f2_09_probe_1796000000000001"
    var passed = 0
    fun verify(name: String, body: () -> Unit) { body(); passed++; println("PASS $name") }
    fun log(elapsed: () -> Long, uptime: () -> Long, sink: (String, Map<String, Any>) -> Unit) =
        NativeProbeLog(run, 123, "a".repeat(32), { 1000L }, elapsed, uptime, sink)
    verify("clock schema v4 brackets uptime without extra private fields") {
        val records = mutableListOf<Map<String, Any>>()
        val times = ArrayDeque(listOf(500L, 502L))
        log({ times.removeFirst() }, { 400L }) { _, event -> records.add(event) }.applicationStarted()
        val event = records.single()
        check(event["schema"] == 4 && event["elapsedRealtimeMillis"] == 500L)
        check(event["uptimeMillis"] == 400L && event["elapsedRealtimeAfterMillis"] == 502L)
        check(event["clockSampleSpanMs"] == 2L && event["scope"] == "build")
        check(event.keys == setOf("schema", "buildRun", "scope", "phase", "event", "code", "processId", "session", "sequence", "utcMillis", "elapsedRealtimeMillis", "uptimeMillis", "elapsedRealtimeAfterMillis", "clockSampleSpanMs"))
    }
    verify("read order is elapsed before, uptime, elapsed after") {
        val order = mutableListOf<String>()
        log({ order.add("elapsed"); 500L }, { order.add("uptime"); 400L }) { _, _ -> order.add("sink") }.applicationStarted()
        check(order == listOf("elapsed", "uptime", "elapsed", "sink"))
    }
    verify("uptime may legitimately exceed first elapsed sample") {
        val times = ArrayDeque(listOf(100L, 102L))
        var count = 0
        log({ times.removeFirst() }, { 101L }) { _, _ -> count++ }.applicationStarted()
        check(count == 1)
    }
    verify("negative and inconsistent samples are dropped without retry") {
        for (values in listOf(listOf(-1L, 0L, 0L), listOf(500L, -1L, 501L), listOf(500L, 600L, 501L), listOf(500L, 400L, 499L))) {
            val times = ArrayDeque(listOf(values[0], values[2]))
            var count = 0
            log({ times.removeFirst() }, { values[1] }) { _, _ -> count++ }.applicationStarted()
            check(count == 0)
        }
    }
    verify("uptime or second elapsed failure cannot escape to worker") {
        var count = 0
        log({ 500L }, { error("PRIVATE_UPTIME") }) { _, _ -> count++ }.applicationStarted()
        var reads = 0
        log({ if (++reads == 2) error("PRIVATE_ELAPSED") else 500L }, { 400L }) { _, _ -> count++ }.applicationStarted()
        check(count == 0)
    }
    verify("simulated device sleep affects elapsed but not uptime") {
        var elapsed = 1000L; var uptime = 900L
        val records = mutableListOf<Map<String, Any>>()
        val logger = log({ elapsed }, { uptime }) { _, event -> records.add(event) }
        logger.applicationStarted()
        elapsed += 600_000; uptime += 1000
        logger.mainLoopEvent(LoopEvent(LoopStep.STOPPED, reason = LoopStop.DEADLINE))
        check(records.size == 2)
        check((records.last()["elapsedRealtimeMillis"] as Long) - (records.first()["elapsedRealtimeMillis"] as Long) == 600_000L)
        check((records.last()["uptimeMillis"] as Long) - (records.first()["uptimeMillis"] as Long) == 1000L)
        check(records.none { "cause" in it || "suspended" in it || "delivered" in it })
    }
    verify("simulated awake delay advances both clocks without classifying process") {
        var elapsed = 1000L; var uptime = 900L
        val records = mutableListOf<Map<String, Any>>()
        val logger = log({ elapsed }, { uptime }) { _, event -> records.add(event) }
        logger.applicationStarted(); elapsed += 600_000; uptime += 600_000
        logger.mainLoopEvent(LoopEvent(LoopStep.STOPPED, reason = LoopStop.DEADLINE))
        check(records.last()["uptimeMillis"] == 600900L && records.last()["elapsedRealtimeMillis"] == 601000L)
        check(records.none { "cause" in it || "frozen" in it })
    }
    verify("large sampling window remains explicit rather than exact timestamp claim") {
        val times = ArrayDeque(listOf(100L, 100_100L))
        var event: Map<String, Any>? = null
        log({ times.removeFirst() }, { 1000L }) { _, values -> event = values }.applicationStarted()
        check(event?.get("clockSampleSpanMs") == 100_000L)
    }
    verify("sink failures stay bounded with the extra clock reads") {
        var calls = 0
        val logger = log({ 500L }, { 400L }) { _, _ -> calls++; error("PRIVATE_SINK") }
        repeat(200) { logger.applicationStarted() }
        check(calls == 128)
    }
    println("NATIVE_CLOCK_JVM_CHECKS_PASSED=$passed; synthetic clocks only")
    return passed
}
