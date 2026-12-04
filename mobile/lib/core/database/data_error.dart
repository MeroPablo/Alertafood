enum DataErrorKind { validation, conflict, notFound, storage, schema }

/// Mensajes seguros: nunca incluyen SQL, nombres, notas ni errores del plugin.
final class DataError implements Exception {
  const DataError(this.kind, this.message, {this.sqliteResultCode});

  final DataErrorKind kind;
  final String message;

  /// Diagnóstico opcional exclusivamente numérico, sin mensajes del plugin.
  final int? sqliteResultCode;

  @override
  String toString() => message;
}
