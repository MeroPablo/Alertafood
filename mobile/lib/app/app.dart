import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme/app_theme.dart';
import 'router.dart';
import 'foreground_clock.dart';

class AlertaFoodApp extends ConsumerWidget {
  const AlertaFoodApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ForegroundClock(
      child: MaterialApp.router(
        title: 'AlertaFood',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        locale: const Locale('es'),
        supportedLocales: const [Locale('es')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        routerConfig: ref.watch(routerProvider),
      ),
    );
  }
}
