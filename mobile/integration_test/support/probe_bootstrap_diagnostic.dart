// Solo target manual opt-in. Sin binding, SQLite ni canales de plataforma.
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

enum ProbeBootstrapStep { dispatcherEntered, taskReceived }

final class ProbeBootstrapLog {
  ProbeBootstrapLog({
    required this.run,
    required this.processId,
    required this.session,
    required this.clock,
    required this.elapsedMicros,
    required this.sink,
  }) {
    if (!RegExp(r'^f2_09_probe_[1-9][0-9]{12,19}$').hasMatch(run) ||
        run.contains('\n') ||
        processId <= 0 ||
        !RegExp(r'^[a-f0-9]{32}$').hasMatch(session)) {
      throw const FormatException('Identidad diagnóstica inválida.');
    }
  }

  final String run;
  final int processId;
  final String session;
  final DateTime Function() clock;
  final int Function() elapsedMicros;
  final void Function(String name, Map<String, Object> event) sink;
  int _sequence = 0;

  bool record(ProbeBootstrapStep step, {String? taskRun, String? phase}) {
    if (_sequence >= 16) return false;
    if (step == ProbeBootstrapStep.taskReceived &&
        (taskRun != run || !const ['first', 'second'].contains(phase))) {
      return false;
    }
    final sequence = ++_sequence;
    try {
      final at = clock();
      final elapsed = elapsedMicros();
      if (!at.isUtc || elapsed < 0) return false;
      sink(
        '${run}_bootstrap_${processId}_${session}_${sequence}_${step.name}.json',
        {
          'schema': 1,
          'buildRun': run,
          'scope': step == ProbeBootstrapStep.dispatcherEntered
              ? 'build'
              : 'task',
          'phase': step == ProbeBootstrapStep.dispatcherEntered
              ? 'unassigned'
              : phase!,
          'event': step.name,
          'processId': processId,
          'session': session,
          'sequence': sequence,
          'atUtc': at.toIso8601String(),
          // Stopwatch propio: no compararlo con elapsedRealtime nativo.
          'elapsedSinceLoggerMicros': elapsed,
        },
      );
      return true;
    } catch (_) {
      return false; // Ni escritura ni reloj deben alterar el worker.
    }
  }
}

ProbeBootstrapLog? _log;
void recordProbeBootstrap(
  ProbeBootstrapStep step, {
  String? taskRun,
  String? phase,
}) {
  if (!const bool.fromEnvironment('F2_09_NATIVE_DIAGNOSTICS')) return;
  try {
    final logger = _log ??= _createLog();
    logger.record(step, taskRun: taskRun, phase: phase);
  } catch (_) {
    // Sin debugPrint, canales ni excepciones que puedan filtrar datos.
  }
}

ProbeBootstrapLog _createLog() {
  final timer = Stopwatch()..start();
  final random = Random.secure();
  final session = List.generate(
    4,
    (_) => random.nextInt(1 << 32).toRadixString(16).padLeft(8, '0'),
  ).join();
  return ProbeBootstrapLog(
    run: const String.fromEnvironment('F2_09_MINIMAL_RUN'),
    processId: pid,
    session: session,
    clock: () => DateTime.now().toUtc(),
    elapsedMicros: () => timer.elapsedMicroseconds,
    sink: (name, event) {
      final directory = Directory('${Directory.systemTemp.path}/f2_09_native');
      directory.createSync();
      // Solo 16 archivos por isolate/logger. No sobreescribir ni borrar historia.
      if (directory.listSync().take(2049).length >= 2048) return;
      final output = File('${directory.path}/$name');
      final pending = File('${output.path}.pending');
      if (output.existsSync() || pending.existsSync()) return;
      // Isolate va solo en memoria para separar instancias, nunca identidad de tarea.
      final json = {...event, 'isolateId': Isolate.current.hashCode};
      pending.writeAsStringSync(jsonEncode(json), flush: true);
      pending.renameSync(output.path);
    },
  );
}
