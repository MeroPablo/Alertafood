enum QuantityUnit {
  unidad('unidad'),
  g('g'),
  kg('kg'),
  ml('ml'),
  liter('L');

  const QuantityUnit(this.symbol);

  final String symbol;

  /// Símbolo de persistencia exacto, sensible a mayúsculas y sin recorte.
  static QuantityUnit parse(String symbol) {
    for (final unit in values) {
      if (unit.symbol == symbol) return unit;
    }
    throw const FormatException('La unidad no es válida.');
  }
}

/// Cantidad exacta positiva: 1..999999999 milésimas de una unidad obligatoria.
final class Quantity {
  factory Quantity.fromThousandths(
    int thousandths, {
    required QuantityUnit unit,
  }) {
    RangeError.checkValueInInterval(thousandths, 1, 999999999, 'thousandths');
    return Quantity._(thousandths, unit);
  }

  const Quantity._(this.thousandths, this.unit);

  /// Recorta extremos y admite ceros iniciales (no indican miles).
  /// Dentro del número solo admite dígitos ASCII y coma o punto decimal.
  /// No usa double, redondeo ni conversiones entre unidades.
  factory Quantity.parse(String text, {required QuantityUnit unit}) {
    final input = text.trim();
    final match = RegExp(r'^([0-9]+)(?:[.,]([0-9]{1,3}))?$').firstMatch(input);
    if (match == null || match.end != input.length) {
      throw const FormatException(
        'Introduce una cantidad con hasta tres decimales.',
      );
    }
    final whole = match.group(1)!.replaceFirst(RegExp(r'^0+'), '');
    if (whole.length > 6) {
      throw const FormatException(
        'La cantidad debe estar entre 0,001 y 999999,999.',
      );
    }
    final fraction = (match.group(2) ?? '').padRight(3, '0');
    final value =
        (whole.isEmpty ? 0 : int.parse(whole)) * 1000 + int.parse(fraction);
    if (value < 1 || value > 999999999) {
      throw const FormatException(
        'La cantidad debe estar entre 0,001 y 999999,999.',
      );
    }
    return Quantity._(value, unit);
  }

  final int thousandths;
  final QuantityUnit unit;

  /// Texto decimal canónico con coma, sin ceros fraccionarios innecesarios.
  /// Es reversible mediante parse conservando la unidad por separado.
  String format() {
    final whole = thousandths ~/ 1000;
    final remainder = thousandths % 1000;
    if (remainder == 0) return '$whole';
    final fraction = remainder
        .toString()
        .padLeft(3, '0')
        .replaceFirst(RegExp(r'0+$'), '');
    return '$whole,$fraction';
  }

  @override
  bool operator ==(Object other) =>
      other is Quantity &&
      thousandths == other.thousandths &&
      unit == other.unit;

  @override
  int get hashCode => Object.hash(thousandths, unit);
}
