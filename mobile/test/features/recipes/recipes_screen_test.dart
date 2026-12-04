import 'dart:async';

import 'package:alertafood/app/router.dart';
import 'package:alertafood/core/time/time_providers.dart';
import 'package:alertafood/features/foods/application/food_providers.dart';
import 'package:alertafood/features/foods/data/food_record.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../food_test_support.dart';

ProviderContainer scope(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));

Future<void> reveal(WidgetTester tester, Finder finder) async {
  // ListView descarta elementos lejanos: volver arriba permite buscarlos también
  // después de haber leído resultados inferiores, sin aumentar el área de cache.
  final scrollable = find.byType(Scrollable).first;
  tester.state<ScrollableState>(scrollable).position.jumpTo(0);
  await tester.pump();
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      finder,
      180,
      scrollable: scrollable,
      maxScrolls: 80,
    );
  }
  await tester.ensureVisible(finder);
  await tester.pump();
}

Future<void> press(WidgetTester tester, Finder finder) async {
  await reveal(tester, finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> writeIngredients(WidgetTester tester, String text) async {
  await reveal(tester, input('Ingredientes que tienes'));
  await enter(tester, 'Ingredientes que tienes', text);
}

Future<void> open(WidgetTester tester, FakeFoods foods) async {
  await tester.pumpWidget(testApp(foods));
  await tester.pump();
  scope(tester).read(routerProvider).go('/recetas');
  // Terminar la transición de ruta incluso con el indicador de carga animado.
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  if (foods.loading == null) await tester.pumpAndSettle();
}

void expectReadOnly(FakeFoods foods) =>
    expect(foods.createCalls + foods.updateCalls + foods.deleteCalls, 0);

void main() {
  testWidgets('Entrada desde inventario e Inicio y retorno sin escrituras', (
    tester,
  ) async {
    final foods = FakeFoods();
    await tester.pumpWidget(testApp(foods));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Qué cocinar'));
    await tester.pumpAndSettle();
    expect(find.text('Qué cocinar'), findsOneWidget);
    await tester.tap(find.byTooltip('Volver al inventario'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Inicio'));
    await tester.pumpAndSettle();
    await press(tester, find.text('Qué cocinar'));
    expect(find.byKey(const ValueKey('recipe-ingredients')), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Inventario'), findsOneWidget);
    expectReadOnly(foods);
  });

  testWidgets(
    'Texto, faltantes, pasos, desconocidos y limpiar sin releer por tecla',
    (tester) async {
      final foods = FakeFoods();
      await open(tester, foods);
      final calls = foods.listCalls;
      await writeIngredients(tester, 'tomate, pepino, chocolate');
      await press(tester, find.byKey(const ValueKey('find-recipes')));
      expect(
        find.textContaining('No reconocidos en este recetario: chocolate'),
        findsOneWidget,
      );
      await reveal(tester, find.byKey(const ValueKey('recipe-ensalada')));
      expect(find.text('Ensalada de tomate y pepino'), findsOneWidget);
      expect(find.textContaining('1. Lava bien el tomate'), findsOneWidget);
      await reveal(tester, find.byKey(const ValueKey('recipe-huevo_tomate')));
      expect(find.text('Faltan: huevo, aceite.'), findsOneWidget);
      await press(tester, find.text('Limpiar ingredientes'));
      expect(find.text('Sugerencias'), findsNothing);
      await reveal(tester, input('Ingredientes que tienes'));
      expect(
        tester
            .widget<TextField>(input('Ingredientes que tienes'))
            .controller!
            .text,
        '',
      );
      expect(foods.listCalls, calls);
      expectReadOnly(foods);
    },
  );

  testWidgets('Selección explícita y caducados excluidos del inventario', (
    tester,
  ) async {
    final foods = FakeFoods()
      ..rows.addAll([
        foodRecord(id: 1, name: 'Tomate'),
        foodRecord(id: 2, name: 'Pepino'),
        foodRecord(
          id: 3,
          name: 'Huevo',
          expiration: foodRecord().expirationDate.addDays(-1),
        ),
        foodRecord(id: 4, name: 'Chocolate'),
      ]);
    await open(tester, foods);
    expect(find.byKey(const ValueKey('recipe-food-3')), findsNothing);
    expect(find.text('Caducados excluidos: 1.'), findsOneWidget);
    expect(
      find.text('Nombres sin correspondencia en este recetario: 1.'),
      findsOneWidget,
    );
    await press(tester, find.byKey(const ValueKey('find-recipes')));
    await reveal(
      tester,
      find.text('Escribe o selecciona al menos un ingrediente reconocido.'),
    );
    expect(
      find.text('Escribe o selecciona al menos un ingrediente reconocido.'),
      findsOneWidget,
    );
    await press(tester, find.byKey(const ValueKey('recipe-food-1')));
    await press(tester, find.byKey(const ValueKey('recipe-food-2')));
    await press(tester, find.byKey(const ValueKey('find-recipes')));
    await reveal(tester, find.byKey(const ValueKey('recipe-ensalada')));
    expect(find.text('Aprovecha pronto: tomate, pepino.'), findsOneWidget);
    expectReadOnly(foods);
    expect(foods.rows, hasLength(4));
  });

  testWidgets('Error seguro de inventario permite entrada manual y reintento', (
    tester,
  ) async {
    final foods = FakeFoods()..listError = StateError('PRIVATE_SENTINEL');
    await open(tester, foods);
    expect(
      find.textContaining('No se pudo cargar el inventario.'),
      findsOneWidget,
    );
    expect(find.textContaining('PRIVATE_SENTINEL'), findsNothing);
    await writeIngredients(tester, 'pan, queso, tomate');
    await press(tester, find.byKey(const ValueKey('find-recipes')));
    await reveal(tester, find.byKey(const ValueKey('recipe-tostada')));
    expect(find.text('Tostada de queso y tomate'), findsOneWidget);
    foods.listError = null;
    foods.rows.add(foodRecord(name: 'Arroz'));
    await press(tester, find.text('Reintentar inventario'));
    expect(find.byKey(const ValueKey('recipe-food-1')), findsOneWidget);
    await reveal(tester, input('Ingredientes que tienes'));
    expect(
      tester
          .widget<TextField>(input('Ingredientes que tienes'))
          .controller!
          .text,
      'pan, queso, tomate',
    );
    expectReadOnly(foods);
  });

  testWidgets('Carga de inventario no bloquea ingredientes escritos', (
    tester,
  ) async {
    final foods = FakeFoods()..loading = Completer<List<FoodRecord>>();
    await open(tester, foods);
    await writeIngredients(tester, 'tomate, pepino');
    final button = find.byKey(const ValueKey('find-recipes'));
    await reveal(tester, button);
    await tester.tap(button);
    await tester.pump();
    await reveal(
      tester,
      find.text(
        'Inventario no disponible: las sugerencias usan solo los ingredientes escritos.',
      ),
    );
    expect(
      find.text(
        'Inventario no disponible: las sugerencias usan solo los ingredientes escritos.',
      ),
      findsOneWidget,
    );
    foods.loading!.complete([]);
    await tester.pumpAndSettle();
    await reveal(tester, find.byKey(const ValueKey('recipe-ensalada')));
    expect(find.text('Ensalada de tomate y pepino'), findsOneWidget);
    expectReadOnly(foods);
  });

  testWidgets('No conserva resultados de una entrada editada; valida límites', (
    tester,
  ) async {
    await open(tester, FakeFoods());
    await writeIngredients(tester, 'tomate');
    await press(tester, find.byKey(const ValueKey('find-recipes')));
    expect(find.text('Sugerencias'), findsOneWidget);
    await writeIngredients(tester, 'a' * 601);
    expect(find.text('Sugerencias'), findsNothing);
    await press(tester, find.byKey(const ValueKey('find-recipes')));
    await reveal(tester, find.text('Escribe como máximo 600 caracteres.'));
    expect(find.text('Escribe como máximo 600 caracteres.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Una nueva fecha elimina selecciones caducadas de sugerencias', (
    tester,
  ) async {
    final foods = FakeFoods()..rows.add(foodRecord(name: 'Tomate'));
    await open(tester, foods);
    await press(tester, find.byKey(const ValueKey('recipe-food-1')));
    await press(tester, find.byKey(const ValueKey('find-recipes')));
    final container = scope(tester);
    container.read(todayProvider.notifier).state = foodRecord().expirationDate
        .addDays(1);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('recipe-food-1')), findsNothing);
    await reveal(
      tester,
      find.text('Escribe o selecciona al menos un ingrediente reconocido.'),
    );
    expect(
      find.text('Escribe o selecciona al menos un ingrediente reconocido.'),
      findsOneWidget,
    );
    expectReadOnly(foods);
  });

  testWidgets('Error de recarga no usa selección del snapshot anterior', (
    tester,
  ) async {
    final foods = FakeFoods()..rows.add(foodRecord(name: 'Tomate'));
    await open(tester, foods);
    await press(tester, find.byKey(const ValueKey('recipe-food-1')));
    await press(tester, find.byKey(const ValueKey('find-recipes')));
    foods.listError = StateError('PRIVATE_SENTINEL');
    scope(tester).invalidate(inventoryProvider);
    await tester.pumpAndSettle();
    await reveal(
      tester,
      find.text('Escribe o selecciona al menos un ingrediente reconocido.'),
    );
    expect(
      find.text('Escribe o selecciona al menos un ingrediente reconocido.'),
      findsOneWidget,
    );
    expect(find.textContaining('PRIVATE_SENTINEL'), findsNothing);
    expectReadOnly(foods);
  });

  testWidgets('Texto 200 por ciento, horizontal y teclado sin overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 360);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester, FakeFoods());
    await writeIngredients(tester, 'tomate, pepino');
    tester.view.viewInsets = const FakeViewPadding(bottom: 140);
    addTearDown(tester.view.resetViewInsets);
    await tester.pump();
    await press(tester, find.byKey(const ValueKey('find-recipes')));
    await reveal(tester, find.byKey(const ValueKey('recipe-ensalada')));
    expect(find.text('Ensalada de tomate y pepino'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
