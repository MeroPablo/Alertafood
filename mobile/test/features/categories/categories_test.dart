import 'dart:async';

import 'package:alertafood/app/router.dart';
import 'package:alertafood/core/database/data_error.dart';
import 'package:alertafood/features/categories/application/category_providers.dart';
import 'package:alertafood/features/categories/data/category_record.dart';
import 'package:alertafood/features/foods/application/food_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../food_test_support.dart';

ProviderContainer scope(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));

Future<void> press(WidgetTester tester, String text) async {
  final target = find.text(text).last;
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> openCategories(
  WidgetTester tester,
  FakeCategories categories, {
  FakeFoods? foods,
}) async {
  await tester.pumpWidget(
    testApp(foods ?? FakeFoods(), categories: categories),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('Categorías'));
  await tester.pumpAndSettle();
}

void main() {
  for (final failure in [false, true]) {
    for (final android in [false, true]) {
      testWidgets(
        'Acceso con inventario ${failure ? 'fallido' : 'vacío'} y retorno ${android ? 'Android' : 'AppBar'}',
        (tester) async {
          final foods = FakeFoods();
          if (failure) foods.listError = Exception('privado');
          await openCategories(tester, FakeCategories(), foods: foods);
          expect(
            scope(tester)
                .read(routerProvider)
                .routeInformationProvider
                .value
                .uri
                .path,
            '/categorias',
          );
          expect(find.text('Lácteos'), findsOneWidget);
          if (android) {
            await tester.binding.handlePopRoute();
          } else {
            await tester.tap(find.byTooltip('Volver al inventario'));
          }
          await tester.pumpAndSettle();
          expect(find.text('Inventario'), findsOneWidget);
        },
      );
    }
  }

  testWidgets('Catálogo carga/error seguro/reintento/vacío diferenciado', (
    tester,
  ) async {
    final categories = FakeCategories()
      ..loading = Completer<List<CategoryRecord>>();
    await tester.pumpWidget(testApp(FakeFoods(), categories: categories));
    await tester.pump();
    scope(tester).read(routerProvider).go('/categorias');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    categories.loading!.completeError(Exception('SQL privado'));
    categories.loading = null;
    categories.rows.clear();
    await tester.pumpAndSettle();
    expect(
      find.textContaining('No se pudieron cargar las categorías'),
      findsOneWidget,
    );
    expect(find.textContaining('No tienes categorías'), findsNothing);
    expect(find.textContaining('SQL privado'), findsNothing);
    await press(tester, 'Reintentar');
    expect(find.textContaining('No tienes categorías'), findsOneWidget);
    expect(find.text('Crear categoría'), findsOneWidget);
    expect(categories.createCalls, 0);
  });

  testWidgets(
    'Nombre vacío/whitespace/51 Unicode no escribe, 50 Unicode se recorta',
    (tester) async {
      final categories = FakeCategories();
      await openCategories(tester, categories);
      await press(tester, 'Crear categoría');
      for (final value in ['', ' \u2003\u00a0', '🥑' * 51]) {
        await enter(tester, 'Nombre de categoría', value);
        await press(tester, 'Guardar');
        expect(
          find.textContaining('El nombre debe tener entre 1 y 50'),
          findsOneWidget,
        );
        expect(categories.createCalls, 0);
      }
      await enter(tester, 'Nombre de categoría', '  ${'🥑' * 50}  ');
      await press(tester, 'Guardar');
      expect(categories.rows.last.name, '🥑' * 50);
      expect(categories.createCalls, 1);
      expect(find.text('Categoría guardada.'), findsOneWidget);
    },
  );

  testWidgets('Duplicado inline ignora caso/extremos, permite propio nombre', (
    tester,
  ) async {
    final categories = FakeCategories();
    await openCategories(tester, categories);
    await press(tester, 'Crear categoría');
    await enter(tester, 'Nombre de categoría', '  LÁCTEOS ');
    await press(tester, 'Guardar');
    expect(
      find.text('Ya existe una categoría con ese nombre.'),
      findsOneWidget,
    );
    expect(
      tester
          .widget<TextField>(input('Nombre de categoría'))
          .decoration!
          .errorText,
      'Ya existe una categoría con ese nombre.',
    );
    expect(categories.rows, hasLength(1));
    await enter(tester, 'Nombre de categoría', 'Lacteos');
    await press(tester, 'Guardar');
    expect(categories.rows, hasLength(2));
    final row = find.byKey(const ValueKey('category-1'));
    await tester.tap(
      find.descendant(of: row, matching: find.text('Renombrar')),
    );
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(input('Nombre de categoría')).controller!.text,
      'Lácteos',
    );
    await press(tester, 'Guardar');
    expect(categories.renamedIds, [1]);
    expect(categories.rows.first.name, 'Lácteos');
    final ownId = categories.rows.singleWhere((c) => c.name == 'Lacteos').id;
    final ownRow = find.byKey(ValueKey('category-$ownId'));
    await tester.tap(
      find.descendant(of: ownRow, matching: find.text('Renombrar')),
    );
    await tester.pumpAndSettle();
    await enter(tester, 'Nombre de categoría', '  LÁCTEOS  ');
    await press(tester, 'Guardar');
    expect(
      find.text('Ya existe una categoría con ese nombre.'),
      findsOneWidget,
    );
    expect(categories.rows.last.name, 'Lacteos');
    await press(tester, 'Cancelar');
    await press(tester, 'Descartar');
  });

  for (final rename in [false, true]) {
    testWidgets(
      '${rename ? 'Renombrar' : 'Crear'} error conserva nombre y reintento explícito',
      (tester) async {
        final categories = FakeCategories();
        final original = categories.rows.first;
        if (rename) {
          categories.renameError = Exception('SQL privado');
        } else {
          categories.createError = Exception('SQL privado');
        }
        await openCategories(tester, categories);
        await press(tester, rename ? 'Renombrar' : 'Crear categoría');
        await enter(tester, 'Nombre de categoría', '  Nombre  nuevo  ');
        await press(tester, 'Guardar');
        expect(
          find.textContaining('No se pudo guardar la categoría'),
          findsOneWidget,
        );
        expect(find.textContaining('SQL privado'), findsNothing);
        expect(find.text('Categoría guardada.'), findsNothing);
        expect(
          tester
              .widget<TextField>(input('Nombre de categoría'))
              .controller!
              .text,
          '  Nombre  nuevo  ',
        );
        expect(categories.rows.first, same(original));
        categories.renameError = categories.createError = null;
        await press(tester, 'Guardar');
        expect(categories.rows.last.name, 'Nombre  nuevo');
        expect(rename ? categories.renameCalls : categories.createCalls, 2);
        if (rename) {
          expect(categories.rows.single.id, original.id);
          expect(categories.rows.single.createdAt, original.createdAt);
        }
      },
    );

    testWidgets(
      '${rename ? 'Rename' : 'Create'} commit y lectura fallida: reintentar solo lee',
      (tester) async {
        final pending = Completer<void>();
        final categories = FakeCategories();
        if (rename) {
          categories.renaming = pending;
        } else {
          categories.creating = pending;
        }
        await openCategories(tester, categories);
        await press(tester, rename ? 'Renombrar' : 'Crear categoría');
        await enter(tester, 'Nombre de categoría', 'Persistida');
        await tester.tap(find.text('Guardar'));
        await tester.pump();
        categories.error = Exception('lectura privada');
        pending.complete();
        await tester.pumpAndSettle();
        expect(input('Nombre de categoría'), findsNothing);
        expect(find.text('Categoría guardada.'), findsOneWidget);
        expect(
          find.textContaining('No se pudieron cargar las categorías'),
          findsOneWidget,
        );
        categories.error = null;
        await press(tester, 'Reintentar');
        expect(find.text('Persistida'), findsOneWidget);
        expect(rename ? categories.renameCalls : categories.createCalls, 1);
      },
    );

    testWidgets(
      '${rename ? 'Rename' : 'Create'} cerrojos doble modal/write, atrás y barrera durante await',
      (tester) async {
        final pending = Completer<void>();
        final categories = FakeCategories();
        if (rename) {
          categories.renaming = pending;
        } else {
          categories.creating = pending;
        }
        await openCategories(tester, categories);
        if (rename) {
          final button = tester.widget<TextButton>(
            find.widgetWithText(TextButton, 'Renombrar'),
          );
          button.onPressed!();
          button.onPressed!();
        } else {
          final button = tester.widget<FilledButton>(
            find.ancestor(
              of: find.text('Crear categoría'),
              matching: find.byWidgetPredicate(
                (widget) => widget is FilledButton,
              ),
            ),
          );
          button.onPressed!();
          button.onPressed!();
        }
        await tester.pumpAndSettle();
        expect(input('Nombre de categoría'), findsOneWidget);
        await enter(tester, 'Nombre de categoría', 'Una sola');
        final save = tester.widget<FilledButton>(
          find.widgetWithText(FilledButton, 'Guardar'),
        );
        save.onPressed!();
        save.onPressed!();
        await tester.pump();
        await tester.binding.handlePopRoute();
        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();
        expect(find.text('Guardando…'), findsOneWidget);
        expect(find.text('¿Descartar los cambios?'), findsNothing);
        expect(
          tester.widget<TextField>(input('Nombre de categoría')).enabled,
          isFalse,
        );
        expect(rename ? categories.renameCalls : categories.createCalls, 1);
        pending.complete();
        await tester.pumpAndSettle();
        expect(find.text('Una sola'), findsOneWidget);
      },
    );
  }

  for (final exit in ['Cancelar', 'Android', 'barrera']) {
    testWidgets('Borrador $exit confirma descarte y conserva al seguir', (
      tester,
    ) async {
      final categories = FakeCategories();
      await openCategories(tester, categories);
      await press(tester, 'Crear categoría');
      await enter(tester, 'Nombre de categoría', 'Borrador');
      if (exit == 'Cancelar') {
        await press(tester, 'Cancelar');
      } else if (exit == 'Android') {
        await tester.binding.handlePopRoute();
      } else {
        await tester.tapAt(const Offset(5, 5));
      }
      await tester.pumpAndSettle();
      expect(find.text('¿Descartar los cambios?'), findsOneWidget);
      await press(tester, 'Seguir editando');
      expect(
        tester.widget<TextField>(input('Nombre de categoría')).controller!.text,
        'Borrador',
      );
      await press(tester, 'Cancelar');
      await press(tester, 'Descartar');
      expect(input('Nombre de categoría'), findsNothing);
      expect(categories.createCalls, 0);
    });
  }

  testWidgets(
    'Restaurar nombre original elimina dirty; cancelar sin cambios no confirma',
    (tester) async {
      final categories = FakeCategories();
      await openCategories(tester, categories);
      await press(tester, 'Crear categoría');
      await press(tester, 'Cancelar');
      expect(find.text('¿Descartar los cambios?'), findsNothing);
      await press(tester, 'Renombrar');
      await enter(tester, 'Nombre de categoría', 'Temporal');
      await enter(tester, 'Nombre de categoría', 'Lácteos');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(input('Nombre de categoría'), findsNothing);
      expect(categories.renameCalls + categories.createCalls, 0);
    },
  );

  for (final exit in ['Cancelar', 'Android', 'barrera']) {
    testWidgets('Delete $exit conserva categoría y alimentos', (tester) async {
      final foods = FakeFoods()..rows.add(foodRecord(categoryId: 1));
      final original = foods.rows.single;
      final categories = FakeCategories()..foods = foods;
      await openCategories(tester, categories, foods: foods);
      await press(tester, 'Eliminar');
      expect(find.text('¿Eliminar esta categoría?'), findsOneWidget);
      expect(
        find.textContaining('Los alimentos se conservarán'),
        findsOneWidget,
      );
      if (exit == 'Cancelar') {
        await press(tester, 'Cancelar');
      } else if (exit == 'Android') {
        await tester.binding.handlePopRoute();
      } else {
        await tester.tapAt(const Offset(5, 5));
      }
      await tester.pumpAndSettle();
      expect(find.text('¿Eliminar esta categoría?'), findsNothing);
      expect(categories.deleteCalls, 0);
      expect(categories.rows, hasLength(1));
      expect(foods.rows.single, same(original));
    });
  }

  testWidgets(
    'Delete pendiente bloquea doble write/back/barrier; conserva otros y metadata',
    (tester) async {
      final foods = FakeFoods()
        ..rows.addAll([
          foodRecord(categoryId: 1),
          foodRecord(id: 2, name: 'Otro', categoryId: 2),
        ]);
      final original = foods.rows.first;
      final other = foods.rows.last;
      final categories = FakeCategories()
        ..foods = foods
        ..deleting = Completer<void>();
      await openCategories(tester, categories, foods: foods);
      await press(tester, 'Eliminar');
      final button = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Eliminar'),
      );
      button.onPressed!();
      button.onPressed!();
      await tester.pump();
      await tester.binding.handlePopRoute();
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(find.text('Eliminando…'), findsOneWidget);
      expect(categories.deleteCalls, 1);
      expect(foods.rows.first, same(original));
      categories.deleting!.complete();
      await tester.pumpAndSettle();
      expect(categories.rows, isEmpty);
      expect(foods.rows, hasLength(2));
      expect(foods.rows.first.categoryId, isNull);
      expect(foods.rows.first.name, original.name);
      expect(foods.rows.first.quantity, same(original.quantity));
      expect(foods.rows.first.createdAt, original.createdAt);
      expect(foods.rows.first.updatedAt, original.updatedAt);
      expect(foods.rows.first.entryDate, original.entryDate);
      expect(foods.rows.first.reminderFromDate, original.reminderFromDate);
      expect(foods.rows.last, same(other));
    },
  );

  testWidgets(
    'Delete error mantiene diálogo/registro; retry explícito y lectura postcommit fallida',
    (tester) async {
      final categories = FakeCategories()
        ..deleteError = Exception('SQL privado');
      await openCategories(tester, categories);
      await press(tester, 'Eliminar');
      await press(tester, 'Eliminar');
      expect(
        find.textContaining('No se pudo eliminar la categoría'),
        findsOneWidget,
      );
      expect(find.textContaining('SQL privado'), findsNothing);
      expect(categories.rows, hasLength(1));
      expect(find.text('¿Eliminar esta categoría?'), findsOneWidget);
      categories.deleteError = null;
      categories.error = Exception('lectura privada');
      await press(tester, 'Eliminar');
      expect(categories.rows, isEmpty);
      expect(
        find.textContaining('No se pudieron cargar las categorías'),
        findsOneWidget,
      );
      categories.error = null;
      await press(tester, 'Reintentar');
      expect(categories.deleteCalls, 2);
      expect(find.textContaining('No tienes categorías'), findsOneWidget);
    },
  );

  for (final delete in [false, true]) {
    testWidgets(
      '${delete ? 'Delete' : 'Rename'} desaparecida: informa sin éxito/recrear/repetir',
      (tester) async {
        final categories = FakeCategories();
        await openCategories(tester, categories);
        await press(tester, delete ? 'Eliminar' : 'Renombrar');
        categories.rows.clear();
        await press(tester, delete ? 'Eliminar' : 'Guardar');
        expect(
          find.textContaining('La categoría ya no está disponible'),
          findsOneWidget,
        );
        expect(find.text('Categoría guardada.'), findsNothing);
        expect(find.textContaining('Categoría eliminada.'), findsNothing);
        await press(tester, delete ? 'Eliminar' : 'Guardar');
        expect(delete ? categories.deleteCalls : categories.renameCalls, 1);
        expect(categories.createCalls, 0);
        await press(tester, 'Cancelar');
        expect(find.textContaining('No tienes categorías'), findsOneWidget);
      },
    );
  }

  testWidgets('Nombres 50 Unicode, 360 dp/200 % y diálogos desplazables', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final categories = FakeCategories()
      ..rows[0] = CategoryRecord(
        id: 1,
        name: 'Á' * 50,
        createdAt: testNow.toUtc(),
      );
    await openCategories(tester, categories);
    await press(tester, 'Renombrar');
    await enter(tester, 'Nombre de categoría', '🥑' * 51);
    await press(tester, 'Guardar');
    expect(tester.takeException(), isNull);
    await enter(tester, 'Nombre de categoría', 'Á' * 50);
    await press(tester, 'Cancelar');
    await press(tester, 'Eliminar');
    await press(tester, 'Cancelar');
    expect(tester.takeException(), isNull);
  });

  test(
    'Fixtures respetan unicidad con tildes y espacios internos, IDs propios',
    () async {
      final categories = FakeCategories();
      await expectLater(
        categories.create(' LÁCTEOS '),
        throwsA(
          isA<DataError>().having(
            (e) => e.kind,
            'kind',
            DataErrorKind.conflict,
          ),
        ),
      );
      await categories.create('Lacteos');
      await categories.create('A B');
      await categories.create('A  B');
      final original = await categories.getById(1);
      final renamed = await categories.rename(1, ' LÁCTEOS ');
      expect(renamed.id, original.id);
      expect(renamed.createdAt, original.createdAt);
      await expectLater(
        categories.rename(categories.rows.last.id, 'lácteos'),
        throwsA(isA<DataError>()),
      );
    },
  );

  for (final missing in [false, true]) {
    test(
      'Mismo container: rename/delete ${missing ? 'notFound' : 'commit'} invalidan catálogo, inventario y toda family',
      () async {
        final foods = FakeFoods()
          ..rows.addAll([
            foodRecord(categoryId: 1),
            foodRecord(id: 2, categoryId: 1),
          ]);
        final categories = FakeCategories()..foods = foods;
        final container = ProviderContainer(
          overrides: [
            foodInventoryPortProvider.overrideWithValue(foods),
            categoryCatalogPortProvider.overrideWithValue(categories),
          ],
        );
        addTearDown(container.dispose);
        await container.read(categoryCatalogProvider.future);
        await container.read(inventoryProvider.future);
        await container.read(foodDetailProvider(1).future);
        await container.read(foodDetailProvider(2).future);
        final beforeRename = foods.getCalls;
        if (missing) categories.rows.clear();
        final rename = container.read(renameCategoryProvider)(1, 'Renombrada');
        if (missing) {
          await expectLater(rename, throwsA(isA<DataError>()));
        } else {
          expect((await rename).id, 1);
        }
        final catalog = await container.read(categoryCatalogProvider.future);
        expect(
          catalog.isEmpty ? null : catalog.single.name,
          missing ? null : 'Renombrada',
        );
        await container.read(inventoryProvider.future);
        await container.read(foodDetailProvider(1).future);
        await container.read(foodDetailProvider(2).future);
        expect(foods.getCalls, beforeRename + 2);
        final before = foods.getCalls;
        if (missing) {
          // Simula FK aplicada por otro consumidor, sin reinsertar la categoría.
          foods.rows[0] = foodRecord();
          foods.rows[1] = foodRecord(id: 2);
        }
        final deletion = container.read(deleteCategoryProvider)(1);
        if (missing) {
          await expectLater(deletion, throwsA(isA<DataError>()));
        } else {
          await deletion;
        }
        expect((await container.read(categoryCatalogProvider.future)), isEmpty);
        expect(
          (await container.read(inventoryProvider.future))
              .every((f) => f.categoryId == null),
          isTrue,
        );
        expect(
          (await container.read(foodDetailProvider(1).future)).categoryId,
          isNull,
        );
        expect(
          (await container.read(foodDetailProvider(2).future)).categoryId,
          isNull,
        );
        expect(foods.getCalls, before + 2);
        expect(categories.renameCalls, 1);
        expect(categories.deleteCalls, 1);
      },
    );
  }

  testWidgets(
    'Catálogo renombrado/eliminado no resetea borrador alimento y Sin categoría funciona',
    (tester) async {
      final foods = FakeFoods()..rows.add(foodRecord(categoryId: 1));
      final categories = FakeCategories()..foods = foods;
      await tester.pumpWidget(testApp(foods, categories: categories));
      await tester.pumpAndSettle();
      final container = scope(tester);
      container.read(routerProvider).go('/alimentos/1/editar');
      await tester.pumpAndSettle();
      await enter(tester, 'Nombre', 'Borrador conservado');
      await enter(tester, 'Notas (opcional)', 'No perder notas');
      await container.read(renameCategoryProvider)(1, 'Nuevo rótulo');
      await tester.pumpAndSettle();
      expect(find.text('Nuevo rótulo'), findsOneWidget);
      expect(
        tester.widget<TextField>(input('Nombre')).controller!.text,
        'Borrador conservado',
      );
      await container.read(deleteCategoryProvider)(1);
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(input('Notas (opcional)')).controller!.text,
        'No perder notas',
      );
      await tapSave(tester);
      await tester.pumpAndSettle();
      expect(foods.updateCalls, 0);
      expect(
        find.text('Verifica la categoría o elige Sin categoría.'),
        findsOneWidget,
      );
      final selector = find.byType(DropdownButtonFormField<int>);
      await tester.ensureVisible(selector);
      await tester.tap(selector);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sin categoría').last);
      await tester.pumpAndSettle();
      await tapSave(tester);
      await tester.pumpAndSettle();
      expect(foods.rows.single.name, 'Borrador conservado');
      expect(foods.rows.single.notes, 'No perder notas');
      expect(foods.rows.single.categoryId, isNull);
    },
  );
}
