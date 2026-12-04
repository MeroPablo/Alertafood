// Suite Android preparada, NO ejecutada automáticamente ni sobre alertafood.db.
// Conserva fixtures f2_05_test_*; no desinstala ni borra bases/datos.
import 'package:alertafood/app/app.dart';
import 'package:alertafood/core/database/alertafood_database.dart';
import 'package:alertafood/features/foods/application/food_providers.dart';
import 'package:alertafood/features/foods/data/food_repository.dart';
import 'package:alertafood/features/foods/domain/quantity.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  var counter = 0;
  final now = DateTime(2027, 5, 10, 12);

  Future<AlertaFoodDatabase> fixture() async => AlertaFoodDatabase(
    path: p.join(
      await getDatabasesPath(),
      'f2_05_test_${DateTime.now().microsecondsSinceEpoch}_${counter++}.db',
    ),
    localNow: () => now,
  );

  Widget app(AlertaFoodDatabase database) => ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(database),
      localNowProvider.overrideWithValue(() => now),
    ],
    child: const AlertaFoodApp(),
  );

  Future<void> waitFor(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 200; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (finder.evaluate().isNotEmpty) return;
    }
    fail('No apareció el estado esperado de la interfaz.');
  }

  Finder field(String label) => find.byWidgetPredicate(
    (widget) => widget is TextField && widget.decoration?.labelText == label,
  );
  Future<void> enter(WidgetTester tester, String label, String value) async {
    await tester.ensureVisible(field(label));
    await tester.enterText(field(label), value);
    await tester.pump();
  }

  testWidgets(
    'Alta UI real conserva cantidad/categoría y persiste tras reapertura',
    (tester) async {
      final database = await fixture();
      AlertaFoodDatabase? reopened;
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox());
        await database.close();
        await reopened?.close();
      });
      await tester.pumpWidget(app(database));
      await waitFor(tester, find.text('No tienes alimentos'));
      await tester.ensureVisible(find.text('Registrar alimento'));
      await tester.tap(find.text('Registrar alimento'));
      await tester.pumpAndSettle();
      await enter(tester, 'Nombre', 'Leche ficticia F2-05');
      await enter(tester, 'Cantidad', '0,125');
      final units = find.byType(DropdownButtonFormField<QuantityUnit>);
      await tester.ensureVisible(units);
      await tester.tap(units);
      await tester.pumpAndSettle();
      await tester.tap(find.text('L').last);
      await tester.pumpAndSettle();
      final categories = find.byType(DropdownButtonFormField<int>);
      await tester.ensureVisible(categories);
      await tester.tap(categories);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Lácteos').last);
      await tester.tap(find.text('Lácteos').last);
      await tester.pumpAndSettle();
      await enter(tester, 'Caducidad (DD/MM/AAAA)', '09/05/2027');
      expect(
        find.textContaining('Este alimento ya está caducado'),
        findsOneWidget,
      );
      await tester.ensureVisible(find.text('Guardar'));
      await tester.tap(find.text('Guardar'));
      await waitFor(tester, find.text('Detalle del alimento'));
      await tester.tap(find.byTooltip('Volver al inventario'));
      await waitFor(tester, find.text('Inventario'));
      await waitFor(tester, find.text('Leche ficticia F2-05'));
      final saved = (await FoodRepository(database).list()).single;
      expect(saved.quantity.thousandths, 125);
      expect(saved.categoryId, isNotNull);
      await tester.pumpWidget(const SizedBox());
      await database.close();
      reopened = AlertaFoodDatabase(path: database.path, localNow: () => now);
      await tester.pumpWidget(app(reopened));
      await waitFor(tester, find.text('Leche ficticia F2-05'));
      expect(find.text('0,125 L'), findsOneWidget);
      expect(find.text('Lácteos'), findsOneWidget);
      expect(find.text('Caducado · Venció hace 1 día'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Cancelar alta con descarte no escribe en SQLite real', (
    tester,
  ) async {
    final database = await fixture();
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      await database.close();
    });
    await tester.pumpWidget(app(database));
    await waitFor(tester, find.text('No tienes alimentos'));
    await tester.ensureVisible(find.text('Registrar alimento'));
    await tester.tap(find.text('Registrar alimento'));
    await tester.pumpAndSettle();
    await enter(tester, 'Nombre', 'No guardar F2-05');
    await tester.ensureVisible(find.text('Cancelar'));
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Descartar'));
    await tester.pumpAndSettle();
    expect(await FoodRepository(database).list(), isEmpty);
    expect(find.text('No tienes alimentos'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
