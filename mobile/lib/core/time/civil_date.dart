/// Fecha gregoriana sin hora ni zona, entre 0001-01-01 y 9999-12-31.
final class CivilDate implements Comparable<CivilDate> {
  factory CivilDate(int year, int month, int day) {
    RangeError.checkValueInInterval(year, 1, 9999, 'year');
    RangeError.checkValueInInterval(month, 1, 12, 'month');
    RangeError.checkValueInInterval(day, 1, _daysInMonth(year, month), 'day');
    return CivilDate._(year, month, day);
  }

  const CivilDate._(this.year, this.month, this.day);

  /// Solo admite YYYY-MM-DD canónico; no recorta ni normaliza entradas.
  factory CivilDate.parse(String text) {
    final match = RegExp(r'^[0-9]{4}-[0-9]{2}-[0-9]{2}$').firstMatch(text);
    if (match == null || match.end != text.length) {
      throw const FormatException('La fecha debe tener formato YYYY-MM-DD.');
    }
    try {
      return CivilDate(
        int.parse(text.substring(0, 4)),
        int.parse(text.substring(5, 7)),
        int.parse(text.substring(8, 10)),
      );
    } on RangeError {
      throw const FormatException('La fecha gregoriana no es válida.');
    }
  }

  /// Conserva los componentes de la zona del valor recibido, sin convertirlo.
  /// El llamador decide la zona; la hora no interviene en el resultado.
  factory CivilDate.fromDateTime(DateTime value) =>
      CivilDate(value.year, value.month, value.day);

  final int year;
  final int month;
  final int day;

  static bool _isLeapYear(int year) =>
      year % 4 == 0 && (year % 100 != 0 || year % 400 == 0);

  static int _daysInMonth(int year, int month) {
    if (month == 2) return _isLeapYear(year) ? 29 : 28;
    return const [4, 6, 9, 11].contains(month) ? 30 : 31;
  }

  static int _daysBeforeYear(int year) {
    final previous = year - 1;
    return previous * 365 + previous ~/ 4 - previous ~/ 100 + previous ~/ 400;
  }

  /// Ordinal base cero; no usa instantes ni duraciones entre horas locales.
  int get _ordinal {
    var result = _daysBeforeYear(year) + day - 1;
    for (var m = 1; m < month; m++) {
      result += _daysInMonth(year, m);
    }
    return result;
  }

  /// Días calendario de [other] a esta fecha; negativo si es anterior.
  int differenceInDays(CivilDate other) => _ordinal - other._ordinal;

  CivilDate addDays(int days) {
    final ordinal = _ordinal;
    final lastOrdinal = _daysBeforeYear(10000) - 1;
    RangeError.checkValueInInterval(
      days,
      -ordinal,
      lastOrdinal - ordinal,
      'days',
    );
    final target = ordinal + days;
    var low = 1;
    var high = 9999;
    while (low < high) {
      final middle = (low + high + 1) ~/ 2;
      if (_daysBeforeYear(middle) <= target) {
        low = middle;
      } else {
        high = middle - 1;
      }
    }
    var remaining = target - _daysBeforeYear(low);
    var month = 1;
    while (remaining >= _daysInMonth(low, month)) {
      remaining -= _daysInMonth(low, month);
      month++;
    }
    return CivilDate._(low, month, remaining + 1);
  }

  @override
  int compareTo(CivilDate other) => _ordinal.compareTo(other._ordinal);

  @override
  bool operator ==(Object other) =>
      other is CivilDate &&
      year == other.year &&
      month == other.month &&
      day == other.day;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() =>
      '${year.toString().padLeft(4, '0')}-'
      '${month.toString().padLeft(2, '0')}-'
      '${day.toString().padLeft(2, '0')}';
}
