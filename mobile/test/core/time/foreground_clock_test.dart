import 'package:alertafood/app/app.dart';
import 'package:alertafood/app/router.dart';
import 'package:alertafood/core/time/civil_date.dart';
import 'package:alertafood/core/time/time_providers.dart';
import 'package:alertafood/features/foods/application/food_providers.dart';
import 'package:alertafood/features/foods/application/inventory_overview_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../food_test_support.dart';

ProviderContainer scope(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));

Widget clockApp(FakeFoods foods, DateTime Function() clock) => ProviderScope(
  overrides: [
    foodInventoryPortProvider.overrideWithValue(foods),
    categoryCatalogPortProvider.overrideWithValue(FakeCategories()),
    localNowProvider.overrideWithValue(clock),
  ],
  child: const AlertaFoodApp(),
);

void main() {
  test(
    'Espera hasta medianoche civil, acota comprobación y admite extremos',
    () {
      expect(
        nextClockCheck(DateTime(2027, 5, 10, 23, 59, 58)),
        const Duration(seconds: 2),
      );
      expect(
        nextClockCheck(DateTime(2027, 5, 10, 12)),
        const Duration(minutes: 1),
      );
      expect(nextClockCheck(DateTime(1, 1, 1)), const Duration(minutes: 1));
      expect(
        nextClockCheck(DateTime(9999, 12, 31, 23, 59, 59)),
        const Duration(minutes: 1),
      );
    },
  );

  testWidgets(
    'Medianoche primer plano actualiza inventario y resumen sin escribir',
    (tester) async {
      var now = DateTime(2027, 5, 10, 23, 59, 59);
      final foods = FakeFoods()..rows.add(foodRecord());
      final original = foods.rows.single;
      await tester.pumpWidget(clockApp(foods, () => now));
      await tester.pumpAndSettle();
      final container = scope(tester);
      expect(find.text('Próximo a vencer · Vence hoy'), findsOneWidget);
      expect(container.read(inventorySummaryProvider).requireValue.upcoming, 1);
      final reads = foods.listCalls;
      now = DateTime(2027, 5, 11);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text('Caducado · Venció hace 1 día'), findsOneWidget);
      expect(container.read(inventorySummaryProvider).requireValue.expired, 1);
      expect(foods.listCalls, reads);
      expect(foods.rows.single, same(original));
      expect(foods.createCalls + foods.updateCalls + foods.deleteCalls, 0);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(minutes: 2));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Pausa cancela timer; retomar refresca lecturas y admite fecha hacia atrás/zona simulada',
    (tester) async {
      var now = DateTime(2027, 5, 10, 12);
      final foods = FakeFoods()..rows.add(foodRecord());
      await tester.pumpWidget(clockApp(foods, () => now));
      await tester.pumpAndSettle();
      final container = scope(tester);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      now = DateTime(2027, 5, 12);
      await tester.pump(const Duration(minutes: 2));
      expect(container.read(todayProvider), CivilDate(2027, 5, 10));
      final reads = foods.listCalls;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(container.read(todayProvider), CivilDate(2027, 5, 12));
      expect(foods.listCalls, greaterThan(reads));
      // La fuente sustituida representa los componentes locales de otra zona.
      now = DateTime.utc(2027, 5, 9, 23);
      await tester.pump(const Duration(minutes: 1));
      await tester.pumpAndSettle();
      expect(container.read(todayProvider), CivilDate(2027, 5, 9));
      expect(find.text('Próximo a vencer · Vence en 1 día'), findsOneWidget);
      expect(foods.createCalls + foods.updateCalls + foods.deleteCalls, 0);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(minutes: 2));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Detalle y advertencia del editor comparten fecha; borrador y metadatos intactos al retomar',
    (tester) async {
      var now = DateTime(2027, 5, 10, 23, 59, 59);
      final foods = FakeFoods()..rows.add(foodRecord(notes: 'Nota original'));
      final original = foods.rows.single;
      await tester.pumpWidget(clockApp(foods, () => now));
      await tester.pumpAndSettle();
      final container = scope(tester);
      container.read(routerProvider).go('/alimentos/1');
      await tester.pumpAndSettle();
      expect(find.text('Próximo a vencer · Vence hoy'), findsOneWidget);
      now = DateTime(2027, 5, 11);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text('Caducado · Venció hace 1 día'), findsOneWidget);
      expect(container.read(inventorySummaryProvider).requireValue.expired, 1);
      container.read(routerProvider).go('/alimentos/1/editar');
      await tester.pumpAndSettle();
      await enter(tester, 'Nombre', 'Borrador no guardado');
      await enter(tester, 'Notas (opcional)', 'Notas pendientes');
      expect(
        find.textContaining('Este alimento ya está caducado'),
        findsOneWidget,
      );
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      now = DateTime(2027, 5, 10, 9);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Este alimento ya está caducado'),
        findsNothing,
      );
      expect(
        tester.widget<TextField>(input('Nombre')).controller!.text,
        'Borrador no guardado',
      );
      expect(
        tester.widget<TextField>(input('Notas (opcional)')).controller!.text,
        'Notas pendientes',
      );
      expect(
        tester
            .widget<TextField>(input('Caducidad (DD/MM/AAAA)'))
            .controller!
            .text,
        '10/05/2027',
      );
      expect(container.read(inventorySummaryProvider).requireValue.upcoming, 1);
      expect(foods.rows.single, same(original));
      expect(foods.createCalls + foods.updateCalls + foods.deleteCalls, 0);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(minutes: 2));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Fallo de lectura al retomar es error, no vacío ni ceros y sin escrituras',
    (tester) async {
      var now = DateTime(2027, 5, 10, 12);
      final foods = FakeFoods()..rows.add(foodRecord());
      await tester.pumpWidget(clockApp(foods, () => now));
      await tester.pumpAndSettle();
      final container = scope(tester);
      container.read(routerProvider).go('/');
      await tester.pumpAndSettle();
      expect(find.text('Total: 1'), findsOneWidget);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      foods.listError = Exception('Datos privados');
      now = DateTime(2027, 5, 11, 12);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(
        find.textContaining('No se pudo cargar el resumen'),
        findsOneWidget,
      );
      expect(find.text('Total: 0'), findsNothing);
      expect(find.text('Total: 1'), findsNothing);
      expect(find.text('No tienes alimentos'), findsNothing);
      expect(find.textContaining('Datos privados'), findsNothing);
      expect(foods.createCalls + foods.updateCalls + foods.deleteCalls, 0);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(minutes: 2));
      expect(tester.takeException(), isNull);
    },
  );
}
