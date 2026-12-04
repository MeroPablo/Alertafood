import '../../../core/database/data_error.dart';
import '../../../core/database/data_validation.dart';
import '../../../core/time/civil_date.dart';
import '../domain/quantity.dart';

abstract final class FoodFormValidation {
  static String? name(String? value) =>
      _validate(() => DataValidation.name(value ?? '', category: false));
  static String? notes(String? value) =>
      _validate(() => DataValidation.notes(value ?? ''));
  static String? quantity(String? value) =>
      _validate(() => Quantity.parse(value ?? '', unit: QuantityUnit.unidad));
  static String? date(String? value) => _validate(() => parseDate(value ?? ''));

  static CivilDate parseDate(String text) {
    final match = RegExp(r'^([0-9]{2})/([0-9]{2})/([0-9]{4})$')
        .firstMatch(text);
    if (match == null || match.end != text.length) {
      throw const FormatException('Introduce una fecha válida: DD/MM/AAAA.');
    }
    try {
      return CivilDate(
        int.parse(match[3]!),
        int.parse(match[2]!),
        int.parse(match[1]!),
      );
    } on RangeError {
      throw const FormatException(
        'Introduce una fecha gregoriana válida (0001–9999).',
      );
    }
  }

  static String formatDate(CivilDate date) =>
      '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}/'
      '${date.year.toString().padLeft(4, '0')}';

  static String? _validate(Object? Function() read) {
    try {
      read();
      return null;
    } on DataError catch (error) {
      return error.message;
    } on FormatException catch (error) {
      return error.message;
    }
  }
}
