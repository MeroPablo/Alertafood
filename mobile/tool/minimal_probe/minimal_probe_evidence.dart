// Evidencia de ciclo funcional, NO evidencia de ausencia de proceso UI.
import '../../integration_test/support/notification_probe_contract.dart';

abstract final class MinimalProbeEvidence {
  static bool sameRow(
    Map<String, dynamic> before,
    Map<String, dynamic> after,
  ) =>
      before.length == after.length &&
      before.keys.every(
        (key) => after.containsKey(key) && before[key] == after[key],
      );

  static void validate({
    required NotificationProbeInput input,
    required DateTime armedAt,
    required Map<String, dynamic> first,
    required Map<String, dynamic> second,
  }) {
    if (!armedAt.isUtc || !armedAt.isBefore(input.expiresAt)) {
      throw const FormatException('Armado no válido.');
    }
    for (final (result, phase, status) in [
      (first, 'first', 'posted'),
      (second, 'second', 'observed'),
    ]) {
      final process = result['processId'];
      final started = DateTime.tryParse('${result['startedAtUtc']}');
      final completed = DateTime.tryParse('${result['completedAtUtc']}');
      if (result['stage'] != phase ||
          result['status'] != status ||
          result['recordCount'] != 1 ||
          result['thousandths'] != 125 ||
          result['zoneResolved'] != true ||
          process is! int ||
          process <= 0 ||
          started == null ||
          completed == null ||
          !started.isUtc ||
          !completed.isUtc ||
          started.isBefore(armedAt) ||
          completed.isBefore(started) ||
          !completed.isBefore(input.expiresAt)) {
        throw const FormatException('Ciclo funcional no validado.');
      }
    }
    if (first['successorEnqueued'] != true ||
        DateTime.parse(second['startedAtUtc'] as String)
            .isBefore(DateTime.parse(first['completedAtUtc'] as String))) {
      throw const FormatException('Sucesor no validado.');
    }
    // Permite el mismo PID: no afirma headless. Esa prueba sigue separada.
  }
}
