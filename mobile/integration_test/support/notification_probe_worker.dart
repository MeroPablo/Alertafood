// Exclusivo del target de integración. No importar desde la app normal.
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:alertafood/core/database/alertafood_database.dart';
import 'package:alertafood/features/foods/data/food_repository.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import 'package:workmanager/workmanager.dart';

import 'notification_probe_contract.dart';
import 'probe_diagnostic.dart';
import 'probe_diagnostic_io.dart';
import 'probe_bootstrap_diagnostic.dart';

const probeTask = 'alertafood.f2_09.probe';
const probeNotificationId = 20901;
const probeSettings = InitializationSettings(
  android: AndroidInitializationSettings('@mipmap/ic_launcher'),
);

AndroidFlutterLocalNotificationsPlugin probeAndroid(
  FlutterLocalNotificationsPlugin plugin,
) {
  final android = plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();
  if (android == null) throw StateError('La prueba solo admite Android.');
  return android;
}

Future<File> probeResult(NotificationProbeInput input) async =>
    File(p.join(await getDatabasesPath(), input.resultName));

@pragma('vm:entry-point')
void notificationProbeDispatcher() {
  recordProbeBootstrap(ProbeBootstrapStep.dispatcherEntered);
  WidgetsFlutterBinding.ensureInitialized();
  debugPrint('F2_09_PROBE dispatcher_entered');
  Workmanager().executeTask((task, data) async {
    if (task != probeTask || data == null) return true;
    late final NotificationProbeInput input;
    try {
      input = NotificationProbeInput.fromMap(data);
    } on FormatException {
      debugPrint('F2_09_PROBE input_rejected');
      return true; // No reintentar entradas inválidas ni abrir rutas arbitrarias.
    }
    recordProbeBootstrap(
      ProbeBootstrapStep.taskReceived,
      taskRun: input.run,
      phase: input.stage,
    );
    final diagnostic = probeDiagnostics(input, ProbeSource.worker);
    await diagnostic.record(ProbeStep.entered);
    File? output;
    AlertaFoodDatabase? database;
    var publishResult = false;
    var currentStep = ProbeStep.pathsResolved;
    final result = <String, Object?>{
      'stage': input.stage,
      'processId': pid,
      'startedAtUtc': DateTime.now().toUtc().toIso8601String(),
    };
    try {
      final root = await getDatabasesPath();
      output = File(p.join(root, input.resultName));
      final dbPath = p.join(root, input.databaseName);
      await diagnostic.record(currentStep);
      if (await output.exists()) {
        await diagnostic.record(currentStep, code: ProbeCode.alreadyCompleted);
        return true;
      }
      currentStep = ProbeStep.fixtureReady;
      // Nunca crear una base desde un callback con entrada ausente o caducada.
      if (input.expired(DateTime.now())) {
        await diagnostic.record(currentStep, code: ProbeCode.expired);
        return true;
      }
      if (!await File(dbPath).exists()) {
        await diagnostic.record(currentStep, code: ProbeCode.missingFixture);
        return true;
      }
      await diagnostic.record(currentStep);
      publishResult = true;
      database = AlertaFoodDatabase(path: dbPath);
      currentStep = ProbeStep.zoneReady;
      tz_data.initializeTimeZones();
      final zone = await FlutterTimezone.getLocalTimezone();
      final local = tz.TZDateTime.now(tz.getLocation(zone.identifier));
      await diagnostic.record(currentStep);
      currentStep = ProbeStep.rowsRead;
      final rows = await FoodRepository(database).list();
      if (rows.length != 1 || rows.single.name != 'Fixture técnico F2-09') {
        throw StateError('Fixture técnico inesperado.');
      }
      await diagnostic.record(currentStep);
      result.addAll({
        'recordCount': rows.length,
        'thousandths': rows.single.quantity.thousandths,
        'zoneResolved': local.location.name.isNotEmpty,
        // Diagnóstico: el plugin puede reutilizar el isolate UI. No llamar a
        // esto prueba headless; se requiere una ejecución sin proceso UI.
        'differentIsolate': Isolate.current.hashCode != input.originIsolate,
      });
      currentStep = ProbeStep.notificationsReady;
      final notifications = FlutterLocalNotificationsPlugin();
      if (await notifications.initialize(settings: probeSettings) != true) {
        throw StateError('No se inicializó el adaptador de avisos.');
      }
      await diagnostic.record(currentStep);
      currentStep = ProbeStep.notificationChecked;
      final android = probeAndroid(notifications);
      if (input.stage == 'first') {
        await android.createNotificationChannel(
          AndroidNotificationChannel(
            input.channel,
            'Prueba técnica AlertaFood',
            description: 'Canal aislado, temporal y sin datos del inventario.',
            importance: Importance.defaultImportance,
            playSound: false,
            enableVibration: false,
          ),
        );
        if (await android.areNotificationsEnabled() != true) {
          result['status'] = 'permission_denied';
        } else if (!input.expired(DateTime.now())) {
          await notifications.show(
            id: probeNotificationId,
            title: 'Prueba técnica AlertaFood',
            body: 'Aviso local de prueba. No usa tu inventario.',
            notificationDetails: NotificationDetails(
              android: AndroidNotificationDetails(
                input.channel,
                'Prueba técnica AlertaFood',
                importance: Importance.defaultImportance,
                playSound: false,
                enableVibration: false,
                tag: input.run,
                visibility: NotificationVisibility.private,
              ),
            ),
          );
          final active = await notifications.getActiveNotifications();
          result['status'] =
              active.any(
                (n) => n.id == probeNotificationId && n.tag == input.run,
              )
              ? 'posted'
              : 'not_visible';
        } else {
          result['status'] = 'expired';
        }
        await diagnostic.record(
          currentStep,
          code: probeNotificationCode(result['status']),
        );
        // Nombre distinto: encolar sucesor no reemplaza ni cancela este worker.
        if (!input.expired(DateTime.now())) {
          currentStep = ProbeStep.successorEnqueued;
          final next = input.successor;
          await Workmanager().registerOneOffTask(
            next.uniqueName,
            probeTask,
            inputData: next.toMap(),
            tag: input.run,
            initialDelay: const Duration(seconds: 10),
            existingWorkPolicy: ExistingWorkPolicy.keep,
          );
          result['successorEnqueued'] = true;
          await diagnostic.record(currentStep);
        }
      } else {
        // El sucesor comprueba el aviso, no vuelve a publicarlo.
        final active = await notifications.getActiveNotifications();
        result['status'] =
            active.any((n) => n.id == probeNotificationId && n.tag == input.run)
            ? 'observed'
            : 'not_visible';
        await diagnostic.record(
          currentStep,
          code: probeNotificationCode(result['status']),
        );
      }
    } catch (_) {
      result['status'] = 'error';
      result['errorCode'] = 'operation_failed';
      await diagnostic.record(currentStep, code: ProbeCode.operationFailed);
    } finally {
      try {
        if (database != null) {
          await database.close();
          await diagnostic.record(ProbeStep.databaseClosed);
        }
      } catch (_) {
        result['status'] = 'error';
        result['errorCode'] = 'close_failed';
        await diagnostic.record(
          ProbeStep.databaseClosed,
          code: ProbeCode.operationFailed,
        );
      }
      // No sobrescribir resultados previos ni crear éxito para entradas rechazadas.
      if (publishResult && output != null) {
        try {
          result['completedAtUtc'] = DateTime.now().toUtc().toIso8601String();
          final temporary = File('${output.path}.pending');
          await temporary.writeAsString(jsonEncode(result), flush: true);
          await temporary.rename(output.path);
          await diagnostic.record(ProbeStep.resultWritten);
        } catch (_) {
          await diagnostic.record(
            ProbeStep.resultWritten,
            code: ProbeCode.operationFailed,
          );
        }
      }
    }
    return true; // Los fallos quedan explícitos; no generar avisos por retry.
  });
}
