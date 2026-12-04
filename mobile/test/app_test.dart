import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'food_test_support.dart';

void main() {
  testWidgets('Muestra inventario y utiliza el idioma español', (tester) async {
    await tester.pumpWidget(testApp(FakeFoods()));
    await tester.pumpAndSettle();

    expect(find.text('AlertaFood'), findsOneWidget);
    expect(find.text('Inventario'), findsOneWidget);
    expect(find.text('No tienes alimentos'), findsOneWidget);
    final context = tester.element(find.byType(Scaffold));
    expect(Localizations.localeOf(context), const Locale('es'));
    expect(MaterialLocalizations.of(context).closeButtonTooltip, 'Cerrar');
    expect(tester.takeException(), isNull);
  });

  testWidgets('Admite texto al 200 % en horizontal con desplazamiento', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 360);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.pumpWidget(testApp(FakeFoods()));
    await tester.pumpAndSettle();

    // AppBar aplica su límite Material al título. Comprobar la escala del
    // contenido desplazable, no la escala interna del encabezado de AppBar.
    final title = find.text('Inventario');
    expect(MediaQuery.textScalerOf(tester.element(title)).scale(16), 32);
    expect(title, findsOneWidget);
    final message = find.textContaining('Borrar los datos de la app');
    await tester.ensureVisible(message);
    await tester.pumpAndSettle();
    expect(message, findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
