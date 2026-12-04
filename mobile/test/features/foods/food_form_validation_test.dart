import 'package:alertafood/features/foods/application/food_form_validation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Fechas españolas estrictas, sin normalización silenciosa', () {
    for (final invalid in [
      '',
      '31/02/2027',
      '29/02/2027',
      '1/05/2027',
      '10/13/2027',
      '00/05/2027',
      '10/05/0000',
      '2027-05-10',
      '10/05/2027\n',
    ]) {
      expect(FoodFormValidation.date(invalid), isNotNull, reason: invalid);
    }
    for (final valid in ['29/02/2028', '01/01/0001', '31/12/9999']) {
      expect(FoodFormValidation.date(valid), isNull);
      expect(
        FoodFormValidation.formatDate(FoodFormValidation.parseDate(valid)),
        valid,
      );
    }
  });
  test('Valida Unicode, notas y cantidades mediante contratos existentes', () {
    expect(FoodFormValidation.name('   '), isNotNull);
    expect(FoodFormValidation.name('😀' * 100), isNull);
    expect(FoodFormValidation.name('😀' * 101), isNotNull);
    expect(FoodFormValidation.notes('😀' * 500), isNull);
    expect(FoodFormValidation.notes('😀' * 501), isNotNull);
    for (final value in ['0', '-1', '1,2345', '1,234.56', '1000000', '']) {
      expect(FoodFormValidation.quantity(value), isNotNull);
    }
    for (final value in ['0,001', '0.5', '999999,999']) {
      expect(FoodFormValidation.quantity(value), isNull);
    }
  });
}
