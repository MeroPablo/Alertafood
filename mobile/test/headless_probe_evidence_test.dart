import 'package:flutter_test/flutter_test.dart';

import '../integration_test/support/headless_probe_evidence.dart';
import '../integration_test/support/notification_probe_contract.dart';

void main() {
  final armed = DateTime.utc(2027, 5, 10, 12);
  final input = NotificationProbeInput(
    run: 'f2_09_probe_1796000000000001',
    stage: 'first',
    expiresAt: armed.add(const Duration(minutes: 8)),
    originIsolate: 123,
  );
  Map<String, dynamic> result(String stage) => {
    'stage': stage,
    'status': stage == 'first' ? 'posted' : 'observed',
    'processId': 222,
    'recordCount': 1,
    'thousandths': 125,
    'zoneResolved': true,
    'startedAtUtc': armed
        .add(Duration(seconds: stage == 'first' ? 90 : 110))
        .toIso8601String(),
    'completedAtUtc': armed
        .add(Duration(seconds: stage == 'first' ? 95 : 115))
        .toIso8601String(),
    if (stage == 'first') 'successorEnqueued': true,
  };
  void validate({
    Map<String, dynamic>? first,
    Map<String, dynamic>? second,
    int origin = 111,
    DateTime? at,
  }) => HeadlessProbeEvidence.validate(
    input: input,
    originProcessId: origin,
    armedAt: at ?? armed,
    first: first ?? result('first'),
    second: second ?? result('second'),
  );

  test(
    'Acepta evidencia interna coherente con otro PID, sin certificar ADB',
    () {
      expect(() => validate(), returnsNormally);
    },
  );
  for (final process in [111, 0, -1, null, '222']) {
    test('Rechaza PID no distinto/válido: $process', () {
      expect(
        () => validate(first: {...result('first'), 'processId': process}),
        throwsFormatException,
      );
    });
  }
  test('Rechaza evidencia parcial, permiso denegado, doble publicación y datos alterados', () {
    for (final delta in <Map<String, dynamic>>[
      {'status': 'permission_denied'},
      {'stage': 'second'},
      {'recordCount': 2},
      {'thousandths': 126},
      {'zoneResolved': false},
      {'successorEnqueued': false},
      {'startedAtUtc': null},
      {'completedAtUtc': 'no es fecha'},
      {'completedAtUtc': input.expiresAt.toIso8601String()},
      {
        'startedAtUtc': armed
            .subtract(const Duration(seconds: 1))
            .toIso8601String(),
      },
      {'completedAtUtc': armed.toIso8601String()},
    ]) {
      expect(
        () => validate(first: {...result('first'), ...delta}),
        throwsFormatException,
      );
    }
    expect(
      () => validate(second: {...result('second'), 'status': 'posted'}),
      throwsFormatException,
    );
  });
  test('Rechaza sucesor anterior al fin del primer worker', () {
    expect(
      () => validate(
        second: {
          ...result('second'),
          'startedAtUtc': armed
              .add(const Duration(seconds: 91))
              .toIso8601String(),
        },
      ),
      throwsFormatException,
    );
  });
  test('Rechaza origen inválido, plazo vencido o tiempo sin UTC', () {
    expect(() => validate(origin: 0), throwsFormatException);
    expect(() => validate(at: input.expiresAt), throwsFormatException);
    expect(
      () => validate(at: DateTime(2027, 5, 10, 12)),
      throwsFormatException,
    );
    expect(
      () => validate(
        first: {...result('first'), 'startedAtUtc': '2027-05-10T12:01:30'},
      ),
      throwsFormatException,
    );
  });
}
