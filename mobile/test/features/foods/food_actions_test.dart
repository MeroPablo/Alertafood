import 'dart:async';

import 'package:alertafood/app/router.dart';
import 'package:alertafood/core/database/data_error.dart';
import 'package:alertafood/core/time/civil_date.dart';
import 'package:alertafood/features/foods/application/food_providers.dart';
import 'package:alertafood/features/foods/data/food_record.dart';
import 'package:alertafood/features/foods/domain/quantity.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../food_test_support.dart';

ProviderContainer container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));

Future<void> route(WidgetTester tester, String location) async {
  container(tester).read(routerProvider).go(location);
  await tester.pumpAndSettle();
}

Future<void> openDetail(
  WidgetTester tester,
  FakeFoods foods, {
  FakeCategories? categories,
}) async {
  await tester.pumpWidget(testApp(foods, categories: categories));
  await tester.pumpAndSettle();
  await route(tester, '/alimentos/7');
}

Future<void> openEdit(
  WidgetTester tester,
  FakeFoods foods, {
  FakeCategories? categories,
}) async {
  await openDetail(tester, foods, categories: categories);
  await route(tester, '/alimentos/7/editar');
}

Future<void> action(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text).last);
  await tester.pumpAndSettle();
  await tester.tap(find.text(text).last);
  await tester.pumpAndSettle();
}

FakeFoods fixture() => FakeFoods()
  ..rows.add(
    foodRecord(
      id: 7,
      name: 'Yogur',
      categoryId: 1,
      notes: 'Notas originales',
      entryDate: CivilDate(2027, 4, 30),
      createdAt: DateTime.utc(2027, 4, 30, 8),
      quantity: Quantity.parse('0,125', unit: QuantityUnit.liter),
    ),
  );

void main() {
  testWidgets(
    'Cambiar ID de edición carga otro snapshot sin modificar el anterior',
    (tester) async {
      final foods = fixture()
        ..rows.add(foodRecord(id: 19, name: 'Otro alimento'));
      await openEdit(tester, foods);
      await enter(tester, 'Nombre', 'Borrador anterior');
      await route(tester, '/alimentos/19/editar');
      expect(
        tester.widget<TextField>(input('Nombre')).controller!.text,
        'Otro alimento',
      );
      await enter(tester, 'Nombre', 'Otro actualizado');
      await tapSave(tester);
      await tester.pumpAndSettle();
      expect(foods.updatedIds, [19]);
      expect(foods.rows.singleWhere((row) => row.id == 7).name, 'Yogur');
    },
  );

  testWidgets('Cambiar ID con confirmación abierta no elimina otro alimento', (
    tester,
  ) async {
    final foods = fixture()
      ..rows.add(foodRecord(id: 19, name: 'Conservar otro'));
    await openDetail(tester, foods);
    await action(tester, 'Eliminar');
    await route(tester, '/alimentos/19');
    if (find.text('¿Eliminar este alimento?').evaluate().isNotEmpty) {
      await action(tester, 'Eliminar');
    }
    expect(foods.deleteCalls, 0);
    expect(foods.rows, hasLength(2));
    expect(
      foods.rows.singleWhere((row) => row.id == 19).name,
      'Conservar otro',
    );
  });

  testWidgets(
    'Fila abre el ID correcto y muestra detalle completo; atrás inventario',
    (tester) async {
      final foods = fixture()..rows.add(foodRecord(id: 19, name: 'Otro'));
      await tester.pumpWidget(testApp(foods));
      await tester.pumpAndSettle();
      await action(tester, 'Yogur');
      expect(foods.readIds, [7]);
      expect(find.text('Detalle del alimento'), findsOneWidget);
      expect(find.text('0,125 L'), findsOneWidget);
      expect(find.text('Lácteos'), findsOneWidget);
      expect(find.text('Caducidad: 10/05/2027'), findsOneWidget);
      expect(find.text('Fecha de entrada: 30/04/2027'), findsOneWidget);
      expect(find.text('Notas originales'), findsOneWidget);
      expect(find.text('Próximo a vencer · Vence hoy'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(
        container(tester)
            .read(routerProvider)
            .routeInformationProvider
            .value
            .uri
            .path,
        '/inventario',
      );
      await tester.scrollUntilVisible(
        find.text('Inventario'),
        -200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Inventario'), findsOneWidget);
    },
  );

  testWidgets('Detalle carga, error seguro y reintento sin falso inexistente', (
    tester,
  ) async {
    final foods = fixture();
    await tester.pumpWidget(testApp(foods));
    await tester.pumpAndSettle();
    foods.detailLoading = Completer<FoodRecord>();
    container(tester).read(routerProvider).go('/alimentos/7');
    await tester.pump();
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    foods.detailLoading!.completeError(Exception('SQL privado'));
    foods.detailLoading = null;
    await tester.pumpAndSettle();
    expect(
      find.textContaining('No se pudo cargar el alimento'),
      findsOneWidget,
    );
    expect(find.textContaining('SQL privado'), findsNothing);
    expect(find.text('El alimento ya no está disponible'), findsNothing);
    await action(tester, 'Reintentar');
    expect(find.text('Yogur'), findsOneWidget);
    expect(foods.getCalls, 2);
  });

  for (final location in ['/alimentos/7', '/alimentos/7/editar']) {
    testWidgets(
      'Inexistente $location no ofrece formulario vacío ni recreación',
      (tester) async {
        final foods = FakeFoods();
        await tester.pumpWidget(testApp(foods));
        await tester.pumpAndSettle();
        await route(tester, location);
        expect(find.text('El alimento ya no está disponible'), findsOneWidget);
        expect(input('Nombre'), findsNothing);
        expect(find.text('Guardar'), findsNothing);
        await action(tester, 'Volver al inventario');
        expect(find.text('Inventario'), findsOneWidget);
        expect(foods.createCalls + foods.updateCalls + foods.deleteCalls, 0);
      },
    );
  }

  testWidgets(
    'Editor precargado conserva entrada, cantidad exacta y categoría; refresco no resetea borrador',
    (tester) async {
      final foods = fixture();
      await openEdit(tester, foods);
      expect(
        tester.widget<TextField>(input('Nombre')).controller!.text,
        'Yogur',
      );
      expect(
        tester.widget<TextField>(input('Cantidad')).controller!.text,
        '0,125',
      );
      expect(
        tester
            .widget<TextField>(input('Caducidad (DD/MM/AAAA)'))
            .controller!
            .text,
        '10/05/2027',
      );
      expect(
        tester.widget<TextField>(input('Notas (opcional)')).controller!.text,
        'Notas originales',
      );
      expect(find.textContaining('30/04/2027 (solo lectura)'), findsOneWidget);
      expect(find.text('Lácteos'), findsOneWidget);
      await enter(tester, 'Nombre', 'Borrador local');
      container(tester).invalidate(foodDetailProvider(7));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(input('Nombre')).controller!.text,
        'Borrador local',
      );
      await selectUnit(tester, unit: 'kg');
      expect(
        tester.widget<TextField>(input('Cantidad')).controller!.text,
        '0,125',
      );
      expect(foods.updateCalls, 0);
    },
  );

  testWidgets('Restaurar snapshot elimina dirty; cancelar no escribe', (
    tester,
  ) async {
    final foods = fixture();
    await openEdit(tester, foods);
    await enter(tester, 'Nombre', 'Temporal');
    await enter(tester, 'Nombre', 'Yogur');
    await enter(tester, 'Cantidad', '12');
    await enter(tester, 'Cantidad', '0,125');
    await selectUnit(tester, unit: 'kg');
    await selectUnit(tester);
    await enter(tester, 'Caducidad (DD/MM/AAAA)', '11/05/2027');
    await enter(tester, 'Caducidad (DD/MM/AAAA)', '10/05/2027');
    await enter(tester, 'Notas (opcional)', 'Cambiar');
    await enter(tester, 'Notas (opcional)', 'Notas originales');
    await action(tester, 'Cancelar');
    expect(find.text('¿Descartar los cambios?'), findsNothing);
    expect(find.text('Detalle del alimento'), findsOneWidget);
    expect(foods.updateCalls, 0);
  });

  for (final back in ['AppBar', 'Android']) {
    testWidgets('Detalle directo: atrás $back siempre lleva al inventario', (
      tester,
    ) async {
      final foods = fixture();
      await openDetail(tester, foods);
      if (back == 'AppBar') {
        await tester.tap(find.byTooltip('Volver al inventario'));
      } else {
        await tester.binding.handlePopRoute();
      }
      await tester.pumpAndSettle();
      expect(find.text('Inventario'), findsOneWidget);
      expect(foods.updateCalls + foods.deleteCalls, 0);
    });
  }

  testWidgets(
    'Editor carga/error/reintento sin presentar un formulario vacío',
    (tester) async {
      final foods = fixture();
      await tester.pumpWidget(testApp(foods));
      await tester.pumpAndSettle();
      foods.detailLoading = Completer<FoodRecord>();
      container(tester).read(routerProvider).go('/alimentos/7/editar');
      await tester.pump();
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(input('Nombre'), findsNothing);
      foods.detailLoading!.completeError(
        const DataError(DataErrorKind.storage, 'privado'),
      );
      foods.detailLoading = null;
      await tester.pumpAndSettle();
      expect(
        find.textContaining('No se pudo cargar el alimento'),
        findsOneWidget,
      );
      expect(input('Nombre'), findsNothing);
      expect(find.textContaining('privado'), findsNothing);
      await action(tester, 'Reintentar');
      expect(
        tester.widget<TextField>(input('Nombre')).controller!.text,
        'Yogur',
      );
      expect(foods.updateCalls, 0);
    },
  );

  testWidgets(
    'Edición reutiliza límites Unicode, rango exacto y validación gregoriana',
    (tester) async {
      final foods = fixture();
      await openEdit(tester, foods);
      for (final value in [' ', 'Á' * 101]) {
        await enter(tester, 'Nombre', value);
        await tapSave(tester);
        await tester.pumpAndSettle();
        expect(foods.updateCalls, 0);
        expect(
          tester.widget<TextField>(input('Nombre')).controller!.text,
          value,
        );
      }
      await enter(tester, 'Nombre', 'Yogur');
      for (final value in ['0', '1000000', '1,234.56']) {
        await enter(tester, 'Cantidad', value);
        await tapSave(tester);
        await tester.pumpAndSettle();
        expect(foods.updateCalls, 0);
      }
      await enter(tester, 'Cantidad', '0,125');
      await enter(tester, 'Caducidad (DD/MM/AAAA)', '31/02/2027');
      await tapSave(tester);
      await tester.pumpAndSettle();
      expect(find.textContaining('fecha gregoriana válida'), findsOneWidget);
      await enter(tester, 'Caducidad (DD/MM/AAAA)', '10/05/2027');
      await enter(tester, 'Notas (opcional)', 'N' * 501);
      await tapSave(tester);
      await tester.pumpAndSettle();
      expect(foods.updateCalls, 0);
      expect(foods.rows.single.name, 'Yogur');
    },
  );

  for (final exit in ['Cancelar', 'AppBar', 'Android']) {
    testWidgets('Editar con cambios: $exit confirma descarte sin escribir', (
      tester,
    ) async {
      final foods = fixture();
      await openEdit(tester, foods);
      await enter(tester, 'Notas (opcional)', 'No persistir');
      if (exit == 'Cancelar') {
        await action(tester, 'Cancelar');
      } else if (exit == 'AppBar') {
        await tester.tap(find.byTooltip('Volver al detalle'));
        await tester.pumpAndSettle();
      } else {
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
      }
      expect(find.text('¿Descartar los cambios?'), findsOneWidget);
      await action(tester, 'Seguir editando');
      expect(
        tester.widget<TextField>(input('Notas (opcional)')).controller!.text,
        'No persistir',
      );
      await action(tester, 'Cancelar');
      await action(tester, 'Descartar');
      expect(find.text('Detalle del alimento'), findsOneWidget);
      expect(foods.rows.single.notes, 'Notas originales');
      expect(foods.updateCalls + foods.createCalls, 0);
    });
  }

  testWidgets(
    'Editar guarda mismo ID/entrada/createdAt; pasado avisa, inventario actualizado',
    (tester) async {
      final foods = fixture();
      final original = foods.rows.single;
      await openEdit(tester, foods);
      await enter(tester, 'Nombre', 'Yogur actualizado');
      await enter(tester, 'Cantidad', '0,001');
      await enter(tester, 'Caducidad (DD/MM/AAAA)', '09/05/2027');
      await enter(tester, 'Notas (opcional)', 'Notas nuevas');
      expect(
        find.textContaining('Este alimento ya está caducado'),
        findsOneWidget,
      );
      await tapSave(tester);
      await tester.pumpAndSettle();
      expect(find.text('Detalle del alimento'), findsOneWidget);
      expect(find.text('Yogur actualizado'), findsOneWidget);
      expect(find.text('Caducado · Venció hace 1 día'), findsOneWidget);
      expect(foods.updatedIds, [7]);
      expect(foods.createCalls, 0);
      expect(foods.rows.single.id, 7);
      expect(foods.rows.single.entryDate, original.entryDate);
      expect(foods.rows.single.createdAt, original.createdAt);
      expect(foods.rows.single.quantity.thousandths, 1);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Inventario'), findsOneWidget);
      expect(find.text('Yogur actualizado'), findsOneWidget);
    },
  );

  testWidgets(
    'Edición inválida no escribe; error de almacenamiento preserva todos los campos y reintenta',
    (tester) async {
      final foods = fixture();
      await openEdit(tester, foods);
      await enter(tester, 'Cantidad', '1,2345');
      await tapSave(tester);
      await tester.pumpAndSettle();
      expect(
        find.text('Introduce una cantidad con hasta tres decimales.'),
        findsOneWidget,
      );
      expect(foods.updateCalls, 0);
      await enter(tester, 'Nombre', 'Nombre conservado');
      await enter(tester, 'Cantidad', '1,125');
      await selectUnit(tester, unit: 'kg');
      await enter(tester, 'Caducidad (DD/MM/AAAA)', '14/05/2027');
      await enter(tester, 'Notas (opcional)', 'Notas conservadas');
      foods.updateError = const DataError(DataErrorKind.storage, 'SQL privado');
      await tapSave(tester);
      await tester.pumpAndSettle();
      expect(
        find.textContaining('No se pudo guardar el alimento'),
        findsOneWidget,
      );
      expect(find.textContaining('SQL privado'), findsNothing);
      for (final entry in {
        'Nombre': 'Nombre conservado',
        'Cantidad': '1,125',
        'Caducidad (DD/MM/AAAA)': '14/05/2027',
        'Notas (opcional)': 'Notas conservadas',
      }.entries) {
        expect(
          tester.widget<TextField>(input(entry.key)).controller!.text,
          entry.value,
        );
      }
      expect(find.text('kg'), findsOneWidget);
      expect(find.text('Lácteos'), findsOneWidget);
      expect(foods.rows.single.name, 'Yogur');
      foods.updateError = null;
      await tapSave(tester);
      await tester.pumpAndSettle();
      expect(foods.updateCalls, 2);
      expect(foods.rows, hasLength(1));
      expect(find.text('Detalle del alimento'), findsOneWidget);
    },
  );

  testWidgets(
    'Edición pendiente bloquea doble envío y atrás; sin éxito antes de commit',
    (tester) async {
      final foods = fixture()..updating = Completer<void>();
      await openEdit(tester, foods);
      await enter(tester, 'Nombre', 'Actualizado');
      await tester.ensureVisible(find.text('Guardar'));
      await tester.tap(find.text('Guardar'));
      await tester.tap(find.text('Guardar'), warnIfMissed: false);
      await tester.pump();
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(foods.updateCalls, 1);
      expect(find.text('Guardando…'), findsOneWidget);
      expect(find.text('¿Descartar los cambios?'), findsNothing);
      expect(tester.widget<TextField>(input('Nombre')).enabled, isFalse);
      expect(foods.rows.single.name, 'Yogur');
      foods.updating!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Detalle del alimento'), findsOneWidget);
      expect(foods.rows.single.name, 'Actualizado');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Registro desaparecido al guardar informa y no recrea', (
    tester,
  ) async {
    final foods = fixture();
    await openEdit(tester, foods);
    await enter(tester, 'Nombre', 'Intento');
    foods.rows.clear();
    await tapSave(tester);
    await tester.pumpAndSettle();
    expect(
      find.textContaining('El alimento ya no está disponible'),
      findsOneWidget,
    );
    expect(find.textContaining('Alimento guardado.'), findsNothing);
    await tapSave(tester);
    expect(foods.updateCalls, 1);
    expect(foods.createCalls, 0);
    await action(tester, 'Volver al inventario');
    expect(find.text('No tienes alimentos'), findsOneWidget);
  });

  testWidgets(
    'Categoría desaparecida en edición conserva borrador y permite Sin categoría',
    (tester) async {
      final foods = fixture();
      final categories = FakeCategories();
      await openEdit(tester, foods, categories: categories);
      await enter(tester, 'Nombre', 'Conservar');
      foods.updateError = const DataError(
        DataErrorKind.notFound,
        'La categoría seleccionada ya no existe.',
      );
      categories.rows.clear();
      await tapSave(tester);
      await tester.pumpAndSettle();
      expect(
        find.textContaining('La categoría seleccionada ya no está disponible'),
        findsOneWidget,
      );
      expect(
        tester.widget<TextField>(input('Nombre')).controller!.text,
        'Conservar',
      );
      final selector = find.byType(DropdownButtonFormField<int>);
      await tester.ensureVisible(selector);
      await tester.tap(selector);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sin categoría').last);
      await tester.pumpAndSettle();
      foods.updateError = null;
      await tapSave(tester);
      await tester.pumpAndSettle();
      expect(foods.rows.single.categoryId, isNull);
      expect(find.text('Detalle del alimento'), findsOneWidget);
    },
  );

  testWidgets(
    'Update confirmado + lectura fallida: reintentar lectura nunca repite update',
    (tester) async {
      final foods = fixture()..updating = Completer<void>();
      await openEdit(tester, foods);
      await enter(tester, 'Nombre', 'Persistido');
      await tapSave(tester);
      foods.detailError = const DataError(DataErrorKind.storage, 'privado');
      foods.updating!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Detalle del alimento'), findsOneWidget);
      expect(
        find.textContaining('No se pudo cargar el alimento'),
        findsOneWidget,
      );
      expect(foods.rows.single.name, 'Persistido');
      expect(foods.updateCalls, 1);
      foods.detailError = null;
      await action(tester, 'Reintentar');
      expect(find.text('Persistido'), findsOneWidget);
      expect(foods.updateCalls, 1);
    },
  );

  for (final dismiss in ['Cancelar', 'Android', 'barrera']) {
    testWidgets('Eliminar: $dismiss no escribe; diálogo único', (tester) async {
      final foods = fixture();
      await openDetail(tester, foods);
      await tester.ensureVisible(find.text('Eliminar'));
      await tester.tap(find.text('Eliminar'));
      await tester.tap(find.text('Eliminar'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.text('¿Eliminar este alimento?'), findsOneWidget);
      expect(find.text('Esta acción no se puede deshacer'), findsOneWidget);
      if (dismiss == 'Cancelar') {
        await action(tester, 'Cancelar');
      } else if (dismiss == 'Android') {
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
      } else {
        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();
      }
      expect(find.text('¿Eliminar este alimento?'), findsNothing);
      expect(foods.deleteCalls, 0);
      expect(foods.rows, hasLength(1));
    });
  }

  testWidgets(
    'Delete confirmado pendiente: un envío, back bloqueado, otros registros intactos',
    (tester) async {
      final foods = fixture()
        ..deleting = Completer<void>()
        ..rows.add(foodRecord(id: 8, name: 'Conservar otro'));
      await openDetail(tester, foods);
      await action(tester, 'Eliminar');
      await tester.tap(find.text('Eliminar').last);
      await tester.pump();
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.text('Eliminando…'), findsOneWidget);
      expect(find.text('Detalle del alimento'), findsOneWidget);
      expect(find.textContaining('Alimento eliminado.'), findsNothing);
      expect(foods.deleteCalls, 1);
      expect(foods.rows, hasLength(2));
      foods.deleting!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Inventario'), findsOneWidget);
      expect(foods.deletedIds, [7]);
      expect(foods.rows.single.id, 8);
      expect(find.text('Conservar otro'), findsOneWidget);
      expect(find.text('Yogur'), findsNothing);
    },
  );

  testWidgets(
    'Fallo delete conserva registro, mensaje seguro y reintento explícito',
    (tester) async {
      final foods = fixture()
        ..deleteError = const DataError(DataErrorKind.storage, 'SQL privado');
      await openDetail(tester, foods);
      await action(tester, 'Eliminar');
      await action(tester, 'Eliminar');
      expect(
        find.textContaining('No se pudo eliminar el alimento'),
        findsOneWidget,
      );
      expect(find.textContaining('SQL privado'), findsNothing);
      expect(find.textContaining('Alimento eliminado.'), findsNothing);
      expect(find.text('Yogur'), findsOneWidget);
      expect(foods.rows, hasLength(1));
      foods.deleteError = null;
      await action(tester, 'Eliminar');
      await action(tester, 'Eliminar');
      expect(foods.deleteCalls, 2);
      expect(find.text('No tienes alimentos'), findsOneWidget);
    },
  );

  testWidgets('Delete sobre desaparecido no publica éxito falso', (
    tester,
  ) async {
    final foods = fixture();
    await openDetail(tester, foods);
    foods.rows.clear();
    await action(tester, 'Eliminar');
    await action(tester, 'Eliminar');
    expect(
      find.textContaining('No se ha confirmado su eliminación'),
      findsOneWidget,
    );
    expect(find.textContaining('Alimento eliminado.'), findsNothing);
    expect(find.text('El alimento ya no está disponible'), findsOneWidget);
    expect(foods.deleteCalls, 1);
    await action(tester, 'Volver al inventario');
    expect(find.text('No tienes alimentos'), findsOneWidget);
  });

  testWidgets('Delete confirmado + listado fallido: reintentar solo lee', (
    tester,
  ) async {
    final foods = fixture()..deleting = Completer<void>();
    await openDetail(tester, foods);
    await action(tester, 'Eliminar');
    await tester.tap(find.text('Eliminar').last);
    await tester.pump();
    foods.listError = const DataError(DataErrorKind.storage, 'privado');
    foods.deleting!.complete();
    await tester.pumpAndSettle();
    expect(find.text('Inventario'), findsOneWidget);
    expect(
      find.textContaining('No se pudo cargar el inventario'),
      findsOneWidget,
    );
    expect(find.text('No tienes alimentos'), findsNothing);
    expect(foods.rows, isEmpty);
    expect(foods.deleteCalls, 1);
    foods.listError = null;
    await action(tester, 'Reintentar');
    expect(find.text('No tienes alimentos'), findsOneWidget);
    expect(foods.deleteCalls, 1);
  });

  testWidgets(
    'Detalle 200 %, nombres/notas extensos y editor horizontal con teclado',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 800);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final foods = FakeFoods()
        ..rows.add(foodRecord(id: 7, name: 'Á' * 100, notes: 'N' * 500));
      await openDetail(tester, foods);
      await action(tester, 'Editar');
      tester.view.physicalSize = const Size(800, 360);
      tester.view.viewInsets = const FakeViewPadding(bottom: 120);
      addTearDown(tester.view.resetViewInsets);
      await tester.pump();
      await enter(tester, 'Notas (opcional)', 'Edición accesible');
      await tapSave(tester);
      await tester.pumpAndSettle();
      expect(foods.updateCalls, 1);
      expect(tester.takeException(), isNull);
    },
  );
}
