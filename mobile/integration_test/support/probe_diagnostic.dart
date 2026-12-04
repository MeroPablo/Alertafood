// Contrato técnico puro: lista cerrada, sin mensajes de excepción ni inventario.
import 'dart:convert';

import 'notification_probe_contract.dart';

enum ProbeSource { worker, controller }

enum ProbeStep {
  entered,
  pathsResolved,
  fixtureReady,
  zoneReady,
  rowsRead,
  notificationsReady,
  notificationChecked,
  successorEnqueued,
  databaseClosed,
  resultWritten,
  armed,
  beforeCancel,
  afterCancel,
  cleanupFinished,
}

enum ProbeCode {
  ok,
  alreadyCompleted,
  expired,
  missingFixture,
  operationFailed,
  queryFailed,
  permissionDenied,
  notVisible,
}

ProbeCode probeNotificationCode(Object? status) => switch (status) {
  'posted' || 'observed' => ProbeCode.ok,
  'permission_denied' => ProbeCode.permissionDenied,
  'not_visible' => ProbeCode.notVisible,
  'expired' => ProbeCode.expired,
  _ => ProbeCode.operationFailed,
};

final class ProbeDiagnosticEvent {
  ProbeDiagnosticEvent({
    required this.input,
    required this.source,
    required this.step,
    required this.atUtc,
    required this.processId,
    required this.sequence,
    this.code = ProbeCode.ok,
    this.workState,
  }) {
    if (!atUtc.isUtc ||
        processId <= 0 ||
        sequence <= 0 ||
        (workState != null &&
            !const {
              'missing',
              'scheduled',
              'running',
              'succeeded',
              'failed',
              'cancelled',
            }.contains(workState))) {
      throw const FormatException('Evento técnico no válido.');
    }
  }

  final NotificationProbeInput input;
  final ProbeSource source;
  final ProbeStep step;
  final DateTime atUtc;
  final int processId;
  final int sequence;
  final ProbeCode code;
  final String? workState;

  String get fileName =>
      '${input.run}_${input.stage}_${source.name}_'
      '${processId}_${sequence}_${step.name}.json';
  Map<String, Object?> toMap() => {
    'run': input.run,
    'phase': input.stage,
    'source': source.name,
    'step': step.name,
    'atUtc': atUtc.toIso8601String(),
    'processId': processId,
    'sequence': sequence,
    'code': code.name,
    if (workState != null) 'workState': workState,
  };
}

typedef ProbeDiagnosticSink = Future<void> Function(String name, String json);

/// Best effort: un diagnóstico fallido nunca reintenta ni cambia el resultado
/// del worker. El consumidor debe distinguir evidencia incompleta de éxito.
final class ProbeDiagnosticLog {
  ProbeDiagnosticLog({
    required this.input,
    required this.source,
    required this.processId,
    required this.clock,
    required this.sink,
    required this.onLost,
  });

  final NotificationProbeInput input;
  final ProbeSource source;
  final int processId;
  final DateTime Function() clock;
  final ProbeDiagnosticSink sink;
  final void Function() onLost;
  int _sequence = 0;

  Future<bool> record(
    ProbeStep step, {
    ProbeCode code = ProbeCode.ok,
    String? workState,
  }) async {
    try {
      final event = ProbeDiagnosticEvent(
        input: input,
        source: source,
        step: step,
        atUtc: clock(),
        processId: processId,
        sequence: ++_sequence,
        code: code,
        workState: workState,
      );
      await sink(event.fileName, jsonEncode(event.toMap()));
      return true;
    } catch (_) {
      try {
        onLost(); // Sin pasar excepción/ruta/mensaje del plugin al registro.
      } catch (_) {
        // Ni siquiera un logger defectuoso debe causar otra publicación.
      }
      return false;
    }
  }
}
