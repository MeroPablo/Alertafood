// Adaptador exclusivo del target manual; no usa la BD personal ni runApp normal.
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:alertafood/core/database/alertafood_database.dart';
import 'package:alertafood/core/time/civil_date.dart';
import 'package:alertafood/features/foods/data/food_record.dart';
import 'package:alertafood/features/foods/data/food_repository.dart';
import 'package:alertafood/features/foods/domain/quantity.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:workmanager/workmanager.dart';

import '../../integration_test/support/notification_probe_contract.dart';
import '../../integration_test/support/notification_probe_worker.dart';
import '../../integration_test/support/probe_diagnostic.dart';
import '../../integration_test/support/probe_diagnostic_io.dart';
import 'minimal_probe_controller.dart';
import 'minimal_probe_evidence.dart';

final class MinimalProbeStore implements MinimalProbePort {
  MinimalProbeStore(String run)
    : reference = NotificationProbeInput(
        run: run,
        stage: 'first',
        expiresAt: DateTime.utc(2100),
        originIsolate: 1,
      );

  // Valida nombre antes de cualquier IO. Entrada real se crea solo al armar.
  final NotificationProbeInput reference;
  Future<File> get _marker async =>
      File(p.join(await getDatabasesPath(), '${reference.run}_minimal.json'));
  Future<String> get _databasePath async =>
      p.join(await getDatabasesPath(), reference.databaseName);

  Future<Map<String, dynamic>> _readMarker() async {
    final values = jsonDecode(
      await (await _marker).readAsString(),
    ) as Map<String, dynamic>;
    final input = NotificationProbeInput.fromMap(
      Map<String, dynamic>.from(values['input'] as Map),
    );
    if (input.run != reference.run || input.stage != 'first') {
      throw const FormatException('Marcador ajeno al ensayo.');
    }
    return values;
  }

  Future<void> _writeMarker(Map<String, dynamic> values) async {
    final output = await _marker;
    final temporary = File('${output.path}.pending');
    await temporary.writeAsString(jsonEncode(values), flush: true);
    await temporary.rename(output.path);
  }

  @override
  Future<MinimalProbeStatus> load() async {
    if (await (await _marker).exists()) {
      final marker = await _readMarker();
      return switch (marker['state']) {
        'armed' => MinimalProbeStatus.armed,
        'cleaned' => MinimalProbeStatus.cleaned,
        _ => MinimalProbeStatus.blocked,
      };
    }
    return await File(await _databasePath).exists()
        ? MinimalProbeStatus.blocked
        : MinimalProbeStatus.fresh;
  }

  @override
  Future<void> arm() async {
    if (await load() != MinimalProbeStatus.fresh) {
      throw StateError('No reutilizar fixture.');
    }
    final notifications = FlutterLocalNotificationsPlugin();
    if (await notifications.initialize(settings: probeSettings) != true ||
        await probeAndroid(notifications).areNotificationsEnabled() != true) {
      throw StateError('Se requiere permiso previo; no se solicita de nuevo.');
    }
    final now = DateTime.now().toUtc();
    final input = NotificationProbeInput(
      run: reference.run,
      stage: 'first',
      expiresAt: now.add(const Duration(minutes: 8)),
      originIsolate: Isolate.current.hashCode,
    );
    final database = AlertaFoodDatabase(path: await _databasePath);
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
      await _writeMarker({
        'state': 'armed',
        'input': input.toMap(),
        'originProcessId': pid,
        'armedAtUtc': now.toIso8601String(),
        'before': (await connection.query('foods')).single,
      });
      await Workmanager().initialize(notificationProbeDispatcher);
      await Workmanager().registerOneOffTask(
        input.uniqueName,
        probeTask,
        inputData: input.toMap(),
        tag: input.run,
        initialDelay: const Duration(seconds: 90),
        existingWorkPolicy: ExistingWorkPolicy.keep,
      );
      if (!await Workmanager().isScheduledByUniqueName(input.uniqueName)) {
        throw StateError('No se confirmó el registro del trabajo.');
      }
      await recordProbeWorkInfo(
        probeDiagnostics(input, ProbeSource.controller),
        input,
        ProbeStep.armed,
      );
      handedOff = true;
    } finally {
      try {
        if (!handedOff) await cleanup();
      } finally {
        await database.close();
      }
    }
  }

  @override
  Future<void> inspect() async {
    final marker = await _readMarker();
    final input = NotificationProbeInput.fromMap(
      Map<String, dynamic>.from(marker['input'] as Map),
    );
    if (marker['state'] != 'armed' ||
        !await File(await _databasePath).exists()) {
      throw StateError('Fixture no disponible para verificar.');
    }
    final first = jsonDecode(
      await (await probeResult(input)).readAsString(),
    ) as Map<String, dynamic>;
    final second = jsonDecode(
      await (await probeResult(input.successor)).readAsString(),
    ) as Map<String, dynamic>;
    MinimalProbeEvidence.validate(
      input: input,
      armedAt: DateTime.parse(marker['armedAtUtc'] as String),
      first: first,
      second: second,
    );
    final database = AlertaFoodDatabase(path: await _databasePath);
    try {
      final connection = await database.connection;
      if (!MinimalProbeEvidence.sameRow(
        Map<String, dynamic>.from(marker['before'] as Map),
        (await connection.query('foods')).single,
      )) {
        throw StateError('El fixture no conserva su snapshot.');
      }
    } finally {
      await database.close();
    }
    final active = await FlutterLocalNotificationsPlugin()
        .getActiveNotifications();
    if (active
            .where((n) => n.id == probeNotificationId && n.tag == input.run)
            .length !=
        1) {
      throw StateError('No se confirmó un único aviso propio.');
    }
  }

  @override
  Future<void> cleanup() async {
    final log = probeDiagnostics(reference, ProbeSource.controller);
    for (final input in [reference, reference.successor]) {
      await recordProbeWorkInfo(
        probeDiagnostics(input, ProbeSource.controller),
        input,
        ProbeStep.beforeCancel,
      );
    }
    try {
      await Workmanager().cancelByTag(reference.run);
    } finally {
      final notifications = FlutterLocalNotificationsPlugin();
      if (await notifications.initialize(settings: probeSettings) != true) {
        throw StateError('No se inicializó la limpieza de avisos.');
      }
      await notifications.cancel(id: probeNotificationId, tag: reference.run);
      await probeAndroid(notifications)
          .deleteNotificationChannel(channelId: reference.channel);
    }
    for (final input in [reference, reference.successor]) {
      await recordProbeWorkInfo(
        probeDiagnostics(input, ProbeSource.controller),
        input,
        ProbeStep.afterCancel,
      );
    }
    final active = await FlutterLocalNotificationsPlugin()
        .getActiveNotifications();
    if (active.any(
      (n) => n.id == probeNotificationId && n.tag == reference.run,
    )) {
      throw StateError('Aviso propio aún activo.');
    }
    if (await (await _marker).exists()) {
      final marker = await _readMarker();
      await _writeMarker({...marker, 'state': 'cleaned'});
    }
    await log.record(ProbeStep.cleanupFinished);
    // cancelByTag solicita cancelación: no garantiza parar una instrucción ya
    // activa. Comprobar estado/finalización externamente antes de restaurar.
  }
}
