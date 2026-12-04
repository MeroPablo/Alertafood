import 'package:alertafood/app/router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../food_test_support.dart';

void main() {
  test('ID estricto no admite overflow, signos, ceros ni sufijos', () {
    for (final value in [
      '',
      '0',
      '-1',
      '+1',
      '01',
      ' 1',
      '1\n',
      '1.0',
      'nuevo',
      '9' * 100,
    ]) {
      expect(foodRouteId(value), isNull, reason: value);
    }
    expect(foodRouteId('999'), 999);
  });

  testWidgets(
    'Rutas inválidas no llaman al puerto; nuevo no se interpreta como ID',
    (tester) async {
      final foods = FakeFoods();
      await tester.pumpWidget(testApp(foods));
      await tester.pumpAndSettle();
      final router = ProviderScope.containerOf(
        tester.element(find.byType(Scaffold)),
      ).read(routerProvider);
      for (final path in [
        '/alimentos/0',
        '/alimentos/-1/editar',
        '/alimentos/01',
        '/alimentos/${'9' * 100}',
        '/alimentos/nuevo/editar',
      ]) {
        final calls = foods.listCalls;
        router.go(path);
        await tester.pumpAndSettle();
        expect(find.text('Esta pantalla no está disponible.'), findsOneWidget);
        expect(
          foods.getCalls +
              foods.createCalls +
              foods.updateCalls +
              foods.deleteCalls,
          0,
        );
        expect(foods.listCalls, calls);
      }
      router.go('/alimentos/nuevo');
      await tester.pumpAndSettle();
      expect(find.text('Nuevo alimento'), findsOneWidget);
      expect(foods.getCalls, 0);
      router.go('/alimentos/999');
      await tester.pumpAndSettle();
      expect(foods.readIds, [999]);
      expect(find.text('El alimento ya no está disponible'), findsOneWidget);
    },
  );

  testWidgets('Raíz muestra Inicio; ruta desconocida recupera inventario', (
    tester,
  ) async {
    await tester.pumpWidget(testApp(FakeFoods()));
    await tester.pumpAndSettle();
    final context = tester.element(find.byType(Scaffold));
    final router = ProviderScope.containerOf(context).read(routerProvider);
    router.go('/');
    await tester.pumpAndSettle();
    expect(find.text('Inicio'), findsOneWidget);
    expect(find.text('Total: 0'), findsOneWidget);
    expect(find.text('Ver inventario'), findsOneWidget);
    router.go('/pantalla-inexistente');
    await tester.pumpAndSettle();
    expect(find.text('Esta pantalla no está disponible.'), findsOneWidget);
    await tester.tap(find.text('Volver al inventario'));
    await tester.pumpAndSettle();
    expect(find.text('Inventario'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
