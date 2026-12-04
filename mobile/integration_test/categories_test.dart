// Resultados Android en docs/F2-07.md. Fixtures nuevos conservados; nunca
// utiliza alertafood.db ni elimina archivos/bases de datos.
import 'package:alertafood/app/app.dart';
import 'package:alertafood/core/database/alertafood_database.dart';
import 'package:alertafood/core/time/civil_date.dart';
import 'package:alertafood/features/categories/data/category_repository.dart';
import 'package:alertafood/features/foods/application/food_providers.dart';
import 'package:alertafood/features/foods/data/food_record.dart';
import 'package:alertafood/features/foods/data/food_repository.dart';
import 'package:alertafood/features/foods/domain/quantity.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

Future<void> waitFor(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 200; i++) {
    await tester.pump(const Duration(milliseconds: 100));
    if (finder.evaluate().isEmpty) continue;
    await tester.pumpAndSettle();
    if (finder.evaluate().isNotEmpty) return;
  }
  final labels = tester
      .widgetList<Text>(find.byType(Text))
      .map((text) => text.data ?? text.textSpan?.toPlainText())
      .whereType<String>()
      .toList();
  final inputs = tester
      .widgetList<TextField>(find.byType(TextField))
      .map(
        (input) => '${input.decoration?.labelText}: ${input.controller?.text}',
      )
      .toList();
  fail('No apareció $finder. Textos del fixture: $labels. Campos: $inputs');
}

Future<void> tapReady(WidgetTester tester, Finder finder) async {
  await waitFor(tester, finder);
  // No retirar SnackBars artificialmente: esperar que finalice su duración.
  for (var i = 0; i < 150 && find.byType(SnackBar).evaluate().isNotEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(find.byType(SnackBar), findsNothing);
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  for (var i = 0; i < 40; i++) {
    await waitFor(tester, finder);
    await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
    await tester.pumpAndSettle();
    if (finder.hitTestable().evaluate().isNotEmpty) {
      await tester.tap(finder.hitTestable());
      await tester.pumpAndSettle();
      return;
    }
    await tester.pump(const Duration(milliseconds: 100));
  }
  fail('El control esperado no es alcanzable para pulsarlo.');
}

Finder field(String label) => find.byWidgetPredicate(
  (widget) => widget is TextField && widget.decoration?.labelText == label,
);

Future<void> enter(WidgetTester tester, String label, String value) async {
  final target = field(label);
  // Reconectar explícitamente el cliente de texto después de un error que
  // deshabilitó/re-habilitó el campo y solicitó foco desde el diálogo.
  await tapReady(tester, target);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.enterText(target, value);
  await tester.pumpAndSettle();
  expect(tester.widget<TextField>(target).controller!.text, value);
}

Finder rowAction(int id, String action) => find.descendant(
  of: find.byKey(ValueKey('category-$id')),
  matching: find.text(action),
);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final now = DateTime(2027, 5, 10, 12);

  Widget app(AlertaFoodDatabase database) => ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(database),
      localNowProvider.overrideWithValue(() => now),
    ],
    child: const AlertaFoodApp(),
  );

  testWidgets(
    'Categorías reales: CRUD conserva alimentos, IDs y persistencia sin resucitar semillas',
    (tester) async {
      final database = AlertaFoodDatabase(
        path: p.join(
          await getDatabasesPath(),
          'f2_07_test_${DateTime.now().microsecondsSinceEpoch}.db',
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
      final seeds = await categories.list();
      expect(seeds.map((c) => c.name).toSet(), {
        'Frutas',
        'Verduras',
        'Lácteos',
        'Carnes',
        'Cereales',
        'Bebidas',
        'Otros',
      });
      expect(seeds, hasLength(7));
      final initial = seeds.singleWhere((c) => c.name == 'Frutas');
      final otherCategory = seeds.singleWhere((c) => c.name == 'Otros');

      await tester.pumpWidget(app(database));
      await waitFor(tester, find.text('No tienes alimentos'));
      await tapReady(tester, find.byTooltip('Categorías'));
      await tapReady(tester, find.text('Crear categoría'));
      await enter(tester, 'Nombre de categoría', '  FRUTAS  ');
      await tapReady(tester, find.text('Guardar'));
      await waitFor(
        tester,
        find.text('Ya existe una categoría con ese nombre.'),
      );
      expect(await categories.list(), hasLength(7));
      await enter(tester, 'Nombre de categoría', '  Despensa  propia  ');
      await tapReady(tester, find.text('Guardar'));
      await waitFor(tester, find.text('Despensa  propia'));
      final own = (await categories.list()).singleWhere(
        (c) => c.name == 'Despensa  propia',
      );
      final port = ProviderScope.containerOf(
        tester.element(find.byType(Scaffold).first),
      ).read(categoryCatalogPortProvider);
      expect((await port.getById(own.id)).name, 'Despensa  propia');

      // Alimentos fixture mediante contrato aprobado; no escritura SQL de prueba.
      final foods = FoodRepository(database);
      final associated = await foods.create(
        FoodDraft(
          name: 'Asociado F2-07',
          categoryId: own.id,
          quantity: Quantity.parse('0,125', unit: QuantityUnit.kg),
          expirationDate: CivilDate(2027, 5, 13),
          notes: ' Conservar notas y metadatos ',
        ),
      );
      final other = await foods.create(
        FoodDraft(
          name: 'Separado F2-07',
          categoryId: otherCategory.id,
          quantity: Quantity.parse('2', unit: QuantityUnit.unidad),
          expirationDate: CivilDate(2027, 5, 20),
          notes: 'Intacto',
        ),
      );
      final db = await database.connection;
      final secondAssociated = await foods.create(
        FoodDraft(
          name: 'Segundo asociado F2-07',
          categoryId: own.id,
          quantity: Quantity.parse('1,001', unit: QuantityUnit.liter),
          expirationDate: CivilDate(2027, 5, 11),
          notes: 'Conservar también este asociado',
        ),
      );
      final secondBefore = (await db.query(
        'foods',
        where: 'id = ?',
        whereArgs: [secondAssociated.id],
      )).single;
      final before = (await db.query(
        'foods',
        where: 'id = ?',
        whereArgs: [associated.id],
      )).single;
      final otherBefore = (await db.query(
        'foods',
        where: 'id = ?',
        whereArgs: [other.id],
      )).single;

      // Cancelación tanto de iniciales como propias conserva asociaciones.
      for (final id in [initial.id, own.id]) {
        await tapReady(tester, rowAction(id, 'Eliminar'));
        await waitFor(tester, find.text('¿Eliminar esta categoría?'));
        expect(
          find.textContaining('Los alimentos se conservarán'),
          findsOneWidget,
        );
        await tapReady(tester, find.text('Cancelar'));
        expect((await categories.getById(id)).id, id);
        expect((await foods.getById(associated.id)).categoryId, own.id);
        expect(
          (await db.query(
            'foods',
            where: 'id = ?',
            whereArgs: [associated.id],
          )).single,
          before,
        );
        expect(
          (await db.query(
            'foods',
            where: 'id = ?',
            whereArgs: [other.id],
          )).single,
          otherBefore,
        );
      }

      await tapReady(tester, rowAction(own.id, 'Renombrar'));
      expect(
        tester.widget<TextField>(field('Nombre de categoría')).controller!.text,
        'Despensa  propia',
      );
      await enter(tester, 'Nombre de categoría', '  DESPENSA  renombrada  ');
      await tapReady(tester, find.text('Guardar'));
      await waitFor(tester, find.text('DESPENSA  renombrada'));
      final renamed = await categories.getById(own.id);
      expect(renamed.id, own.id);
      expect(renamed.createdAt, own.createdAt);
      expect((await foods.getById(associated.id)).categoryId, own.id);

      // Forzar una lectura UI nueva del inventario creado por fixtures.
      final container = ProviderScope.containerOf(
        tester.element(find.byType(Scaffold).first),
      );
      container.invalidate(inventoryProvider);
      await tapReady(tester, find.byTooltip('Volver al inventario'));
      await waitFor(tester, find.text('Asociado F2-07'));
      expect(find.text('DESPENSA  renombrada'), findsNWidgets(2));
      await tapReady(tester, find.text('Asociado F2-07'));
      await waitFor(tester, find.text('Detalle del alimento'));
      expect(find.text('DESPENSA  renombrada'), findsOneWidget);
      await tapReady(tester, find.byTooltip('Volver al inventario'));
      await tapReady(tester, find.byTooltip('Categorías'));
      await tapReady(tester, rowAction(own.id, 'Eliminar'));
      await tapReady(tester, find.text('Eliminar').last);
      await waitFor(
        tester,
        find.text('Categoría eliminada. Los alimentos se conservan.'),
      );
      expect((await foods.list()), hasLength(3));
      expect(
        (await db.query(
          'foods',
          where: 'id = ?',
          whereArgs: [secondAssociated.id],
        )).single,
        {...secondBefore, 'category_id': null},
      );
      final after = (await db.query(
        'foods',
        where: 'id = ?',
        whereArgs: [associated.id],
      )).single;
      expect(after, {...before, 'category_id': null});
      expect(
        (await db.query(
          'foods',
          where: 'id = ?',
          whereArgs: [other.id],
        )).single,
        otherBefore,
      );

      // Eliminar también una semilla comprueba que no se repone al reabrir.
      // Otra categoría propia sobrevive: comprobar alta/rename tras reapertura.
      await tapReady(tester, find.text('Crear categoría'));
      await enter(tester, 'Nombre de categoría', 'Conservar propia F2-07');
      await tapReady(tester, find.text('Guardar'));
      await waitFor(tester, find.text('Conservar propia F2-07'));
      final survivor = (await categories.list()).singleWhere(
        (c) => c.name == 'Conservar propia F2-07',
      );
      await tapReady(tester, rowAction(survivor.id, 'Renombrar'));
      await enter(tester, 'Nombre de categoría', 'Propia persistente F2-07');
      await tapReady(tester, find.text('Guardar'));
      await waitFor(tester, find.text('Propia persistente F2-07'));
      await tapReady(tester, rowAction(initial.id, 'Eliminar'));
      await tapReady(tester, find.text('Eliminar').last);
      await waitFor(
        tester,
        find.text('Categoría eliminada. Los alimentos se conservan.'),
      );
      final survivingIds = (await categories.list()).map((c) => c.id).toList();
      expect(survivingIds, isNot(contains(initial.id)));
      expect(survivingIds, isNot(contains(own.id)));

      await tester.pumpWidget(const SizedBox());
      await database.close();
      reopened = AlertaFoodDatabase(path: database.path, localNow: () => now);
      expect(
        (await CategoryRepository(reopened).list()).map((c) => c.id).toList(),
        survivingIds,
      );
      final reopenedDb = await reopened.connection;
      final survived = await CategoryRepository(reopened).getById(survivor.id);
      expect(survived.name, 'Propia persistente F2-07');
      expect(survived.createdAt, survivor.createdAt);
      expect(
        (await reopenedDb.query(
          'foods',
          where: 'id = ?',
          whereArgs: [secondAssociated.id],
        )).single,
        {...secondBefore, 'category_id': null},
      );
      expect(
        (await reopenedDb.query(
          'foods',
          where: 'id = ?',
          whereArgs: [associated.id],
        )).single,
        after,
      );
      expect(
        (await reopenedDb.query(
          'foods',
          where: 'id = ?',
          whereArgs: [other.id],
        )).single,
        otherBefore,
      );
      await tester.pumpWidget(app(reopened));
      await waitFor(tester, find.text('Asociado F2-07'));
      expect(find.text('Sin categoría'), findsNWidgets(2));
      await tapReady(tester, find.text('Asociado F2-07'));
      await tapReady(tester, find.text('Editar'));
      final selector = find.byType(DropdownButtonFormField<int>);
      await tapReady(tester, selector);
      expect(find.text(survived.name), findsOneWidget);
      await tapReady(tester, find.text('Sin categoría').last);
      expect(field('Nombre'), findsOneWidget);
      expect(
        tester.widget<TextField>(field('Nombre')).controller!.text,
        'Asociado F2-07',
      );
      await tapReady(tester, find.text('Cancelar'));
      await waitFor(tester, find.text('Detalle del alimento'));
      expect(find.text('Sin categoría'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
