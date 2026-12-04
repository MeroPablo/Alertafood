package com.example.alertafood.f2probe

/** Dobles JVM: no certifican inicializacion ni fabricacion real de Android. */
internal fun runWorkerFactoryChecks(): Int {
    val run = "f2_09_probe_1796000000000001"
    val taskKey = "dev.fluttercommunity.workmanager.DART_TASK"
    val uniqueKey = "dev.fluttercommunity.workmanager.UNIQUE_NAME"
    val data = mapOf(taskKey to "alertafood.f2_09.probe", "payload_run" to run, "payload_stage" to "first", uniqueKey to "${run}_first", "private" to "PRIVATE_SENTINEL")
    val records = mutableListOf<Map<String, Any>>()
    val baseKeys = setOf("schema", "buildRun", "scope", "phase", "event", "code", "processId", "session", "sequence", "utcMillis", "elapsedRealtimeMillis", "uptimeMillis", "elapsedRealtimeAfterMillis", "clockSampleSpanMs")
    var passed = 0
    fun verify(name: String, body: () -> Unit) { records.clear(); body(); passed++; println("PASS $name") }
    fun logger(sink: (String, Map<String, Any>) -> Unit = { _, event -> records.add(event); Unit }) =
        NativeProbeLog(run, 123, "a".repeat(32), { 1000L }, { 500L }, { 400L }, sink)
    fun observe(values: Map<String, String?>, log: NativeProbeLog = logger()) =
        WorkerFactoryProbe { log }.observe(PROBE_WORKER_CLASS) { values[it] }

    verify("factory callback returns null with schema4 closed task event") {
        check(observe(data) == null)
        val event = records.single()
        check(event.keys == baseKeys && event["schema"] == 4)
        check(event["event"] == "worker_factory_invoked" && event["phase"] == "first" && event["scope"] == "task")
        check(!event.toString().contains("PRIVATE_SENTINEL"))
    }
    verify("factory reads only four exact native input strings") {
        val reads = mutableListOf<String>()
        val log = logger()
        WorkerFactoryProbe { log }.observe(PROBE_WORKER_CLASS) { key -> reads.add(key); data[key] }
        check(reads == listOf(taskKey, "payload_run", "payload_stage", uniqueKey))
        check(records.single().keys == baseKeys)
    }
    verify("foreign class cannot access input or logger") {
        listOf("Other", "$PROBE_WORKER_CLASS.extra", "x$PROBE_WORKER_CLASS", "").forEach {
            check(WorkerFactoryProbe { error("PRIVATE_SENTINEL") }.observe(it) { error("PRIVATE_SENTINEL") } == null)
        }
        check(records.isEmpty())
    }
    verify("foreign task stops before payload reads") {
        val log = logger()
        val reads = mutableListOf<String>()
        check(WorkerFactoryProbe { log }.observe(PROBE_WORKER_CLASS) { reads.add(it); "other" } == null)
        check(reads == listOf(taskKey) && records.isEmpty())
    }
    verify("foreign missing or malformed run phase and name are dropped") {
        listOf(
            data + ("payload_run" to "other"), data + ("payload_run" to null),
            data + ("payload_stage" to "../bad"), data + ("payload_stage" to null),
            data + (uniqueKey to "other"), data + (uniqueKey to "${run}_first\n"),
        ).forEach { check(observe(it) == null) }
        check(records.isEmpty())
    }
    verify("second phase stays isolated and null unique name keeps fallback") {
        check(observe(data + ("payload_stage" to "second") + (uniqueKey to "${run}_second")) == null)
        check(observe(data + (uniqueKey to null)) == null)
        check(records.map { it["phase"] } == listOf("second", "first"))
    }
    verify("unavailable logger cannot prevent fallback or read payload") {
        check(WorkerFactoryProbe { null }.observe(PROBE_WORKER_CLASS) { error("PRIVATE_SENTINEL") } == null)
        check(records.isEmpty())
    }
    verify("failing logger lookup cannot escape or read payload") {
        check(WorkerFactoryProbe { error("PRIVATE_SENTINEL") }.observe(PROBE_WORKER_CLASS) { error("PRIVATE_SENTINEL") } == null)
    }
    verify("failure at each input getter returns null without partial event") {
        val log = logger()
        listOf(taskKey, "payload_run", "payload_stage", uniqueKey).forEach { failing ->
            check(WorkerFactoryProbe { log }.observe(PROBE_WORKER_CLASS) { if (it == failing) error("PRIVATE_SENTINEL") else data[it] } == null)
        }
        check(records.isEmpty())
    }
    verify("failing clock cannot block fallback or invent event") {
        val log = NativeProbeLog(run, 123, "a".repeat(32), { error("PRIVATE_SENTINEL") }, { 500L }, { 400L }) { _, _ -> error("sink") }
        check(observe(data, log) == null && records.isEmpty())
    }
    verify("failing factory sink remains bounded to shared cap128") {
        var calls = 0
        val log = logger { _, _ -> calls++; error("PRIVATE_SENTINEL") }
        repeat(200) { check(observe(data, log) == null) }
        check(calls == 128)
    }
    verify("logger repeats class task and phase validation independently") {
        val log = logger()
        val input = mapOf("run" to run, "stage" to "first")
        log.workerFactoryInvoked("Other", "alertafood.f2_09.probe", input, null)
        log.workerFactoryInvoked(PROBE_WORKER_CLASS, null, input, null)
        log.workerFactoryInvoked(PROBE_WORKER_CLASS, "other", input, null)
        log.workerFactoryInvoked(PROBE_WORKER_CLASS, "alertafood.f2_09.probe", input + ("stage" to 1), null)
        check(records.isEmpty())
    }
    verify("factory cannot import reported start or claim lifecycle transitions") {
        check(observe(data + ("reportedWorkerStartUtcMillis" to "777") + ("payload_reportedWorkerStartUtcMillis" to "777")) == null)
        val log = logger()
        log.taskStatus("alertafood.f2_09.probe", mapOf("run" to run, "stage" to "first"), null, "STARTED", 100L)
        check(records.first().keys == baseKeys)
        check(records.last()["reportedWorkerStartUtcMillis"] == 100L)
        check(records.map { it["event"] } == listOf("worker_factory_invoked", "native_started"))
    }
    verify("repeated factory observations stay bounded without suppressing callback semantics") {
        val log = logger()
        repeat(200) { check(observe(data, log) == null) }
        check(records.size == 128 && records.map { it["sequence"] }.toSet().size == 128)
        check(records.all { it.keys == baseKeys && it["event"] == "worker_factory_invoked" })
    }
    println("WORKER_FACTORY_JVM_CHECKS_PASSED=$passed; synthetic callback only, no Android initialization")
    return passed
}
