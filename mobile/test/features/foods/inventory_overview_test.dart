import 'dart:async';

import 'package:alertafood/app/router.dart';
import 'package:alertafood/core/time/civil_date.dart';
import 'package:alertafood/features/categories/application/category_providers.dart';
import 'package:alertafood/features/categories/data/category_record.dart';
import 'package:alertafood/features/foods/application/food_providers.dart';
import 'package:alertafood/features/foods/application/inventory_overview_providers.dart';
import 'package:alertafood/features/foods/application/inventory_query.dart';
import 'package:alertafood/features/foods/data/food_record.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../food_test_support.dart';

ProviderContainer scope(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));

Future<void> choose(WidgetTester tester, String label) async {
  final selector = find.byKey(const ValueKey('inventory-category-filter'));
  await tester.ensureVisible(selector);
  await tester.tap(selector);
  await tester.pumpAndSettle();
  await tester.tap(find.text(label).last);
  await tester.pumpAndSettle();
}

Future<void> press(WidgetTester tester, Finder target) async {
  if (target.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      target,
      160,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'Buscar/AND/limpiar sin lecturas por carácter; filtros vuelven vía go',
    (tester) async {
      final foods = FakeFoods()
        ..rows.addAll([
          foodRecord(id: 1, name: 'Leche %_', categoryId: 1),
          foodRecord(id: 2, name: 'Leche sin clasificar'),
        ]);
      await tester.pumpWidget(testApp(foods));
      await tester.pumpAndSettle();
      final calls = foods.listCalls;
      await enter(tester, 'Buscar por nombre', '  LECHE %_  ');
      await tester.pumpAndSettle();
      expect(find.text('Leche %_'), findsOneWidget);
      expect(find.text('Leche sin clasificar'), findsNothing);
      await choose(tester, 'Sin categoría');
      expect(find.text('No hay coincidencias'), findsOneWidget);
      await choose(tester, 'Lácteos');
      await press(tester, find.text('Leche %_'));
      expect(find.text('Detalle del alimento'), findsOneWidget);
      await tester.tap(find.byTooltip('Volver al inventario'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(input('Buscar por nombre')).controller!.text,
        '  LECHE %_  ',
      );
      expect(
        scope(tester).read(inventoryFiltersProvider).category,
        const CategoryFilter.category(1),
      );
      expect(foods.listCalls, calls);
      await press(tester, find.byTooltip('Limpiar búsqueda'));
      expect(scope(tester).read(inventoryFiltersProvider).query, '');
      expect(
        scope(tester).read(inventoryFiltersProvider).category,
        const CategoryFilter.category(1),
      );
      await enter(tester, 'Buscar por nombre', 'inexistente');
      await press(tester, find.text('Limpiar filtros'));
      expect(
        tester.widget<TextField>(input('Buscar por nombre')).controller!.text,
        '',
      );
      expect(
        scope(tester).read(inventoryFiltersProvider).category,
        const CategoryFilter.all(),
      );
      expect(find.text('Leche sin clasificar'), findsOneWidget);
      expect(foods.createCalls + foods.updateCalls + foods.deleteCalls, 0);
    },
  );

  testWidgets(
    'Catálogo fallido no borra selección; renombrar conserva ID; borrar limpia solo categoría',
    (tester) async {
      final foods = FakeFoods()..rows.add(foodRecord(categoryId: 1));
      final cats = FakeCategories()..foods = foods;
      await tester.pumpWidget(testApp(foods, categories: cats));
      await tester.pumpAndSettle();
      await enter(tester, 'Buscar por nombre', '  LECHE  ');
      await choose(tester, 'Lácteos');
      final container = scope(tester);
      cats.error = Exception('SQL privado');
      container.invalidate(categoryCatalogProvider);
      await tester.pumpAndSettle();
      expect(
        container.read(inventoryFiltersProvider).category,
        const CategoryFilter.category(1),
      );
      expect(find.textContaining('SQL privado'), findsNothing);
      expect(
        find.textContaining('No se pudo cargar el catálogo'),
        findsOneWidget,
      );
      cats.error = null;
      await press(tester, find.text('Reintentar categorías'));
      await container.read(renameCategoryProvider)(1, 'Frescos');
      await tester.pumpAndSettle();
      expect(
        container.read(inventoryFiltersProvider).category,
        const CategoryFilter.category(1),
      );
      expect(find.text('Frescos'), findsWidgets);
      container.read(routerProvider).go('/categorias');
      await tester.pumpAndSettle();
      await container.read(deleteCategoryProvider)(1);
      await tester.pumpAndSettle();
      container.read(routerProvider).go('/inventario');
      await tester.pumpAndSettle();
      expect(
        container.read(inventoryFiltersProvider).category,
        const CategoryFilter.all(),
      );
      expect(container.read(inventoryFiltersProvider).query, '  LECHE  ');
      expect(find.text('Leche'), findsOneWidget);
      expect(foods.rows.single.categoryId, isNull);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'CRUD confirmado reaplica filtros y resumen global independiente',
    (tester) async {
      final foods = FakeFoods()
        ..rows.addAll([
          for (final (index, day) in [8, 9, 10, 13, 14].indexed)
            foodRecord(
              id: index + 1,
              name: 'Registro $index',
              expiration: CivilDate(2027, 5, day),
            ),
        ]);
      await tester.pumpWidget(testApp(foods));
      await tester.pumpAndSettle();
      await enter(tester, 'Buscar por nombre', 'Registro 0');
      final container = scope(tester);
      await tester.tap(find.byTooltip('Inicio'));
      await tester.pumpAndSettle();
      for (final label in [
        'Total: 5',
        'Caducados: 2',
        'Próximos: 2',
        'Vigentes: 1',
      ]) {
        expect(find.text(label), findsOneWidget);
      }
      await press(tester, find.text('Ver inventario'));
      expect(
        tester.widget<TextField>(input('Buscar por nombre')).controller!.text,
        'Registro 0',
      );
      expect(find.text('Registro 1'), findsNothing);
      final original = foods.rows.first;
      await container.read(updateFoodProvider)(
        original.id,
        FoodDraft(
          name: 'Fuera del filtro',
          quantity: original.quantity,
          expirationDate: original.expirationDate,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('No hay coincidencias'), findsOneWidget);
      final created = await container.read(createFoodProvider)(
        FoodDraft(
          name: 'Registro 0 nuevo',
          quantity: original.quantity,
          expirationDate: CivilDate(2027, 5, 10),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Registro 0 nuevo'), findsOneWidget);
      await container.read(deleteFoodProvider)(created.id);
      await tester.pumpAndSettle();
      expect(find.text('No hay coincidencias'), findsOneWidget);
      container.read(routerProvider).go('/');
      await tester.pumpAndSettle();
      expect(find.text('Total: 5'), findsOneWidget);
      expect(foods.updateCalls, 1);
      expect(foods.createCalls, 1);
      expect(foods.deleteCalls, 1);
    },
  );

  testWidgets(
    'Resumen error/reintento no inventa ceros; vacío real ignora filtros',
    (tester) async {
      final foods = FakeFoods()..listError = Exception('privado');
      await tester.pumpWidget(testApp(foods));
      await tester.pumpAndSettle();
      final container = scope(tester);
      container.read(inventoryFiltersProvider.notifier).search('ausente');
      container.read(routerProvider).go('/');
      await tester.pumpAndSettle();
      expect(
        find.textContaining('No se pudo cargar el resumen'),
        findsOneWidget,
      );
      expect(find.text('Total: 0'), findsNothing);
      foods.listError = null;
      await press(tester, find.text('Reintentar'));
      expect(find.text('Total: 0'), findsOneWidget);
      await press(tester, find.text('Ver inventario'));
      expect(find.text('No tienes alimentos'), findsOneWidget);
      expect(find.text('No hay coincidencias'), findsNothing);
    },
  );

  testWidgets('Catálogo cargando no reconcilia prematuramente la selección', (
    tester,
  ) async {
    final foods = FakeFoods()..rows.add(foodRecord(categoryId: 1));
    final cats = FakeCategories();
    await tester.pumpWidget(testApp(foods, categories: cats));
    await tester.pumpAndSettle();
    await choose(tester, 'Lácteos');
    final container = scope(tester);
    cats.loading = Completer<List<CategoryRecord>>();
    container.invalidate(categoryCatalogProvider);
    await tester.pump();
    expect(
      container.read(inventoryFiltersProvider).category,
      const CategoryFilter.category(1),
    );
    cats.loading!.complete([]);
    cats.loading = null;
    await tester.pumpAndSettle();
    expect(
      container.read(inventoryFiltersProvider).category,
      const CategoryFilter.all(),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Resumen distingue carga de vacío confirmado', (tester) async {
    final foods = FakeFoods()..loading = Completer<List<FoodRecord>>();
    await tester.pumpWidget(testApp(foods));
    await tester.pump();
    scope(tester).read(routerProvider).go('/');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is CircularProgressIndicator &&
            widget.semanticsLabel == 'Cargando resumen',
      ),
      findsOneWidget,
    );
    expect(find.text('Total: 0'), findsNothing);
    foods.loading!.complete([]);
    foods.loading = null;
    await tester.pumpAndSettle();
    expect(find.text('Total: 0'), findsOneWidget);
    expect(find.text('Registrar alimento'), findsOneWidget);
  });

  testWidgets('Posición y consulta sobreviven a detalle go y a Inicio', (
    tester,
  ) async {
    final foods = FakeFoods()
      ..rows.addAll([
        for (var i = 1; i <= 30; i++) foodRecord(id: i, name: 'Registro $i'),
      ]);
    await tester.pumpWidget(testApp(foods));
    await tester.pumpAndSettle();
    await enter(tester, 'Buscar por nombre', 'Registro');
    await tester.pumpAndSettle();
    final target = find.text('Registro 15');
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    final scrollable = find.byType(Scrollable).first;
    final offset = tester.state<ScrollableState>(scrollable).position.pixels;
    expect(offset, greaterThan(0));
    await press(tester, target);
    await tester.tap(find.byTooltip('Volver al inventario'));
    await tester.pumpAndSettle();
    expect(
      tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .pixels,
      closeTo(offset, 2),
    );
    await tester.tap(find.byTooltip('Inicio'));
    await tester.pumpAndSettle();
    await press(tester, find.text('Ver inventario'));
    expect(
      tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .pixels,
      closeTo(offset, 2),
    );
    expect(scope(tester).read(inventoryFiltersProvider).query, 'Registro');
  });

  testWidgets('Volver durante recarga asíncrona conserva posición y consulta', (
    tester,
  ) async {
    final foods = FakeFoods()
      ..rows.addAll([
        for (var i = 1; i <= 30; i++) foodRecord(id: i, name: 'Registro $i'),
      ]);
    await tester.pumpWidget(testApp(foods));
    await tester.pumpAndSettle();
    await enter(tester, 'Buscar por nombre', 'Registro');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Registro 15'));
    await tester.pumpAndSettle();
    final offset = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position
        .pixels;
    await press(tester, find.text('Registro 15'));
    final container = scope(tester);
    foods.loading = Completer<List<FoodRecord>>();
    container.invalidate(inventoryProvider);
    await tester.tap(find.byTooltip('Volver al inventario'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    foods.loading!.complete(List.of(foods.rows));
    foods.loading = null;
    await tester.pumpAndSettle();
    expect(container.read(inventoryFiltersProvider).query, 'Registro');
    expect(
      tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .pixels,
      closeTo(offset, 2),
    );
  });

  for (final size in [const Size(360, 800), const Size(800, 360)]) {
    testWidgets('Inicio 200% adaptable $size', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(testApp(FakeFoods()));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Inicio'));
      await tester.pumpAndSettle();
      await press(tester, find.text('Ver inventario'));
      expect(find.text('Inventario'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
