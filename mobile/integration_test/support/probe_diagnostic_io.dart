// Solo pruebas. Cache privada de la app, independiente de plugins SQLite.
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:workmanager/workmanager.dart';

import 'notification_probe_contract.dart';
import 'probe_diagnostic.dart';

ProbeDiagnosticLog probeDiagnostics(
  NotificationProbeInput input,
  ProbeSource source,
) => ProbeDiagnosticLog(
  input: input,
  source: source,
  processId: pid,
  clock: () => DateTime.now().toUtc(),
  onLost: () => debugPrint('F2_09_PROBE diagnostic_lost'),
  sink: (name, json) async {
    final directory = Directory(
      p.join(Directory.systemTemp.path, 'f2_09_diagnostics'),
    );
    await directory.create();
    final output = File(p.join(directory.path, name));
    final temporary = File('${output.path}.pending');
    await temporary.writeAsString(json, flush: true);
    await temporary.rename(output.path);
  },
);

/// Solo estado del nombre propio, sin volcar tags, outputData ni otros trabajos.
Future<void> recordProbeWorkInfo(
  ProbeDiagnosticLog log,
  NotificationProbeInput input,
  ProbeStep step, {
  Future<String?> Function()? readState,
}) async {
  try {
    final query =
        readState ??
        () async =>
            (await Workmanager().getWorkInfo(input.uniqueName))?.state.name;
    final state = await query().timeout(const Duration(seconds: 3));
    await log.record(step, workState: state ?? 'missing');
  } catch (_) {
    await log.record(step, code: ProbeCode.queryFailed);
  }
}
