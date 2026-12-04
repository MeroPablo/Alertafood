import 'package:flutter_test/flutter_test.dart';

import '../integration_test/support/probe_bootstrap_diagnostic.dart';

void main() {
  const run = 'f2_09_probe_1796000000000001';
  late List<Map<String, Object>> events;
  late List<String> names;
  ProbeBootstrapLog logger({
    void Function(String, Map<String, Object>)? sink,
  }) => ProbeBootstrapLog(
    run: run,
    processId: 123,
    session: 'a' * 32,
    clock: () => DateTime.utc(2026),
    elapsedMicros: () => 5,
    sink:
        sink ??
        (name, event) {
          names.add(name);
          events.add(event);
        },
  );
  setUp(() {
    events = [];
    names = [];
  });
  test('Entrada dispatcher es build/unassigned, no tarea ni entrega', () {
    expect(logger().record(ProbeBootstrapStep.dispatcherEntered), isTrue);
    expect(events.single['scope'], 'build');
    expect(events.single['phase'], 'unassigned');
    expect(events.single.keys.toSet(), {
      'schema',
      'buildRun',
      'scope',
      'phase',
      'event',
      'processId',
      'session',
      'sequence',
      'atUtc',
      'elapsedSinceLoggerMicros',
    });
  });
  test('Tarea solo con run y fase propios válidos', () {
    final log = logger();
    expect(
      log.record(
        ProbeBootstrapStep.taskReceived,
        taskRun: 'otro',
        phase: 'first',
      ),
      isFalse,
    );
    expect(
      log.record(ProbeBootstrapStep.taskReceived, taskRun: run, phase: '../x'),
      isFalse,
    );
    expect(events, isEmpty);
    for (final phase in ['first', 'second']) {
      expect(
        log.record(ProbeBootstrapStep.taskReceived, taskRun: run, phase: phase),
        isTrue,
      );
    }
    expect(events.map((e) => e['phase']), ['first', 'second']);
    expect(events.every((e) => e['scope'] == 'task'), isTrue);
    expect(names.toSet(), hasLength(2));
  });
  test('Sink fallido no se propaga, no reintenta y respeta límite', () {
    var calls = 0;
    final log = logger(
      sink: (_, _) {
        calls++;
        throw StateError('NO_EXPORTAR');
      },
    );
    for (var i = 0; i < 30; i++) {
      expect(log.record(ProbeBootstrapStep.dispatcherEntered), isFalse);
    }
    expect(calls, 16);
  });
  test('Identidad inválida se rechaza sin escribir', () {
    for (final bad in ['../run', '$run\n', 'f2_09_probe_0']) {
      expect(
        () => ProbeBootstrapLog(
          run: bad,
          processId: 1,
          session: 'a' * 32,
          clock: () => DateTime.utc(2026),
          elapsedMicros: () => 1,
          sink: (_, _) => fail('no escribir'),
        ),
        throwsFormatException,
      );
    }
  });
  test('Reloj fallido no altera el worker', () {
    final log = ProbeBootstrapLog(
      run: run,
      processId: 1,
      session: 'a' * 32,
      clock: () => throw StateError('reloj'),
      elapsedMicros: () => 1,
      sink: (_, _) => fail('no escribir'),
    );
    expect(log.record(ProbeBootstrapStep.dispatcherEntered), isFalse);
  });
  test('Sin define opt-in no crea archivos ni requiere plugins', () {
    recordProbeBootstrap(ProbeBootstrapStep.dispatcherEntered);
    recordProbeBootstrap(
      ProbeBootstrapStep.taskReceived,
      taskRun: run,
      phase: 'first',
    );
    expect(events, isEmpty);
  });
}
