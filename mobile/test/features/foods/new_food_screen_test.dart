import 'dart:async';

import 'package:alertafood/core/database/data_error.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../food_test_support.dart';

void main() {
  testWidgets('Obligatorios y primer error enfocado; no crea', (tester) async {
    final foods = FakeFoods();
    await openForm(tester, foods);
    await tapSave(tester);
    await tester.pumpAndSettle();
    expect(
      find.textContaining('El nombre debe tener entre 1 y 100'),
      findsOneWidget,
    );
    expect(find.text('Selecciona una unidad.'), findsOneWidget);
    expect(
      find.text('Introduce una fecha válida: DD/MM/AAAA.'),
      findsOneWidget,
    );
    expect(
      tester.widget<TextField>(input('Nombre')).focusNode!.hasFocus,
      isTrue,
    );
    expect(foods.createCalls, 0);
  });

  testWidgets(
    'Cantidad cero, exceso decimales, fecha imposible y unidad ausente',
    (tester) async {
      final foods = FakeFoods();
      await openForm(tester, foods);
      await enter(tester, 'Nombre', 'Leche');
      await enter(tester, 'Cantidad', '0');
      await enter(tester, 'Caducidad (DD/MM/AAAA)', '31/02/2027');
      await tapSave(tester);
      await tester.pumpAndSettle();
      expect(find.textContaining('entre 0,001 y 999999,999'), findsOneWidget);
      expect(find.text('Selecciona una unidad.'), findsOneWidget);
      expect(find.textContaining('fecha gregoriana válida'), findsOneWidget);
      await enter(tester, 'Cantidad', '1,2345');
      await tapSave(tester);
      await tester.pumpAndSettle();
      expect(
        find.text('Introduce una cantidad con hasta tres decimales.'),
        findsOneWidget,
      );
      expect(foods.createCalls, 0);
    },
  );

  for (final quantity in ['0,5', '0.5']) {
    testWidgets(
      'Guarda $quantity exacto una vez, recorta nombre y refresca inventario',
      (tester) async {
        final foods = FakeFoods();
        await openForm(tester, foods);
        await fillValid(tester, quantity: quantity);
        await tapSave(tester);
        await tester.pumpAndSettle();
        expect(foods.createCalls, 1);
        expect(foods.drafts.single.name, 'Leche');
        expect(foods.drafts.single.quantity.thousandths, 500);
        expect(foods.drafts.single.categoryId, isNull);
        expect(find.text('Detalle del alimento'), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.text('Inventario'), findsOneWidget);
        expect(find.text('Leche'), findsOneWidget);
        expect(
          find.textContaining(
            'Alimento guardado. Recordatorios aún no disponibles.',
          ),
          findsOneWidget,
        );
      },
    );
  }

  testWidgets(
    'Caducidad pasada avisa antes de guardar y se limpia al corregir',
    (tester) async {
      final foods = FakeFoods();
      await openForm(tester, foods);
      await fillValid(tester, date: '09/05/2027');
      expect(
        find.textContaining('Este alimento ya está caducado'),
        findsOneWidget,
      );
      expect(foods.createCalls, 0);
      await enter(tester, 'Caducidad (DD/MM/AAAA)', '10/05/2027');
      expect(
        find.textContaining('Este alimento ya está caducado'),
        findsNothing,
      );
      await enter(tester, 'Caducidad (DD/MM/AAAA)', '09/05/2027');
      await tapSave(tester);
      await tester.pumpAndSettle();
      expect(foods.createCalls, 1);
      expect(find.text('Caducado · Venció hace 1 día'), findsOneWidget);
    },
  );

  testWidgets(
    'Fallo conserva datos, error seguro, reintento sin duplicado confirmado',
    (tester) async {
      final foods = FakeFoods()..createError = Exception('SQL ruta privada');
      await openForm(tester, foods);
      await fillValid(tester);
      await enter(tester, 'Notas (opcional)', 'Conservar estas notas');
      await tapSave(tester);
      await tester.pumpAndSettle();
      expect(
        find.textContaining('No se pudo guardar el alimento'),
        findsOneWidget,
      );
      expect(find.textContaining('SQL ruta privada'), findsNothing);
      expect(
        tester.widget<TextField>(input('Nombre')).controller!.text,
        '  Leche  ',
      );
      expect(
        tester.widget<TextField>(input('Notas (opcional)')).controller!.text,
        'Conservar estas notas',
      );
      expect(
        tester.widget<TextField>(input('Cantidad')).controller!.text,
        '0,5',
      );
      expect(
        tester
            .widget<TextField>(input('Caducidad (DD/MM/AAAA)'))
            .controller!
            .text,
        '10/05/2027',
      );
      expect(find.textContaining('Alimento guardado.'), findsNothing);
      expect(foods.rows, isEmpty);
      foods.createError = null;
      await tapSave(tester);
      await tester.pumpAndSettle();
      expect(foods.createCalls, 2);
      expect(foods.rows, hasLength(1));
    },
  );

  testWidgets('Commit seguido de fallo de lectura no repite el alta', (
    tester,
  ) async {
    final foods = FakeFoods()..saving = Completer<void>();
    await openForm(tester, foods);
    await fillValid(tester);
    await tapSave(tester);
    foods.listError = Exception('Detalle privado de lectura');
    foods.saving!.complete();
    await tester.pumpAndSettle();
    expect(find.text('Detalle del alimento'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Inventario'), findsOneWidget);
    expect(find.textContaining('Alimento guardado.'), findsOneWidget);
    expect(
      find.textContaining('No se pudo cargar el inventario'),
      findsOneWidget,
    );
    expect(find.text('No tienes alimentos'), findsNothing);
    expect(find.textContaining('Detalle privado'), findsNothing);
    expect(foods.rows, hasLength(1));
    expect(foods.createCalls, 1);
    foods.listError = null;
    await tester.ensureVisible(find.text('Reintentar'));
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();
    expect(find.text('Leche'), findsOneWidget);
    expect(foods.rows, hasLength(1));
    expect(foods.createCalls, 1);
  });

  testWidgets('Cambiar unidad no convierte ni redondea la cantidad', (
    tester,
  ) async {
    final foods = FakeFoods();
    await openForm(tester, foods);
    await fillValid(tester, quantity: '0,125');
    await selectUnit(tester, unit: 'kg');
    expect(
      tester.widget<TextField>(input('Cantidad')).controller!.text,
      '0,125',
    );
    await tapSave(tester);
    await tester.pumpAndSettle();
    expect(foods.drafts.single.quantity.thousandths, 125);
    expect(foods.drafts.single.quantity.unit.symbol, 'kg');
    expect(foods.createCalls, 1);
  });

  testWidgets(
    'Escritura pendiente bloquea doble envío, campos y retorno Android',
    (tester) async {
      final foods = FakeFoods()..saving = Completer<void>();
      await openForm(tester, foods);
      await fillValid(tester);
      await tester.ensureVisible(find.text('Guardar'));
      await tester.tap(find.text('Guardar'));
      // Otro evento antes de reconstruir: el cerrojo ya está tomado.
      await tester.tap(find.text('Guardar'), warnIfMissed: false);
      await tester.pump();
      expect(foods.createCalls, 1);
      expect(find.text('Guardando…'), findsOneWidget);
      expect(tester.widget<TextField>(input('Nombre')).enabled, isFalse);
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.text('Nuevo alimento'), findsOneWidget);
      expect(find.text('¿Descartar los cambios?'), findsNothing);
      expect(find.textContaining('Alimento guardado.'), findsNothing);
      foods.saving!.complete();
      await tester.pumpAndSettle();
      expect(foods.rows, hasLength(1));
      expect(find.text('Detalle del alimento'), findsOneWidget);
    },
  );

  testWidgets(
    'Cancelar confirma descarte, seguir editando conserva, descartar no escribe',
    (tester) async {
      final foods = FakeFoods();
      await openForm(tester, foods);
      await enter(tester, 'Nombre', 'Pendiente');
      await tester.ensureVisible(find.text('Cancelar'));
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(find.text('¿Descartar los cambios?'), findsOneWidget);
      await tester.tap(find.text('Seguir editando'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(input('Nombre')).controller!.text,
        'Pendiente',
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Descartar'));
      await tester.pumpAndSettle();
      expect(find.text('Inventario'), findsOneWidget);
      expect(foods.createCalls, 0);
    },
  );

  testWidgets('Cancelar sin cambios no pide descarte ni escribe', (
    tester,
  ) async {
    final foods = FakeFoods();
    await openForm(tester, foods);
    await tester.ensureVisible(find.text('Cancelar'));
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(find.text('¿Descartar los cambios?'), findsNothing);
    expect(find.text('Inventario'), findsOneWidget);
    expect(foods.createCalls, 0);
  });

  testWidgets('Catálogo fallido permite Sin categoría, no oculta error', (
    tester,
  ) async {
    final foods = FakeFoods();
    final categories = FakeCategories()..error = Exception('privado');
    await openForm(tester, foods, categories: categories);
    expect(
      find.textContaining('No se pudieron cargar las categorías'),
      findsOneWidget,
    );
    await fillValid(tester);
    await tapSave(tester);
    await tester.pumpAndSettle();
    expect(foods.drafts.single.categoryId, isNull);
  });

  testWidgets(
    'Categoría desaparecida: error explícito sin éxito ni pérdida de campos',
    (tester) async {
      final foods = FakeFoods()
        ..createError = const DataError(DataErrorKind.notFound, 'ignorado');
      final categories = FakeCategories();
      await openForm(tester, foods, categories: categories);
      await fillValid(tester);
      final selector = find.byType(DropdownButtonFormField<int>);
      await tester.ensureVisible(selector);
      await tester.tap(selector);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lácteos').last);
      await tester.pumpAndSettle();
      categories.rows.clear();
      await tapSave(tester);
      await tester.pumpAndSettle();
      expect(
        find.textContaining('La categoría seleccionada ya no está disponible'),
        findsOneWidget,
      );
      expect(find.textContaining('Alimento guardado.'), findsNothing);
      expect(foods.rows, isEmpty);
      expect(
        tester.widget<TextField>(input('Nombre')).controller!.text,
        '  Leche  ',
      );
      await tester.ensureVisible(selector);
      await tester.tap(selector);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sin categoría').last);
      await tester.pumpAndSettle();
      foods.createError = null;
      await tapSave(tester);
      await tester.pumpAndSettle();
      expect(foods.rows, hasLength(1));
      expect(foods.rows.single.categoryId, isNull);
    },
  );

  testWidgets('Desmontar durante guardado no navega ni publica éxito tardío', (
    tester,
  ) async {
    final foods = FakeFoods()..saving = Completer<void>();
    await openForm(tester, foods);
    await fillValid(tester);
    await tapSave(tester);
    await tester.pumpWidget(const SizedBox());
    foods.saving!.complete();
    await tester.pumpAndSettle();
    expect(foods.rows, hasLength(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Texto 200 %, horizontal y teclado: Guardar alcanzable', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 360);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final foods = FakeFoods();
    await openForm(tester, foods);
    await fillValid(tester);
    await enter(tester, 'Notas (opcional)', 'Notas largas ' * 30);
    tester.view.viewInsets = const FakeViewPadding(bottom: 120);
    addTearDown(tester.view.resetViewInsets);
    await tester.pump();
    await tapSave(tester);
    await tester.pumpAndSettle();
    expect(foods.createCalls, 1);
    expect(tester.takeException(), isNull);
  });
}
