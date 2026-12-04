package com.example.alertafood.f2probe

import java.util.Collections
import java.nio.file.Files

/** Checks JVM sin framework ni plugins Android. No se incluyen en el APK. */
fun main() {
    val run = "f2_09_probe_1796000000000001"
    val task = "alertafood.f2_09.probe"
    val input = mapOf("run" to run, "stage" to "first", "private" to "NO_EXPORTAR")
    val recorded = Collections.synchronizedList(mutableListOf<Pair<String, Map<String, Any>>>())
    var passed = 0
    fun verify(name: String, body: () -> Unit) { recorded.clear(); body(); passed++; println("PASS $name") }
    fun logger(sink: (String, Map<String, Any>) -> Unit = { name, event -> recorded.add(name to event); Unit }) =
        NativeProbeLog(run, 123, "a".repeat(32), { 1000L }, { 500L }, { 400L }, sink)
    verify("build event is not a task") {
        logger().applicationStarted()
        check(recorded.single().second["scope"] == "build")
        check(recorded.single().second["phase"] == "unassigned")
    }
    verify("all supported states, closed fields, no payload") {
        val log = logger()
        listOf("SCHEDULED", "STARTED", "COMPLETED", "FAILED", "CANCELLED", "RETRYING", "RESCHEDULED").forEach {
            log.taskStatus(task, input, "${run}_first", it)
        }
        check(recorded.size == 7)
        check(recorded.all { it.second.keys == setOf("schema", "buildRun", "scope", "phase", "event", "code", "processId", "session", "sequence", "utcMillis", "elapsedRealtimeMillis", "uptimeMillis", "elapsedRealtimeAfterMillis", "clockSampleSpanMs") })
        check(recorded.none { it.toString().contains("NO_EXPORTAR") })
        check(recorded.map { it.first }.toSet().size == 7)
    }
    verify("foreign task run phase unique name and unknown status dropped") {
        val log = logger()
        log.taskStatus("other", input, null, "STARTED")
        log.taskStatus(task, mapOf("run" to "other", "stage" to "first"), null, "STARTED")
        log.taskStatus(task, mapOf("run" to run, "stage" to "../bad"), null, "STARTED")
        log.taskStatus(task, input, "other", "STARTED")
        log.taskStatus(task, input, null, "UNKNOWN")
        log.taskStatus(task, null, null, "STARTED")
        check(recorded.isEmpty())
    }
    verify("null unique name still associates validated input; second isolated") {
        val log = logger()
        log.taskStatus(task, input, null, "STARTED")
        log.taskStatus(task, input + ("stage" to "second"), null, "STARTED")
        check(recorded.map { it.second["phase"] } == listOf("first", "second"))
    }
    verify("unassigned exception never claims run task") {
        logger().exception(null, null, null, true)
        check(recorded.single().second["scope"] == "build")
        check(recorded.single().second["code"] == "invalid_state")
    }
    verify("associated exception uses only closed code") {
        logger().exception(task, input, null, false)
        check(recorded.single().second["scope"] == "task")
        check(recorded.single().second["code"] == "native_error")
    }
    verify("sink failure swallowed without retry") {
        var calls = 0
        val log = logger { _, _ -> calls++; throw IllegalStateException("NO_EXPORTAR") }
        log.applicationStarted(); log.taskStatus(task, input, null, "STARTED")
        check(calls == 2)
    }
    verify("per-process cap includes failed writes") {
        var calls = 0
        val log = logger { _, _ -> calls++; throw IllegalStateException() }
        repeat(300) { log.applicationStarted() }
        check(calls == 128)
    }
    verify("concurrent events have unique sequence") {
        val log = logger()
        val threads = (1..8).map { Thread { repeat(8) { log.taskStatus(task, input, null, "STARTED") } } }
        threads.forEach { it.start() }; threads.forEach { it.join() }
        check(recorded.size == 64 && recorded.map { it.second["sequence"] }.toSet().size == 64)
    }
    verify("reused PID with new session yields distinct filenames") {
        logger().applicationStarted()
        NativeProbeLog(run, 123, "b".repeat(32), { 1000L }, { 1L }, { 1L }) { name, event -> recorded.add(name to event) }.applicationStarted()
        check(recorded.map { it.first }.toSet().size == 2)
    }
    verify("invalid identity rejected before sink") {
        for (bad in listOf("../run", "$run\n", "f2_09_probe_0")) {
            check(runCatching { NativeProbeLog(bad, 1, "a".repeat(32), { 1L }, { 1L }, { 1L }) { _, _ -> error("sink") } }.isFailure)
        }
    }
    verify("invalid or failing clocks cannot fail worker") {
        NativeProbeLog(run, 1, "a".repeat(32), { -1L }, { 0L }, { 0L }) { _, _ -> error("sink") }.applicationStarted()
        NativeProbeLog(run, 1, "a".repeat(32), { error("clock") }, { 0L }, { 0L }) { _, _ -> error("sink") }.applicationStarted()
    }
    verify("files persist without overwrite or deletion") {
        val folder = Files.createTempDirectory("f2-probe-check-").toFile()
        val files = NativeProbeFiles(folder, run)
        val name = "${run}_native_123_${"a".repeat(32)}_1_native_started.json"
        check(files.write(name, "{}".toByteArray()))
        check(!files.write(name, "other".toByteArray()))
        check(java.io.File(folder, name).readText() == "{}")
        check(!files.write("../$name", byteArrayOf()))
        check(!files.write(name.replace("_1_", "_2_"), ByteArray(4097)))
    }
    verify("pending evidence counts toward cap and is not overwritten") {
        val folder = Files.createTempDirectory("f2-probe-check-").toFile()
        val name = "${run}_native_123_${"a".repeat(32)}_1_native_started.json"
        java.io.File(folder, "$name.pending").writeText("partial")
        val files = NativeProbeFiles(folder, run, 1)
        check(!files.write(name, byteArrayOf()))
        check(java.io.File(folder, "$name.pending").readText() == "partial")
    }
    verify("unwritable destination never propagates persistence failure") {
        val folder = Files.createTempFile("f2-probe-file-", ".tmp").toFile()
        val name = "${run}_native_123_${"a".repeat(32)}_1_native_started.json"
        check(!NativeProbeFiles(folder, run).write(name, "{}".toByteArray()))
    }
    passed += runMainLoopChecks()
    passed += runNativeClockChecks()
    passed += runReportedStartChecks()
    passed += runWorkerFactoryChecks()
    println("NATIVE_JVM_CHECKS_PASSED=$passed; no Android/device execution")
}
