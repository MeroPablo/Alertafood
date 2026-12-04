package com.example.alertafood.f2probe

/** Plugin metadata supplied by doubles, not a real WorkManager entry observation. */
internal fun runReportedStartChecks(): Int {
    val run = "f2_09_probe_1796000000000001"
    val task = "alertafood.f2_09.probe"
    val input = mapOf("run" to run, "stage" to "first", "private" to "PRIVATE_SENTINEL")
    val records = mutableListOf<Map<String, Any>>()
    val key = "reportedWorkerStartUtcMillis"
    val baseKeys = setOf("schema", "buildRun", "scope", "phase", "event", "code", "processId", "session", "sequence", "utcMillis", "elapsedRealtimeMillis", "uptimeMillis", "elapsedRealtimeAfterMillis", "clockSampleSpanMs")
    var passed = 0
    fun verify(name: String, body: () -> Unit) { records.clear(); body(); passed++; println("PASS $name") }
    fun logger(sink: (String, Map<String, Any>) -> Unit = { _, event -> records.add(event); Unit }) =
        NativeProbeLog(run, 123, "a".repeat(32), { 1000L }, { 500L }, { 400L }, sink)
    verify("schema4 STARTED adds only one closed reported timestamp field") {
        logger().taskStatus(task, input, "${run}_first", "STARTED", 100L)
        val event = records.single()
        check(event["schema"] == 4 && event["event"] == "native_started")
        check(event[key] == 100L && event["utcMillis"] == 1000L)
        check(event.keys == baseKeys + key && !event.toString().contains("PRIVATE_SENTINEL"))
    }
    verify("all other statuses omit reported start even with a positive argument") {
        val log = logger()
        listOf("SCHEDULED", "RETRYING", "COMPLETED", "FAILED", "CANCELLED", "RESCHEDULED").forEach {
            log.taskStatus(task, input, null, it, 100L)
        }
        check(records.size == 6 && records.all { it.keys == baseKeys })
    }
    verify("null zero and negative metadata omit field without dropping STARTED") {
        val log = logger()
        listOf(null, 0L, -1L, Long.MIN_VALUE).forEach { log.taskStatus(task, input, null, "STARTED", it) }
        check(records.size == 4 && records.all { it["event"] == "native_started" && it.keys == baseKeys })
    }
    verify("foreign task run phase unique name or unknown status cannot export metadata") {
        val log = logger()
        log.taskStatus("other", input, null, "STARTED", 100L)
        log.taskStatus(task, input + ("run" to "other"), null, "STARTED", 100L)
        log.taskStatus(task, input + ("stage" to "../bad"), null, "STARTED", 100L)
        log.taskStatus(task, input, "other", "STARTED", 100L)
        log.taskStatus(task, input, null, "UNKNOWN", 100L)
        log.taskStatus(task, null, null, "STARTED", 100L)
        check(records.isEmpty())
    }
    verify("payload cannot supply or override plugin reported metadata") {
        val log = logger()
        log.taskStatus(task, input + (key to 777L), null, "STARTED")
        log.taskStatus(task, input + (key to 777L), null, "STARTED", 100L)
        check(key !in records.first() && records.last()[key] == 100L)
        check(records.none { it.toString().contains("PRIVATE_SENTINEL") })
    }
    verify("second phase remains isolated with null unique name supported") {
        logger().taskStatus(task, input + ("stage" to "second"), null, "STARTED", 100L)
        check(records.single()["phase"] == "second" && records.single()["scope"] == "task")
        check(records.single()[key] == 100L)
    }
    verify("future equal and very large wall times are retained without derived duration") {
        val log = logger()
        listOf(1000L, 2000L, Long.MAX_VALUE).forEach { log.taskStatus(task, input, null, "STARTED", it) }
        check(records.map { it[key] } == listOf(1000L, 2000L, Long.MAX_VALUE))
        check(records.all { it.keys == baseKeys + key })
        check(records.none { "duration" in it || "cause" in it || "delivered" in it || "clockAdjusted" in it })
    }
    verify("build looper and exception events keep base contract without metadata") {
        val log = logger()
        log.applicationStarted()
        log.mainLoopEvent(LoopEvent(LoopStep.STARTED))
        log.exception(task, input, null, false)
        check(records.size == 3 && records.all { it["schema"] == 4 && it.keys == baseKeys })
    }
    verify("metadata does not bypass event cap or retry a failed sink") {
        var calls = 0
        val log = logger { _, _ -> calls++; error("PRIVATE_SENTINEL") }
        repeat(200) { log.taskStatus(task, input, null, "STARTED", 100L) }
        check(calls == 128)
    }
    verify("failing clock still cannot propagate or invent a reported event") {
        var calls = 0
        val log = NativeProbeLog(run, 123, "a".repeat(32), { error("PRIVATE_SENTINEL") }, { 500L }, { 400L }) { _, _ -> calls++ }
        check(log.taskStatus(task, input, null, "STARTED", 100L) == "first")
        check(calls == 0)
    }
    println("REPORTED_START_JVM_CHECKS_PASSED=$passed; synthetic metadata only")
    return passed
}
