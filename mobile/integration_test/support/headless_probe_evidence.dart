// Validación técnica pura. La ausencia previa de proceso se acredita desde ADB,
// NO mediante comparar únicamente PID/isolate ni con este contrato.
import 'notification_probe_contract.dart';

abstract final class HeadlessProbeEvidence {
  static void validate({
    required NotificationProbeInput input,
    required int originProcessId,
    required DateTime armedAt,
    required Map<String, dynamic> first,
    required Map<String, dynamic> second,
  }) {
    if (originProcessId <= 0 ||
        !armedAt.isUtc ||
        !armedAt.isBefore(input.expiresAt)) {
      throw const FormatException('Origen de prueba no válido.');
    }
    for (final entry in [
      (first, 'first', 'posted'),
      (second, 'second', 'observed'),
    ]) {
      final (result, stage, status) = entry;
      final process = result['processId'];
      final started = DateTime.tryParse('${result['startedAtUtc']}');
      final completed = DateTime.tryParse('${result['completedAtUtc']}');
      if (result['stage'] != stage ||
          result['status'] != status ||
          result['recordCount'] != 1 ||
          result['thousandths'] != 125 ||
          result['zoneResolved'] != true ||
          process is! int ||
          process <= 0 ||
          process == originProcessId ||
          started == null ||
          completed == null ||
          !started.isUtc ||
          !completed.isUtc ||
          started.isBefore(armedAt) ||
          completed.isBefore(started) ||
          !completed.isBefore(input.expiresAt)) {
        throw const FormatException('Evidencia incompleta o no válida.');
      }
    }
    if (first['successorEnqueued'] != true ||
        DateTime.parse(second['startedAtUtc'] as String)
            .isBefore(DateTime.parse(first['completedAtUtc'] as String))) {
      throw const FormatException('Secuencia de sucesor no válida.');
    }
  }
}
