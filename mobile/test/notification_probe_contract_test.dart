import 'package:flutter_test/flutter_test.dart';

import '../integration_test/support/notification_probe_contract.dart';

void main() {
  NotificationProbeInput input() => NotificationProbeInput(
    run: 'f2_09_probe_1796000000000000',
    stage: 'first',
    expiresAt: DateTime.utc(2027, 5, 10, 12),
    originIsolate: 123,
  );

  test(
    'El contrato conserva datos técnicos y separa sucesor sin usar inventario',
    () {
      final original = input();
      final restored = NotificationProbeInput.fromMap(original.toMap());
      expect(restored.databaseName, 'f2_09_probe_1796000000000000.db');
      expect(restored.databaseName, isNot('alertafood.db'));
      expect(restored.toMap(), original.toMap());
      expect(restored.successor.uniqueName, isNot(restored.uniqueName));
      expect(restored.successor.databaseName, restored.databaseName);
      expect(restored.successor.expiresAt, restored.expiresAt);
      expect(restored.resultName, isNot(restored.successor.resultName));
    },
  );

  test('El plazo caduca inclusivamente y no permite publicación tardía', () {
    final probe = input();
    expect(
      probe.expired(probe.expiresAt.subtract(const Duration(microseconds: 1))),
      isFalse,
    );
    expect(probe.expired(probe.expiresAt), isTrue);
    expect(probe.expired(probe.expiresAt.add(const Duration(days: 1))), isTrue);
  });

  for (final invalid in [
    'alertafood',
    '../alertafood',
    r'C:\alertafood',
    'f2_09_probe_1796000000000000/other',
    'f2_09_probe_1796000000000000\n',
    'f2_09_probe_1',
  ]) {
    test(
      'Rechaza nombres ajenos al fixture: ${invalid.replaceAll('\n', '<LF>')}',
      () {
        final values = input().toMap()..['run'] = invalid;
        expect(
          () => NotificationProbeInput.fromMap(values),
          throwsFormatException,
        );
      },
    );
  }

  test('Rechaza fase, tipos, plazo o identidad ausentes/inválidos', () {
    for (final change in <Map<String, dynamic>>[
      {'stage': 'periodic'},
      {'run': null},
      {'expiresAt': 'no es fecha'},
      {'expiresAt': '2027-05-10T12:00:00'},
      {'originIsolate': 0},
      {'originIsolate': '123'},
    ]) {
      expect(
        () => NotificationProbeInput.fromMap({...input().toMap(), ...change}),
        throwsFormatException,
      );
    }
  });
}
