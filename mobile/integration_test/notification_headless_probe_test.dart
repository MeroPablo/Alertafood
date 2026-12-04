// PREPARADA, no ejecutada. Dos aperturas del MISMO APK/define de ejecución:
// 1) armar y terminar driver; 2) verificar/limpiar solo tras evidencia externa.
// Entre ambas: HOME + am kill (NO force-stop), acreditar PID ausente antes del
// callback y recoger JSON sin abrir actividad. Requiere autorización específica.
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:alertafood/core/database/alertafood_database.dart';
import 'package:alertafood/core/time/civil_date.dart';
import 'package:alertafood/features/foods/data/food_record.dart';
import 'package:alertafood/features/foods/data/food_repository.dart';
import 'package:alertafood/features/foods/domain/quantity.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:workmanager/workmanager.dart';

import 'support/headless_probe_evidence.dart';
import 'support/notification_probe_contract.dart';
import 'support/notification_probe_worker.dart';
import 'support/probe_diagnostic.dart';
import 'support/probe_diagnostic_io.dart';

const _run = String.fromEnvironment('F2_09_HEADLESS_RUN');

Future<void> _write(File file, Map<String, dynamic> values) async {
  final temporary = File('${file.path}.pending');
  await temporary.writeAsString(jsonEncode(values), flush: true);
  await temporary.rename(file.path);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('POC sin proceso UI: armar o verificar, nunca rearmar fixture', (
    tester,
  ) async {
    // Validar define ANTES de cualquier acceso al almacenamiento.
    final candidate = NotificationProbeInput(
      run: _run,
      stage: 'first',
      expiresAt: DateTime.now().toUtc().add(const Duration(minutes: 8)),
      originIsolate: Isolate.current.hashCode,
    );
    final diagnostic = probeDiagnostics(candidate, ProbeSource.controller);
    await diagnostic.record(ProbeStep.entered);
    final root = await getDatabasesPath();
    final marker = File(p.join(root, '${candidate.run}_armed.json'));
    final dbFile = File(p.join(root, candidate.databaseName));
    final notifications = FlutterLocalNotificationsPlugin();
    final android = probeAndroid(notifications);
    expect(await notifications.initialize(settings: probeSettings), isTrue);
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SafeArea(
            child: Text(
              'Prueba técnica sin proceso UI. Solo datos ficticios. '
              'No reabrir hasta que se recojan las evidencias externas.',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    if (!await marker.exists()) {
      // Una preparación parcial también exige un nuevo run: jamás reutilizar BD.
      expect(
        await dbFile.exists(),
        isFalse,
        reason: 'Fixture ya existente: no rearmar.',
      );
      expect(
        await android.areNotificationsEnabled(),
        isTrue,
        reason: 'Se requiere permiso previo; no se solicita ni repite aquí.',
      );
      final database = AlertaFoodDatabase(path: dbFile.path);
      var handedOff = false;
      try {
        await FoodRepository(database).create(
          FoodDraft(
            name: 'Fixture técnico F2-09',
            quantity: Quantity.parse('0,125', unit: QuantityUnit.kg),
            expirationDate: CivilDate(2027, 5, 10),
            notes: 'Solo datos ficticios',
          ),
        );
        final connection = await database.connection;
        final before = (await connection.query('foods')).single;
        final armedAt = DateTime.now().toUtc();
        await _write(marker, {
          'state': 'armed',
          'input': candidate.toMap(),
          'originProcessId': pid,
          'armedAtUtc': armedAt.toIso8601String(),
          'before': before,
        });
        await Workmanager().initialize(notificationProbeDispatcher);
        await Workmanager().registerOneOffTask(
          candidate.uniqueName,
          probeTask,
          inputData: candidate.toMap(),
          tag: candidate.run,
          initialDelay: const Duration(seconds: 90),
          existingWorkPolicy: ExistingWorkPolicy.keep,
        );
        expect(
          await Workmanager().isScheduledByUniqueName(candidate.uniqueName),
          isTrue,
        );
        await recordProbeWorkInfo(diagnostic, candidate, ProbeStep.armed);
        // El primer driver SOLO confirma armado, no entrega ni headless.
        handedOff = true;
      } finally {
        try {
          if (!handedOff) {
            await recordProbeWorkInfo(
              diagnostic,
              candidate,
              ProbeStep.beforeCancel,
            );
            await Workmanager().cancelByTag(candidate.run);
            await recordProbeWorkInfo(
              diagnostic,
              candidate,
              ProbeStep.afterCancel,
            );
          }
        } finally {
          await database.close();
        }
      }
      return;
    }

    final stored =
        jsonDecode(await marker.readAsString()) as Map<String, dynamic>;
    final input = NotificationProbeInput.fromMap(
      Map<String, dynamic>.from(stored['input'] as Map),
    );
    expect(input.run, candidate.run);
    expect(input.stage, 'first');
    expect(
      stored['state'],
      'armed',
      reason: 'No repetir una prueba finalizada.',
    );
    final database = AlertaFoodDatabase(path: dbFile.path);
    try {
      // No crear una BD desaparecida desde la fase de verificación.
      expect(await dbFile.exists(), isTrue);
      final firstFile = await probeResult(input);
      final secondFile = await probeResult(input.successor);
      expect(
        await firstFile.exists(),
        isTrue,
        reason: 'No hay evidencia del primer worker.',
      );
      expect(
        await secondFile.exists(),
        isTrue,
        reason: 'No hay evidencia del sucesor.',
      );
      final first =
          jsonDecode(await firstFile.readAsString()) as Map<String, dynamic>;
      final second =
          jsonDecode(await secondFile.readAsString()) as Map<String, dynamic>;
      HeadlessProbeEvidence.validate(
        input: input,
        originProcessId: stored['originProcessId'] as int,
        armedAt: DateTime.parse(stored['armedAtUtc'] as String),
        first: first,
        second: second,
      );
      final connection = await database.connection;
      expect((await connection.query('foods')).single, stored['before']);
      final active = await notifications.getActiveNotifications();
      expect(
        active.where((n) => n.id == probeNotificationId && n.tag == input.run),
        hasLength(1),
      );
      // Esta marca solo certifica aserciones internas. La evidencia ADB de
      // ausencia de proceso/actividad sigue siendo requisito externo separado.
      await _write(marker, {...stored, 'state': 'verified_internal'});
    } finally {
      try {
        // Capturar antes de cancelar; reabrir UI no acredita ejecución headless.
        await recordProbeWorkInfo(diagnostic, input, ProbeStep.beforeCancel);
        await recordProbeWorkInfo(
          probeDiagnostics(input.successor, ProbeSource.controller),
          input.successor,
          ProbeStep.beforeCancel,
        );
        await Workmanager().cancelByTag(input.run);
        await recordProbeWorkInfo(diagnostic, input, ProbeStep.afterCancel);
        await recordProbeWorkInfo(
          probeDiagnostics(input.successor, ProbeSource.controller),
          input.successor,
          ProbeStep.afterCancel,
        );
      } finally {
        try {
          await notifications.cancel(id: probeNotificationId, tag: input.run);
          await android.deleteNotificationChannel(channelId: input.channel);
          await diagnostic.record(ProbeStep.cleanupFinished);
        } finally {
          await database.close();
        }
      }
    }
  });
}
