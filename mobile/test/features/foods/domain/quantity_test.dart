import 'package:alertafood/features/foods/domain/quantity.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Quantity', () {
    test(
      'coma/punto exactos, enteros, límites, extremos y ceros iniciales',
      () {
        final cases = <String, int>{
          '0,001': 1,
          '0.001': 1,
          '999999,999': 999999999,
          '999999.999': 999999999,
          '1': 1000,
          '0,5': 500,
          '0.5': 500,
          '1.125': 1125,
          '1,125': 1125,
          '1.12': 1120,
          '1,1': 1100,
          '1.000': 1000,
          '00001,010': 1010,
          ' \t0,001\n': 1,
          '000000000000000000000000000001': 1000,
        };
        for (final entry in cases.entries) {
          expect(
            Quantity.parse(entry.key, unit: QuantityUnit.kg).thousandths,
            entry.value,
            reason: entry.key,
          );
        }
      },
    );

    test('rechaza cero, negativos, formatos ambiguos y redondeo', () {
      for (final text in [
        '',
        ' ',
        '0',
        '0.000',
        '000,000',
        '-1',
        '+1',
        '1e3',
        '1E-3',
        'NaN',
        'Infinity',
        '.5',
        ',5',
        '1.',
        '1,',
        '0.0001',
        '1.0000',
        '999999.9999',
        '1000000',
        '1000000.001',
        '1,234.56',
        '1.234,56',
        '1 000',
        '1\t000',
        '1\n000',
        '1 000,1',
        '1,000,000',
        '1.000.000',
        '1_000',
        '١',
        '１',
        '1 kg',
        '99999999999999999999999999999999',
      ]) {
        expect(
          () => Quantity.parse(text, unit: QuantityUnit.unidad),
          throwsFormatException,
          reason: text,
        );
      }
    });

    test('valida milésimas recuperadas de persistencia', () {
      for (final value in [-1, 0, 1000000000]) {
        expect(
          () => Quantity.fromThousandths(value, unit: QuantityUnit.g),
          throwsRangeError,
        );
      }
      for (final value in [1, 999999999]) {
        expect(
          Quantity.fromThousandths(value, unit: QuantityUnit.g).thousandths,
          value,
        );
      }
    });

    test(
      'formato canónico español y roundtrip exacto para todas las unidades',
      () {
        final cases = <int, String>{
          1: '0,001',
          10: '0,01',
          100: '0,1',
          999: '0,999',
          1000: '1',
          1001: '1,001',
          1010: '1,01',
          1100: '1,1',
          1125: '1,125',
          999999999: '999999,999',
        };
        for (final unit in QuantityUnit.values) {
          for (final entry in cases.entries) {
            final quantity = Quantity.fromThousandths(entry.key, unit: unit);
            expect(quantity.format(), entry.value);
            final parsed = Quantity.parse(quantity.format(), unit: unit);
            expect(parsed, quantity);
            expect(parsed.hashCode, quantity.hashCode);
            expect(QuantityUnit.parse(unit.symbol), unit);
          }
          // Recorre todas las fracciones posibles, sin aritmética binaria decimal.
          for (var fraction = 0; fraction < 1000; fraction++) {
            final quantity = Quantity.fromThousandths(
              123000 + fraction,
              unit: unit,
            );
            expect(Quantity.parse(quantity.format(), unit: unit), quantity);
          }
        }
      },
    );

    test(
      'unidad obligatoria, símbolos exactos y sin conversiones implícitas',
      () {
        expect(QuantityUnit.values.map((unit) => unit.symbol).toList(), [
          'unidad',
          'g',
          'kg',
          'ml',
          'L',
        ]);
        for (final symbol in ['', 'l', 'KG', 'unidad ', ' L', 'litro']) {
          expect(() => QuantityUnit.parse(symbol), throwsFormatException);
        }
        final grams = Quantity.parse('1', unit: QuantityUnit.g);
        final kilos = Quantity.parse('1', unit: QuantityUnit.kg);
        expect(grams.thousandths, kilos.thousandths);
        expect(grams, isNot(kilos));
      },
    );
  });
}
