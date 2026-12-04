// POC inicial T-02, PREPARADA/NO EJECUTADA. No integra recordatorios reales.
// Solo tras autorización específica: mostrar permiso y un aviso genérico.
import 'dart:async';
import 'dart:convert';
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

import 'support/notification_probe_contract.dart';
import 'support/notification_probe_worker.dart';

Future<Map<String, dynamic>> awaitResult(
  WidgetTester tester,
  NotificationProbeInput input,
) async {
  final file = await probeResult(input);
  final elapsed = Stopwatch()..start();
  while (elapsed.elapsed < const Duration(minutes: 3)) {
    await tester.pump(const Duration(milliseconds: 250));
    if (await file.exists()) {
      return jsonDecode(await file.readAsString()) as Map<String, dynamic>;
    }
  }
  fail(
    'El worker ${input.stage} no confirmó resultado; no se declara entrega.',
  );
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'POC inicial: plugins, SQLite aislada, aviso y sucesor sin duplicar',
    (tester) async {
      final input = NotificationProbeInput(
        run: 'f2_09_probe_${DateTime.now().microsecondsSinceEpoch}',
        stage: 'first',
        expiresAt: DateTime.now().toUtc().add(const Duration(minutes: 8)),
        originIsolate: Isolate.current.hashCode,
      );
      final database = AlertaFoodDatabase(
        path: p.join(await getDatabasesPath(), input.databaseName),
      );
      final notifications = FlutterLocalNotificationsPlugin();
      final android = probeAndroid(notifications);
      var initialized = false;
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
        expect(await notifications.initialize(settings: probeSettings), isTrue);
        final permission = Completer<bool>();
        var permissionRequested = false;
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('es'),
            supportedLocales: const [Locale('es')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: Scaffold(
              appBar: AppBar(title: const Text('Prueba técnica de avisos')),
              body: SafeArea(
                child: ListView(
                  padding: const EdgeInsets.all(24),
                  children: [
                    const Text(
                      'Prueba aislada: un aviso genérico y silencioso. No usa tu inventario. '
                      'Android pedirá permiso; puedes rechazarlo, pero la entrega quedará sin validar.',
                    ),
                    FilledButton(
                      onPressed: () async {
                        if (permissionRequested) return;
                        permissionRequested = true;
                        try {
                          final granted =
                              await android.areNotificationsEnabled() == true ||
                              await android.requestNotificationsPermission() ==
                                  true;
                          if (!permission.isCompleted) {
                            permission.complete(granted);
                          }
                        } catch (error, stack) {
                          if (!permission.isCompleted) {
                            permission.completeError(error, stack);
                          }
                        }
                      },
                      child: const Text('Permitir aviso de prueba'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Permitir aviso de prueba'));
        await tester.pump();
        expect(
          await permission.future,
          isTrue,
          reason: 'Permiso denegado: no se validó la entrega, no repetir solicitudes.',
        );

        await Workmanager().initialize(notificationProbeDispatcher);
        initialized = true;
        await Workmanager().registerOneOffTask(
          input.uniqueName,
          probeTask,
          inputData: input.toMap(),
          tag: input.run,
          initialDelay: const Duration(seconds: 10),
          existingWorkPolicy: ExistingWorkPolicy.keep,
        );
        final first = await awaitResult(tester, input);
        expect(first['status'], 'posted', reason: '$first');
        expect(first['successorEnqueued'], isTrue);
        final second = await awaitResult(tester, input.successor);
        expect(second['status'], 'observed', reason: '$second');
        for (final result in [first, second]) {
          expect(result['recordCount'], 1);
          expect(result['thousandths'], 125);
          expect(result['zoneResolved'], isTrue);
          expect(result['differentIsolate'], isA<bool>());
        }
        final active = await notifications.getActiveNotifications();
        expect(
          active.where(
            (n) => n.id == probeNotificationId && n.tag == input.run,
          ),
          hasLength(1),
        );
        expect((await connection.query('foods')).single, before);
        // Un callback con UI viva puede ser in-process: esta prueba NO acredita
        // proceso cerrado, headless, periódico, reinicio, Doze ni entrega a09:00.
      } finally {
        // Limpiar solo nuestros trabajos/canal/aviso. Conservar BD y evidencias.
        try {
          if (initialized) await Workmanager().cancelByTag(input.run);
        } finally {
          try {
            await notifications.cancel(id: probeNotificationId, tag: input.run);
            await android.deleteNotificationChannel(channelId: input.channel);
          } finally {
            await tester.pumpWidget(const SizedBox());
            await database.close();
          }
        }
      }
    },
  );
}
