import 'dart:async';

/// FIFO por clave compartida entre instancias, exclusivamente en este isolate.
/// No ejecuta SQLite ni reintenta acciones. Las claves deben venir normalizadas.
final class WriteCoordinator {
  const WriteCoordinator();

  static final _tails = <String, Completer<void>>{};
  static final _scopeKey = Object();

  /// Número de claves activas o pendientes, sin exponer rutas ni datos.
  int get pendingKeyCount => _tails.length;

  Future<T> runKeyed<T>(String key, Future<T> Function() action) async {
    final parentScope = Zone.current[_scopeKey] as _WriteScope?;
    if (parentScope != null && parentScope.active) {
      // Rechazar antes de encolar evita esperar la propia transacción o ciclos
      // entre claves. Dentro de write se usa el Transaction recibido, no write.
      throw StateError('No se permiten escrituras coordinadas anidadas.');
    }
    final previous = _tails[key];
    final finished = Completer<void>();
    _tails[key] = finished;
    if (previous != null) {
      await previous.future;
    }
    final scope = _WriteScope();
    try {
      return await runZoned<Future<T>>(action, zoneValues: {_scopeKey: scope});
    } finally {
      scope.active = false;
      if (identical(_tails[key], finished)) {
        _tails.remove(key);
      }
      // La cola solo recibe señales de finalización. El error de action se
      // propaga a su llamador, nunca envenena las escrituras posteriores.
      finished.complete();
    }
  }
}

final class _WriteScope {
  bool active = true;
}
