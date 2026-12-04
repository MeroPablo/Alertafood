import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'civil_date.dart';

final localNowProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final todayProvider = NotifierProvider<Today, CivilDate>(Today.new);

class Today extends Notifier<CivilDate> {
  @override
  CivilDate build() => CivilDate.fromDateTime(ref.watch(localNowProvider)());

  void refresh() {
    final next = CivilDate.fromDateTime(ref.read(localNowProvider)());
    if (next != state) state = next;
  }
}

// Las pruebas de widgets ajenas al ciclo de vida pueden desactivar el timer.
final foregroundClockEnabledProvider = Provider<bool>((ref) => true);

/// Próxima medianoche LOCAL, no un periodo fijo de 24 horas. La comprobación
/// acotada detecta eventualmente cambios manuales de reloj/zona en primer plano.
Duration nextClockCheck(DateTime now) {
  const maximum = Duration(minutes: 1);
  if (now.year == 9999 && now.month == 12 && now.day == 31) return maximum;
  final midnight = now.isUtc
      ? DateTime.utc(now.year, now.month, now.day + 1)
      : DateTime(now.year, now.month, now.day + 1);
  final remaining = midnight.difference(now);
  if (remaining <= Duration.zero) return const Duration(milliseconds: 1);
  return remaining < maximum ? remaining : maximum;
}
