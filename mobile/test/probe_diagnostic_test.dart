import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import '../integration_test/support/notification_probe_contract.dart';
import '../integration_test/support/probe_diagnostic.dart';
import '../integration_test/support/probe_diagnostic_io.dart';

void main() {
  test(
    'Denegación, ausencia y caducidad nunca se codifican como entrega válida',
    () {
      expect(probeNotificationCode('posted'), ProbeCode.ok);
      expect(probeNotificationCode('observed'), ProbeCode.ok);
      expect(
        probeNotificationCode('permission_denied'),
        ProbeCode.permissionDenied,
      );
      expect(probeNotificationCode('not_visible'), ProbeCode.notVisible);
      expect(probeNotificationCode('expired'), ProbeCode.expired);
      expect(probeNotificationCode(null), ProbeCode.operationFailed);
      expect(
        probeNotificationCode('dato arbitrario'),
        ProbeCode.operationFailed,
      );
    },
  );
  final input = NotificationProbeInput(
    run: 'f2_09_probe_1796000000000002',
    stage: 'first',
    expiresAt: DateTime.utc(2027, 5, 10, 13),
    originIsolate: 123,
  );
  final at = DateTime.utc(2027, 5, 10, 12);
  ProbeDiagnosticEvent event({
    DateTime? time,
    int process = 100,
    int sequence = 1,
    String? state,
  }) => ProbeDiagnosticEvent(
    input: input,
    source: ProbeSource.worker,
    step: ProbeStep.entered,
    atUtc: time ?? at,
    processId: process,
    sequence: sequence,
    workState: state,
  );

  test(
    'JSON con lista cerrada, sin campos de inventario ni error arbitrario',
    () {
      final restored =
          jsonDecode(jsonEncode(event().toMap())) as Map<String, dynamic>;
      expect(restored.keys.toSet(), {
        'run',
        'phase',
        'source',
        'step',
        'atUtc',
        'processId',
        'sequence',
        'code',
      });
      expect(restored['run'], input.run);
      expect(restored['phase'], 'first');
      expect(restored['code'], 'ok');
      expect(restored['atUtc'], at.toIso8601String());
      expect(event().fileName, '${input.run}_first_worker_100_1_entered.json');
    },
  );

  test('Separa fase, origen, proceso, etapa y secuencia en cada nombre', () {
    final events = [
      event(),
      event(process: 101),
      event(sequence: 2),
      ProbeDiagnosticEvent(
        input: input.successor,
        source: ProbeSource.worker,
        step: ProbeStep.entered,
        atUtc: at,
        processId: 100,
        sequence: 1,
      ),
      ProbeDiagnosticEvent(
        input: input,
        source: ProbeSource.controller,
        step: ProbeStep.entered,
        atUtc: at,
        processId: 100,
        sequence: 1,
      ),
      ProbeDiagnosticEvent(
        input: input,
        source: ProbeSource.worker,
        step: ProbeStep.pathsResolved,
        atUtc: at,
        processId: 100,
        sequence: 1,
      ),
    ];
    expect(
      events.map((value) => value.fileName).toSet(),
      hasLength(events.length),
    );
    for (final value in events) {
      expect(value.fileName.contains('/'), isFalse);
      expect(value.fileName.contains(r'\'), isFalse);
    }
  });

  for (final state in [
    'missing',
    'scheduled',
    'running',
    'succeeded',
    'failed',
    'cancelled',
  ]) {
    test('Admite solo estado conocido: $state', () {
      expect(event(state: state).toMap()['workState'], state);
    });
  }
  test('Rechaza estados libres, identidades y secuencias no positivas y hora local', () {
    for (final state in ['RUNNING', 'nombre de alimento', '../file', '']) {
      expect(() => event(state: state), throwsFormatException);
    }
    for (final number in [0, -1]) {
      expect(() => event(process: number), throwsFormatException);
      expect(() => event(sequence: number), throwsFormatException);
    }
    expect(() => event(time: DateTime(2027, 5, 10, 12)), throwsFormatException);
  });

  late List<Map<String, dynamic>> recorded;
  late List<String> names;
  late ProbeDiagnosticLog log;
  setUp(() {
    recorded = [];
    names = [];
    log = ProbeDiagnosticLog(
      input: input,
      source: ProbeSource.worker,
      processId: 100,
      clock: () => at,
      onLost: () => fail('No debe perderse evidencia'),
      sink: (name, json) async {
        names.add(name);
        recorded.add(jsonDecode(json) as Map<String, dynamic>);
      },
    );
  });
  test(
    'Registra orden y códigos acotados, sin reintentar operaciones',
    () async {
      expect(await log.record(ProbeStep.entered), isTrue);
      expect(
        await log.record(ProbeStep.fixtureReady, code: ProbeCode.expired),
        isTrue,
      );
      expect(recorded.map((value) => value['sequence']), [1, 2]);
      expect(recorded.last['code'], 'expired');
      expect(names.toSet(), hasLength(2));
    },
  );
  test(
    'Sink fallido no propaga mensaje, no repite y permite siguiente evento',
    () async {
      var calls = 0;
      var lost = 0;
      final failing = ProbeDiagnosticLog(
        input: input,
        source: ProbeSource.worker,
        processId: 100,
        clock: () => at,
        onLost: () => lost++,
        sink: (name, json) async {
          calls++;
          if (calls == 1) {
            throw StateError('Mensaje privado que nunca debe registrarse');
          }
          recorded.add(jsonDecode(json) as Map<String, dynamic>);
        },
      );
      expect(await failing.record(ProbeStep.entered), isFalse);
      expect(await failing.record(ProbeStep.pathsResolved), isTrue);
      expect(calls, 2);
      expect(lost, 1);
      expect(recorded.single['sequence'], 2);
      expect(jsonEncode(recorded).contains('Mensaje privado'), isFalse);
    },
  );
  test('Un fallo en fallback tampoco escapa al worker', () async {
    final failing = ProbeDiagnosticLog(
      input: input,
      source: ProbeSource.worker,
      processId: 100,
      clock: () => at,
      onLost: () => throw StateError('fallback'),
      sink: (_, _) async => throw StateError('sink'),
    );
    expect(await failing.record(ProbeStep.entered), isFalse);
  });
  test('WorkInfo válido se conserva sin tags ni outputData', () async {
    await recordProbeWorkInfo(
      log,
      input,
      ProbeStep.beforeCancel,
      readState: () async => 'running',
    );
    expect(recorded.single['workState'], 'running');
    expect(recorded.single.keys, isNot(contains('tags')));
    expect(recorded.single.keys, isNot(contains('outputData')));
  });
  test('WorkInfo ausente no se convierte en éxito ni cancelación', () async {
    await recordProbeWorkInfo(
      log,
      input,
      ProbeStep.afterCancel,
      readState: () async => null,
    );
    expect(recorded.single['workState'], 'missing');
  });
  test(
    'Fallo de consulta queda acotado y no cancela ni publica por sí mismo',
    () async {
      var calls = 0;
      await recordProbeWorkInfo(
        log,
        input,
        ProbeStep.beforeCancel,
        readState: () async {
          calls++;
          throw StateError('Ruta/dato privado');
        },
      );
      expect(calls, 1);
      expect(recorded.single['code'], 'queryFailed');
      expect(recorded.single.containsKey('workState'), isFalse);
      expect(jsonEncode(recorded).contains('privado'), isFalse);
    },
  );
}
