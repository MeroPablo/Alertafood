// Preparada para Android; requiere autorización específica antes de ejecutarla.
// Solo usa una BD fixture nueva conservada al finalizar; nunca alertafood.db.
import 'package:alertafood/app/app.dart';
import 'package:alertafood/core/database/alertafood_database.dart';
import 'package:alertafood/core/time/civil_date.dart';
import 'package:alertafood/core/time/time_providers.dart';
import 'package:alertafood/features/categories/data/category_repository.dart';
import 'package:alertafood/features/foods/application/food_providers.dart';
import 'package:alertafood/features/foods/application/inventory_overview_providers.dart';
import 'package:alertafood/features/foods/application/inventory_query.dart';
import 'package:alertafood/features/foods/data/food_record.dart';
import 'package:alertafood/features/foods/data/food_repository.dart';
import 'package:alertafood/features/foods/domain/quantity.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

// Helpers acotados del protocolo de interacción comprobado en F2-07. No
// suprimen warnings, no eliminan SnackBars y reconectan realmente el IME.
Future<void> waitFor(WidgetTester tester, Finder target) async {
  for (var i = 0; i < 200; i++) {
    await tester.pump(const Duration(milliseconds: 100));
    if (target.evaluate().isEmpty) continue;
    await tester.pumpAndSettle();
    if (target.evaluate().isNotEmpty) return;
  }
  fail('No apareció el control esperado del fixture F2-08: $target');
}

Future<void> tapReady(WidgetTester tester, Finder target) async {
  await waitFor(tester, target);
  for (var i = 0; i < 150 && find.byType(SnackBar).evaluate().isNotEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(find.byType(SnackBar), findsNothing);
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  for (var i = 0; i < 40; i++) {
    await waitFor(tester, target);
    await Scrollable.ensureVisible(tester.element(target), alignment: 0.5);
    await tester.pumpAndSettle();
    if (target.hitTestable().evaluate().isNotEmpty) {
      await tester.tap(target.hitTestable());
      await tester.pumpAndSettle();
      return;
    }
    await tester.pump(const Duration(milliseconds: 100));
  }
  fail('El control del fixture F2-08 no es alcanzable.');
}

Finder field(String label) => find.byWidgetPredicate(
  (widget) => widget is TextField && widget.decoration?.labelText == label,
);

Future<void> enter(WidgetTester tester, String value) async {
  final target = field('Buscar por nombre');
  await reveal(tester, target, delta: -160);
  await tapReady(tester, target);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.enterText(target, value);
  await tester.pumpAndSettle();
  expect(tester.widget<TextField>(target).controller!.text, value);
}

// ListView construye sus hijos bajo demanda; ocultar el teclado y desplazar
// hasta el resultado antes de afirmar presencia/ausencia de filas.
Future<void> reveal(
  WidgetTester tester,
  Finder target, {
  double delta = 160,
}) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(
    target,
    delta,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
  expect(target, findsOneWidget);
}

Future<void> choose(WidgetTester tester, String label) async {
  await reveal(
    tester,
    find.byKey(const ValueKey('inventory-category-filter')),
    delta: -160,
  );
  await tapReady(
    tester,
    find.byKey(const ValueKey('inventory-category-filter')),
  );
  await tapReady(tester, find.text(label).last);
}

ProviderContainer scope(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));

List<Object?> values(FoodRecord row, {bool omitCategory = false}) => [
  row.id,
  row.name,
  if (!omitCategory) row.categoryId,
  row.quantity.thousandths,
  row.quantity.unit,
  row.expirationDate,
  row.entryDate,
  row.notes,
  row.createdAt,
  row.updatedAt,
  row.reminderFromDate,
];

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Inventario real: búsqueda literal/AND, resumen global, memoria y reapertura intacta',
    (tester) async {
      var now = DateTime(2027, 5, 10, 12);
      Widget app(AlertaFoodDatabase database) => ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(database),
          localNowProvider.overrideWithValue(() => now),
          foregroundClockEnabledProvider.overrideWithValue(false),
        ],
        child: const AlertaFoodApp(),
      );
      final database = AlertaFoodDatabase(
        path: p.join(
          await getDatabasesPath(),
          'f2_08_test_${DateTime.now().microsecondsSinceEpoch}.db',
        ),
        localNow: () => now,
      );
      AlertaFoodDatabase? reopened;
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox());
        await database.close();
        await reopened?.close();
      });
      final categories = CategoryRepository(database);
      final own = await categories.create('Despensa F2-08');
      final other = (await categories.list()).singleWhere(
        (c) => c.name == 'Otros',
      );
      final foods = FoodRepository(database);
      final fixtures = <FoodRecord>[];
      final names = [
        'Arroz %_ á',
        'Arroz  integral',
        'ARROZ %_ Á',
        'Leche',
        'Arroz %_ reserva',
      ];
      final categoryIds = [own.id, other.id, null, own.id, other.id];
      final dates = [8, 9, 10, 13, 14];
      final quantities = ['0,001', '0,125', '2', '100', '0,5'];
      for (var i = 0; i < names.length; i++) {
        fixtures.add(
          await foods.create(
            FoodDraft(
              name: names[i],
              categoryId: categoryIds[i],
              quantity: Quantity.parse(
                quantities[i],
                unit: QuantityUnit.values[i],
              ),
              expirationDate: CivilDate(2027, 5, dates[i]),
              notes: 'Fixture F2-08 $i',
            ),
          ),
        );
      }
      await tester.pumpWidget(app(database));
      await waitFor(tester, find.text(names.first));
      await enter(tester, '  aRrOz %_  ');
      expect(
        scope(tester)
            .read(filteredInventoryProvider)
            .requireValue
            .map((food) => food.name)
            .toList(),
        [names[0], names[2], names[4]],
      );
      await reveal(tester, find.text(names[0]));
      expect(find.text(names[0]), findsOneWidget);
      expect(find.text(names[2]), findsOneWidget);
      expect(find.text(names[4]), findsOneWidget);
      expect(find.text(names[1]), findsNothing);
      await choose(tester, 'Despensa F2-08');
      await reveal(tester, find.text(names[0]));
      expect(find.text(names[0]), findsOneWidget);
      expect(find.text(names[2]), findsNothing);
      await tapReady(tester, find.text(names[0]));
      await waitFor(tester, find.text('Detalle del alimento'));
      await tapReady(tester, find.byTooltip('Volver al inventario'));
      await reveal(tester, field('Buscar por nombre'), delta: -160);
      expect(
        tester.widget<TextField>(field('Buscar por nombre')).controller!.text,
        '  aRrOz %_  ',
      );
      expect(
        scope(tester).read(inventoryFiltersProvider).category,
        CategoryFilter.category(own.id),
      );
      await tapReady(tester, find.byTooltip('Inicio'));
      for (final text in [
        'Total: 5',
        'Caducados: 2',
        'Próximos: 2',
        'Vigentes: 1',
      ]) {
        await waitFor(tester, find.text(text));
      }
      await tapReady(tester, find.text('Ver inventario'));
      expect(
        scope(tester).read(inventoryFiltersProvider).query,
        '  aRrOz %_  ',
      );
      await choose(tester, 'Sin categoría');
      await reveal(tester, find.text(names[2]));
      expect(find.text(names[2]), findsOneWidget);
      expect(find.text(names[4]), findsNothing);
      await choose(tester, 'Otros');
      await reveal(tester, find.text(names[4]));
      expect(find.text(names[4]), findsOneWidget);
      expect(find.text(names[2]), findsNothing);
      await enter(tester, 'sin coincidencia F2-08');
      await reveal(tester, find.text('No hay coincidencias'));
      await waitFor(tester, find.text('No hay coincidencias'));
      await tapReady(tester, find.text('Limpiar filtros'));
      await reveal(tester, field('Buscar por nombre'), delta: -160);
      expect(
        scope(tester).read(inventoryFiltersProvider).category,
        const CategoryFilter.all(),
      );
      expect(
        tester.widget<TextField>(field('Buscar por nombre')).controller!.text,
        '',
      );
      await reveal(tester, find.text(names[1]));
      await enter(tester, '  ARROZ %_  ');
      await choose(tester, 'Despensa F2-08');
      await tapReady(tester, find.byTooltip('Categorías'));
      final delete = find.descendant(
        of: find.byKey(ValueKey('category-${own.id}')),
        matching: find.text('Eliminar'),
      );
      await tapReady(tester, delete);
      await tapReady(tester, find.text('Eliminar').last);
      await waitFor(
        tester,
        find.text('Categoría eliminada. Los alimentos se conservan.'),
      );
      await tapReady(tester, find.byTooltip('Volver al inventario'));
      expect(
        scope(tester).read(inventoryFiltersProvider).category,
        const CategoryFilter.all(),
      );
      expect(
        scope(tester).read(inventoryFiltersProvider).query,
        '  ARROZ %_  ',
      );
      // Cambiar solo la fuente del reloj (no el dispositivo) jamás escribe datos.
      now = DateTime(2027, 5, 11, 12);
      scope(tester).read(todayProvider.notifier).refresh();
      await tester.pumpAndSettle();
      expect(find.text('Caducado · Venció hace 1 día'), findsOneWidget);
      await tapReady(tester, find.byTooltip('Inicio'));
      for (final label in [
        'Total: 5',
        'Caducados: 3',
        'Próximos: 2',
        'Vigentes: 0',
      ]) {
        await waitFor(tester, find.text(label));
      }
      final beforeReopen = await foods.list();
      expect(beforeReopen, hasLength(5));
      for (final fixture in fixtures) {
        final current = beforeReopen.singleWhere((row) => row.id == fixture.id);
        expect(
          values(current, omitCategory: true),
          values(fixture, omitCategory: true),
        );
        expect(
          current.categoryId,
          fixture.categoryId == own.id ? null : fixture.categoryId,
        );
      }
      await tester.pumpWidget(const SizedBox());
      await database.close();
      final restored = AlertaFoodDatabase(
        path: database.path,
        localNow: () => now,
      );
      reopened = restored;
      final persisted = await FoodRepository(restored).list();
      expect(persisted.map(values).toList(), beforeReopen.map(values).toList());
      await tester.pumpWidget(app(restored));
      await waitFor(tester, find.text(names[0]));
      expect(
        tester.widget<TextField>(field('Buscar por nombre')).controller!.text,
        '',
      );
      await tapReady(tester, find.byTooltip('Inicio'));
      for (final text in [
        'Total: 5',
        'Caducados: 3',
        'Próximos: 2',
        'Vigentes: 0',
      ]) {
        await waitFor(tester, find.text(text));
      }
      await tapReady(tester, find.text('Ver inventario'));
      expect(find.text(names[0]), findsOneWidget);
      expect(find.text(names[4]), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
