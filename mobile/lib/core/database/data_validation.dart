import '../time/civil_date.dart';
import 'data_error.dart';

abstract final class DataValidation {
  static T stored<T>(T Function() read) {
    try {
      return read();
    } on DataError {
      throw const DataError(
        DataErrorKind.storage,
        'Los datos almacenados no son válidos.',
      );
    } on FormatException {
      throw const DataError(
        DataErrorKind.storage,
        'Los datos almacenados no son válidos.',
      );
    } on TypeError {
      throw const DataError(
        DataErrorKind.storage,
        'Los datos almacenados no tienen el tipo esperado.',
      );
    } on RangeError {
      throw const DataError(
        DataErrorKind.storage,
        'Los datos almacenados están fuera del rango permitido.',
      );
    }
  }

  static String name(String value, {required bool category}) {
    final trimmed = value.trim();
    final maximum = category ? 50 : 100;
    if (trimmed.isEmpty ||
        trimmed.runes.length > maximum ||
        trimmed.contains('\u0000')) {
      throw DataError(
        DataErrorKind.validation,
        'El nombre debe tener entre 1 y $maximum caracteres y no contener NUL.',
      );
    }
    return trimmed;
  }

  static String key(String trimmedName) => trimmedName.toLowerCase();

  static String notes(String value) {
    if (value.runes.length > 500 || value.contains('\u0000')) {
      throw const DataError(
        DataErrorKind.validation,
        'Las notas admiten hasta 500 caracteres y no pueden contener NUL.',
      );
    }
    return value;
  }

  static void id(int value) {
    if (value <= 0) {
      throw const DataError(
        DataErrorKind.validation,
        'El identificador debe ser positivo.',
      );
    }
  }

  static CivilDate date(String value) {
    try {
      return CivilDate.parse(value);
    } on FormatException {
      throw const DataError(
        DataErrorKind.validation,
        'La fecha gregoriana no es válida.',
      );
    }
  }

  /// Se invoca durante la transacción de escritura, no al abrir formularios.
  static CivilDate reminderFrom(DateTime localNow) {
    try {
      final today = CivilDate.fromDateTime(localNow);
      final afterCutoff =
          localNow.hour > 9 ||
          (localNow.hour == 9 &&
              (localNow.minute != 0 ||
                  localNow.second != 0 ||
                  localNow.millisecond != 0 ||
                  localNow.microsecond != 0));
      return afterCutoff ? today.addDays(1) : today;
    } on RangeError {
      throw const DataError(
        DataErrorKind.validation,
        'El próximo recordatorio queda fuera del rango de fechas permitido.',
      );
    }
  }

  static String utcTimestamp(DateTime instant) {
    final utc = instant.toUtc();
    if (utc.year < 1 || utc.year > 9999) {
      throw const DataError(
        DataErrorKind.validation,
        'El instante queda fuera del rango permitido.',
      );
    }
    // El contrato técnico conserva milisegundos, sin microsegundos adicionales.
    return DateTime.fromMillisecondsSinceEpoch(
      utc.millisecondsSinceEpoch,
      isUtc: true,
    ).toIso8601String();
  }

  static DateTime parseTimestamp(String value) {
    if (!RegExp(
      r'^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}\.[0-9]{3}Z$',
    ).hasMatch(value)) {
      throw const FormatException('Instante UTC inválido.');
    }
    final parsed = DateTime.parse(value);
    if (parsed.year < 1 ||
        parsed.year > 9999 ||
        parsed.toIso8601String() != value) {
      throw const FormatException('Instante UTC inválido.');
    }
    return parsed;
  }
}
