// Solo fixtures nuevos f2_06_test_*; resultados documentados en docs/F2-06.md.
// No usa alertafood.db, deleteDatabase, desinstalación ni datos personales.
import 'package:alertafood/app/app.dart';
import 'package:alertafood/core/database/alertafood_database.dart';
import 'package:alertafood/core/database/data_error.dart';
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

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final now = DateTime(2027, 5, 10, 12);
  var counter = 0;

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
      if (finder.evaluate().isNotEmpty) {
        // Durante una transición ambas rutas pueden contener el mismo texto.
        await tester.pumpAndSettle();
        if (finder.evaluate().isNotEmpty) return;
      }
    }
    fail('No apareció el estado esperado de la interfaz.');
  }

  Finder field(String label) => find.byWidgetPredicate(
    (widget) => widget is TextField && widget.decoration?.labelText == label,
  );
  Future<void> enter(WidgetTester tester, String label, String value) async {
    await tester.ensureVisible(field(label));
    await tester.pumpAndSettle();
    await tester.enterText(field(label), value);
    await tester.pump();
  }

  Future<void> tap(WidgetTester tester, String text) async {
    // pumpAndSettle no espera el temporizador de duración de un SnackBar.
    // Dejar que desaparezca naturalmente antes de tocar controles inferiores.
    for (
      var i = 0;
      i < 200 && find.byType(SnackBar).evaluate().isNotEmpty;
      i++
    ) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(
      find.byType(SnackBar),
      findsNothing,
      reason: 'El aviso transitorio sigue cubriendo los controles.',
    );
    // Cerrar el teclado como antes de pulsar una acción de formulario. Android
    // puede entregar cambios de insets después de que pumpAndSettle termine.
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    for (var i = 0; i < 100; i++) {
      await Scrollable.ensureVisible(
        tester.element(find.text(text).last),
        alignment: 0.5,
      );
      await tester.pump(const Duration(milliseconds: 100));
      if (find.text(text).last.hitTestable().evaluate().isNotEmpty) break;
    }
    expect(find.text(text).last.hitTestable(), findsOneWidget);
    await tester.tap(find.text(text).last);
    await tester.pump();
  }

  testWidgets(
    'UI SQLite: alta/detalle/editar/cancelar/eliminar y reaperturas aisladas',
    (tester) async {
      final path = p.join(
        await getDatabasesPath(),
        'f2_06_test_${DateTime.now().microsecondsSinceEpoch}_${counter++}.db',
      );
      final opened = <AlertaFoodDatabase>[];
      AlertaFoodDatabase database() {
        final db = AlertaFoodDatabase(path: path, localNow: () => now);
        opened.add(db);
        return db;
      }

      addTearDown(() async {
        await tester.pumpWidget(const SizedBox());
        for (final db in opened) {
          await db.close();
        }
      });
      final initial = database();
      await tester.pumpWidget(app(initial));
      await waitFor(tester, find.text('No tienes alimentos'));
      await tap(tester, 'Registrar alimento');
      await tester.pumpAndSettle();
      await enter(tester, 'Nombre', 'Alimento ficticio F2-06');
      await enter(tester, 'Cantidad', '0,125');
      final units = find.byType(DropdownButtonFormField<QuantityUnit>);
      await tester.ensureVisible(units);
      await tester.pumpAndSettle();
      await tester.tap(units);
      await tester.pumpAndSettle();
      await tester.tap(find.text('L').last);
      await tester.pumpAndSettle();
      await enter(tester, 'Caducidad (DD/MM/AAAA)', '14/05/2027');
      await enter(tester, 'Notas (opcional)', 'Notas iniciales ficticias');
      await tap(tester, 'Guardar');
      await waitFor(tester, find.text('Detalle del alimento'));
      await waitFor(tester, find.text('Alimento ficticio F2-06'));
      final original = (await FoodRepository(initial).list()).single;
      expect(find.text('Notas iniciales ficticias'), findsOneWidget);

      // Cancelar una edición con cambios no persiste nada.
      await tap(tester, 'Editar');
      await waitFor(tester, field('Nombre'));
      await enter(tester, 'Nombre', 'No persistir F2-06');
      await tap(tester, 'Cancelar');
      await waitFor(tester, find.text('¿Descartar los cambios?'));
      await tap(tester, 'Descartar');
      await waitFor(tester, find.text('Detalle del alimento'));
      expect(
        (await FoodRepository(initial).getById(original.id)).name,
        original.name,
      );

      // Edición válida: mismo registro y metadatos de creación intactos.
      await tap(tester, 'Editar');
      await waitFor(tester, field('Nombre'));
      expect(
        tester.widget<TextField>(field('Cantidad')).controller!.text,
        '0,125',
      );
      await enter(tester, 'Nombre', 'Alimento editado F2-06');
      await enter(tester, 'Cantidad', '1,125');
      await enter(tester, 'Caducidad (DD/MM/AAAA)', '09/05/2027');
      await enter(tester, 'Notas (opcional)', 'Notas editadas ficticias');
      expect(
        find.textContaining('Este alimento ya está caducado'),
        findsOneWidget,
      );
      await tap(tester, 'Guardar');
      await waitFor(tester, find.text('Detalle del alimento'));
      await waitFor(tester, find.text('Alimento editado F2-06'));
      final edited = (await FoodRepository(initial).list()).single;
      expect(edited.id, original.id);
      expect(edited.entryDate, original.entryDate);
      expect(edited.createdAt, original.createdAt);
      expect(edited.quantity.thousandths, 1125);
      expect(edited.notes, 'Notas editadas ficticias');
      await tester.pumpWidget(const SizedBox());
      await initial.close();
      final reopened = database();
      await tester.pumpWidget(app(reopened));
      await waitFor(tester, find.text('Alimento editado F2-06'));
      await tap(tester, 'Alimento editado F2-06');
      await waitFor(tester, find.text('Detalle del alimento'));
      await waitFor(tester, find.text('Notas editadas ficticias'));
      expect(find.text('Caducado · Venció hace 1 día'), findsOneWidget);
      final recovered = await FoodRepository(reopened).getById(original.id);
      expect(recovered.entryDate, original.entryDate);
      expect(recovered.createdAt, original.createdAt);

      // Cancelar el diálogo deja el alimento intacto.
      await tap(tester, 'Eliminar');
      await waitFor(tester, find.text('¿Eliminar este alimento?'));
      expect(find.text('Esta acción no se puede deshacer'), findsOneWidget);
      await tap(tester, 'Cancelar');
      await tester.pumpAndSettle();
      expect((await FoodRepository(reopened).list()).single.id, original.id);
      expect(
        (await FoodRepository(reopened).getById(original.id)).name,
        edited.name,
      );

      // Otro registro del mismo fixture debe sobrevivir sin cambios.
      final other = await FoodRepository(reopened).create(
        FoodDraft(
          name: 'Conservar otro F2-06',
          quantity: Quantity.parse('2,5', unit: QuantityUnit.kg),
          expirationDate: original.expirationDate,
          notes: 'No eliminar este registro ficticio',
        ),
      );
      Map<String, Object?> values(FoodRecord food) => {
        'id': food.id,
        'name': food.name,
        'quantity': food.quantity,
        'categoryId': food.categoryId,
        'expiration': food.expirationDate,
        'entry': food.entryDate,
        'created': food.createdAt,
        'updated': food.updatedAt,
        'reminderFrom': food.reminderFromDate,
        'notes': food.notes,
      };
      await tap(tester, 'Eliminar');
      await waitFor(tester, find.text('¿Eliminar este alimento?'));
      await tap(tester, 'Eliminar');
      await waitFor(tester, find.text('Inventario'));
      await waitFor(tester, find.text(other.name));
      expect(
        values((await FoodRepository(reopened).list()).single),
        values(other),
      );
      await tester.pumpWidget(const SizedBox());
      await reopened.close();
      final afterDelete = database();
      await tester.pumpWidget(app(afterDelete));
      await waitFor(tester, find.text(other.name));
      expect(
        values((await FoodRepository(afterDelete).list()).single),
        values(other),
      );
      await expectLater(
        FoodRepository(afterDelete).getById(original.id),
        throwsA(
          isA<DataError>().having(
            (error) => error.kind,
            'kind',
            DataErrorKind.notFound,
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    },
  );
}
