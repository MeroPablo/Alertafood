import 'dart:async';

import 'package:alertafood/core/time/civil_date.dart';
import 'package:alertafood/features/foods/data/food_record.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../food_test_support.dart';

void main() {
  testWidgets('Carga, error seguro y reintento: nunca falso vacío', (
    tester,
  ) async {
    final foods = FakeFoods()..loading = Completer<List<FoodRecord>>();
    await tester.pumpWidget(testApp(foods));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('No tienes alimentos'), findsNothing);
    foods.loading!.completeError(Exception('SQL secreto'));
    foods.loading = null;
    await tester.pumpAndSettle();
    expect(
      find.textContaining('No se pudo cargar el inventario'),
      findsOneWidget,
    );
    expect(find.textContaining('SQL secreto'), findsNothing);
    expect(find.text('No tienes alimentos'), findsNothing);
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();
    expect(find.text('No tienes alimentos'), findsOneWidget);
  });

  testWidgets(
    'Listado: fechas, cantidades, categorías y tres estados textuales',
    (tester) async {
      final foods = FakeFoods()
        ..rows.addAll([
          foodRecord(
            id: 1,
            name: 'Ayer',
            categoryId: 1,
            expiration: CivilDate(2027, 5, 9),
          ),
          foodRecord(id: 2, name: 'Hoy'),
          foodRecord(
            id: 3,
            name: 'Después',
            expiration: CivilDate(2027, 5, 14),
          ),
        ]);
      await tester.pumpWidget(testApp(foods));
      await tester.pumpAndSettle();
      expect(find.text('0,5 L'), findsNWidgets(3));
      expect(find.text('Lácteos'), findsOneWidget);
      expect(find.text('Sin categoría'), findsNWidgets(2));
      expect(find.text('Caducidad: 09/05/2027'), findsOneWidget);
      expect(find.text('Caducado · Venció hace 1 día'), findsOneWidget);
      expect(find.text('Próximo a vencer · Vence hoy'), findsOneWidget);
      expect(find.text('Vigente · Vence en 4 días'), findsOneWidget);
      expect(find.text('Alertas'), findsNothing);
    },
  );

  testWidgets(
    'Error catálogo no oculta asociación como Sin categoría y permite reintentar',
    (tester) async {
      final foods = FakeFoods()..rows.add(foodRecord(categoryId: 1));
      final categories = FakeCategories()..error = Exception('privado');
      await tester.pumpWidget(testApp(foods, categories: categories));
      await tester.pumpAndSettle();
      expect(find.text('Categoría no disponible'), findsOneWidget);
      expect(find.text('Sin categoría'), findsNothing);
      categories.error = null;
      await tester.ensureVisible(find.text('Reintentar categorías'));
      await tester.tap(find.text('Reintentar categorías'));
      await tester.pumpAndSettle();
      expect(find.text('Lácteos'), findsOneWidget);
    },
  );

  testWidgets('Nombre máximo, 360 dp y texto 200 % no desbordan', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final name = 'Á' * 100;
    final foods = FakeFoods()..rows.add(foodRecord(name: name));
    await tester.pumpWidget(testApp(foods));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text(name),
      160,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
