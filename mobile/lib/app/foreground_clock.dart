import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/time/time_providers.dart';
import '../features/foods/application/food_providers.dart';

/// Único propietario del observador y temporizador; no escribe datos ni monta
/// un segundo reloj por pantalla. No detecta cambios horarios en segundo plano.
class ForegroundClock extends ConsumerStatefulWidget {
  const ForegroundClock({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<ForegroundClock> createState() => _ForegroundClockState();
}

class _ForegroundClockState extends ConsumerState<ForegroundClock>
    with WidgetsBindingObserver {
  Timer? _timer;
  bool _active = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _active = lifecycle == null || lifecycle == AppLifecycleState.resumed;
    // También permite volver a montar la app en el mismo scope sin modificar
    // un provider ya observado durante el build del árbol.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _check();
    });
  }

  void _check() {
    _timer?.cancel();
    if (!_active || !ref.read(foregroundClockEnabledProvider)) return;
    ref.read(todayProvider.notifier).refresh();
    _timer = Timer(nextClockCheck(ref.read(localNowProvider)()), _check);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _active = state == AppLifecycleState.resumed;
    _timer?.cancel();
    if (_active) {
      ref.read(todayProvider.notifier).refresh();
      // Solo lecturas: el editor usa su snapshot y no pierde el borrador.
      ref.invalidate(inventoryProvider);
      ref.invalidate(foodDetailProvider);
      _check();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
