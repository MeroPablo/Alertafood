import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../integration_test/support/notification_probe_contract.dart';
import '../tool/f2_09_minimal_probe.dart';
import '../tool/minimal_probe/minimal_probe_controller.dart';
import '../tool/minimal_probe/minimal_probe_evidence.dart';
import '../tool/minimal_probe/minimal_probe_store.dart';

class _Port implements MinimalProbePort {
  MinimalProbeStatus initial = MinimalProbeStatus.fresh;
  bool failLoad = false,
      failArm = false,
      failInspect = false,
      failCleanup = false;
  int arms = 0, inspections = 0, cleanups = 0;
  Completer<void>? armGate;
  @override
  Future<MinimalProbeStatus> load() async {
    if (failLoad) throw StateError('privado');
    return initial;
  }

  @override
  Future<void> arm() async {
    arms++;
    if (armGate != null) await armGate!.future;
    if (failArm) throw StateError('privado');
  }

  @override
  Future<void> inspect() async {
    inspections++;
    if (failInspect) throw StateError('privado');
  }

  @override
  Future<void> cleanup() async {
    cleanups++;
    if (failCleanup) throw StateError('privado');
  }
}

void main() {
  test('Sin carga inicial no se puede armar ni verificar', () {
    final controller = MinimalProbeController(_Port());
    expect(controller.canArm, isFalse);
    expect(controller.canCheck, isFalse);
  });
  test('Armado no se presenta como entrega ni se repite', () async {
    final port = _Port();
    final controller = MinimalProbeController(port);
    await controller.load();
    expect(controller.canArm, isTrue);
    await controller.arm();
    await controller.arm();
    expect(port.arms, 1);
    expect(controller.status, MinimalProbeStatus.armed);
    expect(controller.message, contains('no entrega validada'));
    expect(controller.canArm, isFalse);
  });
  test('Doble pulsación pendiente no encola ni limpia de nuevo', () async {
    final port = _Port()..armGate = Completer<void>();
    final controller = MinimalProbeController(port);
    await controller.load();
    final pending = controller.arm();
    expect(controller.busy, isTrue);
    await controller.arm();
    await controller.checkAndClean();
    expect(port.arms, 1);
    expect(port.cleanups, 0);
    port.armGate!.complete();
    await pending;
    expect(controller.busy, isFalse);
  });
  for (final status in [
    MinimalProbeStatus.armed,
    MinimalProbeStatus.cleaned,
    MinimalProbeStatus.blocked,
  ]) {
    test('Artefacto previo $status nunca se rearma', () async {
      final port = _Port()..initial = status;
      final controller = MinimalProbeController(port);
      await controller.load();
      await controller.arm();
      expect(port.arms, 0);
    });
  }
  test('Lectura fallida bloquea armado y permite limpieza propia', () async {
    final controller = MinimalProbeController(_Port()..failLoad = true);
    await controller.load();
    expect(controller.status, MinimalProbeStatus.blocked);
    expect(controller.canArm, isFalse);
    expect(controller.canCheck, isTrue);
    expect(controller.message, isNot(contains('privado')));
  });
  test('Armado fallido no se reintenta ni expone error del plugin', () async {
    final port = _Port()..failArm = true;
    final controller = MinimalProbeController(port);
    await controller.load();
    await controller.arm();
    await controller.arm();
    expect(port.arms, 1);
    expect(controller.status, MinimalProbeStatus.blocked);
    expect(controller.message, isNot(contains('privado')));
  });
  test(
    'Verificación fallida conserva limpieza, nunca publica ni aprueba',
    () async {
      final port = _Port()
        ..initial = MinimalProbeStatus.armed
        ..failInspect = true;
      final controller = MinimalProbeController(port);
      await controller.load();
      await controller.checkAndClean();
      expect(port.cleanups, 1);
      expect(port.arms, 0);
      expect(controller.status, MinimalProbeStatus.cleaned);
      expect(controller.message, contains('no validado'));
    },
  );
  test('Éxito interno no se anuncia como prueba de proceso cerrado', () async {
    final port = _Port()..initial = MinimalProbeStatus.armed;
    final controller = MinimalProbeController(port);
    await controller.load();
    await controller.checkAndClean();
    expect(controller.message, contains('No acredita proceso cerrado'));
    expect(port.cleanups, 1);
    await controller.checkAndClean();
    expect(port.inspections, 1);
    expect(port.cleanups, 1);
  });
  test('Limpieza fallida no se anuncia completada ni rearma', () async {
    final controller = MinimalProbeController(
      _Port()
        ..initial = MinimalProbeStatus.armed
        ..failCleanup = true,
    );
    await controller.load();
    await controller.checkAndClean();
    expect(controller.status, MinimalProbeStatus.blocked);
    expect(controller.message, contains('Limpieza incompleta'));
    expect(controller.canArm, isFalse);
  });
  test('Run inválido falla antes de crear el adaptador o llamar plugins', () {
    for (final run in ['', 'alertafood', '../alertafood', 'f2_09_probe_1']) {
      expect(() => MinimalProbeStore(run), throwsFormatException);
    }
  });

  final armed = DateTime.utc(2027, 5, 10, 12);
  final input = NotificationProbeInput(
    run: 'f2_09_probe_1796000000000003',
    stage: 'first',
    expiresAt: armed.add(const Duration(minutes: 8)),
    originIsolate: 123,
  );
  Map<String, dynamic> result(String phase) => {
    'stage': phase,
    'status': phase == 'first' ? 'posted' : 'observed',
    'recordCount': 1,
    'thousandths': 125,
    'zoneResolved': true,
    'processId': 100,
    'startedAtUtc': armed
        .add(Duration(seconds: phase == 'first' ? 90 : 110))
        .toIso8601String(),
    'completedAtUtc': armed
        .add(Duration(seconds: phase == 'first' ? 95 : 115))
        .toIso8601String(),
    if (phase == 'first') 'successorEnqueued': true,
  };
  void validate({
    Map<String, dynamic>? first,
    Map<String, dynamic>? second,
    DateTime? at,
  }) => MinimalProbeEvidence.validate(
    input: input,
    armedAt: at ?? armed,
    first: first ?? result('first'),
    second: second ?? result('second'),
  );
  test('Ciclo funcional permite mismo PID, sin afirmar headless', () {
    expect(() => validate(), returnsNormally);
  });
  test('Rechaza estados, campos, cantidad, zona o proceso no acreditados', () {
    for (final change in <Map<String, dynamic>>[
      {'status': 'permission_denied'},
      {'status': 'expired'},
      {'stage': 'second'},
      {'recordCount': 0},
      {'thousandths': 126},
      {'zoneResolved': false},
      {'processId': null},
      {'processId': 0},
      {'processId': '100'},
      {'successorEnqueued': false},
    ]) {
      expect(
        () => validate(first: {...result('first'), ...change}),
        throwsFormatException,
      );
    }
    expect(
      () => validate(second: {...result('second'), 'status': 'posted'}),
      throwsFormatException,
    );
  });
  test('Rechaza plazos inválidos, no UTC y secuencia invertida', () {
    expect(() => validate(at: input.expiresAt), throwsFormatException);
    expect(
      () => validate(at: DateTime(2027, 5, 10, 12)),
      throwsFormatException,
    );
    for (final change in <Map<String, dynamic>>[
      {'startedAtUtc': 'inválido'},
      {'startedAtUtc': '2027-05-10T12:01:30'},
      {
        'startedAtUtc': armed
            .subtract(const Duration(seconds: 1))
            .toIso8601String(),
      },
      {'completedAtUtc': armed.toIso8601String()},
      {'completedAtUtc': input.expiresAt.toIso8601String()},
    ]) {
      expect(
        () => validate(first: {...result('first'), ...change}),
        throwsFormatException,
      );
    }
    expect(
      () => validate(
        second: {
          ...result('second'),
          'startedAtUtc': armed
              .add(const Duration(seconds: 91))
              .toIso8601String(),
        },
      ),
      throwsFormatException,
    );
  });
  test('Snapshot compara campos, no orden JSON; conserva otros metadatos', () {
    expect(
      MinimalProbeEvidence.sameRow(
        {'id': 1, 'quantity': 125},
        {'quantity': 125, 'id': 1},
      ),
      isTrue,
    );
    expect(MinimalProbeEvidence.sameRow({'id': 1}, {'id': 2}), isFalse);
    expect(MinimalProbeEvidence.sameRow({'id': 1}, {'otro': 1}), isFalse);
    expect(
      MinimalProbeEvidence.sameRow({'id': 1}, {'id': 1, 'notes': ''}),
      isFalse,
    );
  });
  testWidgets('Vista manual arma solo al pulsar y bloquea segundo armado', (
    tester,
  ) async {
    final port = _Port();
    final controller = MinimalProbeController(port);
    await tester.pumpWidget(
      MaterialApp(home: MinimalProbeScreen(controller: controller)),
    );
    await tester.pumpAndSettle();
    expect(port.arms, 0);
    await tester.tap(find.text('Armar prueba aislada'));
    await tester.pumpAndSettle();
    expect(port.arms, 1);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    expect(find.textContaining('no entrega validada'), findsOneWidget);
  });
  testWidgets(
    'Vista admite limpieza fallida y texto ampliado sin SQL ni plugins',
    (tester) async {
      tester.view.physicalSize = const Size(640, 360);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        tester.platformDispatcher.clearTextScaleFactorTestValue();
      });
      final controller = MinimalProbeController(
        _Port()
          ..initial = MinimalProbeStatus.armed
          ..failCleanup = true,
      );
      await tester.pumpWidget(
        MaterialApp(home: MinimalProbeScreen(controller: controller)),
      );
      await tester.pumpAndSettle();
      final button = find.text('Verificar y limpiar prueba');
      await tester.scrollUntilVisible(
        button,
        160,
        scrollable: find.byType(Scrollable),
        maxScrolls: 20,
      );
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(controller.message, contains('Limpieza incompleta'));
      expect(tester.takeException(), isNull);
    },
  );
}
