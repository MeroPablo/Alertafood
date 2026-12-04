import 'package:alertafood/core/time/civil_date.dart';
import 'package:alertafood/features/foods/domain/expiration_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const policy = ExpirationPolicy();

  test('límites -1, 0, 1, 2, 3 y 4 con estados exclusivos y mensajes', () {
    final today = CivilDate(2027, 5, 10);
    final cases = [
      (-2, ExpirationStatus.caducado, 'Venció hace 2 días'),
      (-1, ExpirationStatus.caducado, 'Venció hace 1 día'),
      (0, ExpirationStatus.proximo, 'Vence hoy'),
      (1, ExpirationStatus.proximo, 'Vence en 1 día'),
      (2, ExpirationStatus.proximo, 'Vence en 2 días'),
      (3, ExpirationStatus.proximo, 'Vence en 3 días'),
      (4, ExpirationStatus.vigente, 'Vence en 4 días'),
    ];
    for (final (days, status, message) in cases) {
      final result = policy.evaluate(
        expirationDate: today.addDays(days),
        today: today,
      );
      expect(result.daysRemaining, days);
      expect(result.status, status);
      expect(result.message, message);
    }
  });

  test('recalcular hoy no modifica la caducidad y no requiere reloj', () {
    final expiration = CivilDate(2025, 1, 1);
    expect(
      policy
          .evaluate(expirationDate: expiration, today: CivilDate(2024, 12, 28))
          .status,
      ExpirationStatus.vigente,
    );
    expect(
      policy
          .evaluate(expirationDate: expiration, today: CivilDate(2024, 12, 31))
          .daysRemaining,
      1,
    );
    expect(
      policy
          .evaluate(expirationDate: expiration, today: CivilDate(2025, 1, 2))
          .status,
      ExpirationStatus.caducado,
    );
    expect(expiration.toString(), '2025-01-01');
  });

  test(
    'funciona en ambos extremos sin calcular hoy más tres fuera de rango',
    () {
      final first = CivilDate(1, 1, 1);
      final last = CivilDate(9999, 12, 31);
      expect(
        policy.evaluate(expirationDate: last, today: last).message,
        'Vence hoy',
      );
      expect(
        policy.evaluate(expirationDate: last, today: first).daysRemaining,
        3652058,
      );
      expect(
        policy.evaluate(expirationDate: first, today: last).daysRemaining,
        -3652058,
      );
    },
  );
}
