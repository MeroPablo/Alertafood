import 'package:alertafood/core/time/civil_date.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CivilDate', () {
    test('formato canónico, igualdad, hash y orden calendario', () {
      final first = CivilDate(1, 1, 1);
      final last = CivilDate(9999, 12, 31);
      expect(first.toString(), '0001-01-01');
      expect(last.toString(), '9999-12-31');
      expect(CivilDate.parse(first.toString()), first);
      expect(CivilDate.parse(last.toString()), last);
      expect({first, CivilDate.parse('0001-01-01')}, hasLength(1));
      expect(first.compareTo(first), 0);
      expect(first.compareTo(last), lessThan(0));
      expect(last.compareTo(first), greaterThan(0));
      final dates = [CivilDate(2025, 1, 1), CivilDate(2024, 12, 31)];
      dates.sort();
      expect(dates.first, CivilDate(2024, 12, 31));
    });

    test('rechaza normalizaciones, formatos y componentes fuera de rango', () {
      for (final text in [
        '',
        '2024-2-01',
        '2024-02-1',
        '24-02-01',
        '01/02/2024',
        '2024-02-30',
        '2023-02-29',
        '2024-04-31',
        '2024-00-01',
        '2024-13-01',
        '2024-01-00',
        '2024-01-32',
        '0000-01-01',
        '10000-01-01',
        '-001-01-01',
        ' 2024-01-01',
        '2024-01-01 ',
        '2024-01-01\n',
        '2024-01-01T00:00:00Z',
        '２０２４-01-01',
      ]) {
        expect(
          () => CivilDate.parse(text),
          throwsFormatException,
          reason: text,
        );
      }
      for (final components in [
        [0, 1, 1],
        [10000, 1, 1],
        [2024, 0, 1],
        [2024, 13, 1],
        [2024, 1, 0],
        [2024, 2, 30],
        [1900, 2, 29],
        [2100, 2, 29],
      ]) {
        expect(
          () => CivilDate(components[0], components[1], components[2]),
          throwsRangeError,
        );
      }
    });

    test('bisiestos gregorianos 1900, 2000, 2024 y 2100', () {
      for (final year in [1900, 2000, 2024, 2100]) {
        final leap = year == 2000 || year == 2024;
        final february = CivilDate(year, 2, 28);
        final march = CivilDate(year, 3, 1);
        expect(march.differenceInDays(february), leap ? 2 : 1);
        expect(february.differenceInDays(march), leap ? -2 : -1);
        expect(february.addDays(leap ? 2 : 1), march);
        expect(march.addDays(leap ? -2 : -1), february);
        if (leap) {
          expect(february.addDays(1), CivilDate.parse('$year-02-29'));
        } else {
          expect(() => CivilDate.parse('$year-02-29'), throwsFormatException);
        }
      }
    });

    test('cruces de mes/año y extremos del calendario', () {
      expect(CivilDate(2024, 4, 30).addDays(1), CivilDate(2024, 5, 1));
      expect(CivilDate(2024, 5, 1).addDays(-1), CivilDate(2024, 4, 30));
      expect(CivilDate(2024, 12, 31).addDays(1), CivilDate(2025, 1, 1));
      expect(CivilDate(2025, 1, 1).addDays(-1), CivilDate(2024, 12, 31));
      final first = CivilDate(1, 1, 1);
      final last = CivilDate(9999, 12, 31);
      expect(last.differenceInDays(first), 3652058);
      expect(first.addDays(3652058), last);
      expect(last.addDays(-3652058), first);
      expect(first.addDays(0), first);
      expect(last.addDays(0), last);
      expect(() => first.addDays(-1), throwsRangeError);
      expect(() => last.addDays(1), throwsRangeError);
      expect(() => first.addDays(3652059), throwsRangeError);
    });

    test('hora irrelevante y sin conversión implícita de zona', () {
      for (final utc in [false, true]) {
        final early = utc ? DateTime.utc(2024, 3, 31) : DateTime(2024, 3, 31);
        final late = utc
            ? DateTime.utc(2024, 3, 31, 23, 59, 59)
            : DateTime(2024, 3, 31, 23, 59, 59);
        expect(CivilDate.fromDateTime(early), CivilDate(2024, 3, 31));
        expect(CivilDate.fromDateTime(late), CivilDate(2024, 3, 31));
      }
      // Fechas usuales de cambio DST: solo se comparan ordinales civiles.
      for (final date in [CivilDate(2024, 3, 31), CivilDate(2024, 10, 27)]) {
        expect(date.addDays(1).differenceInDays(date), 1);
        expect(date.differenceInDays(date.addDays(-1)), 1);
      }
    });

    test(
      'aritmética reversible en todos los meses de años representativos',
      () {
        for (final year in [1, 1900, 2000, 2024, 2100, 9999]) {
          for (var month = 1; month <= 12; month++) {
            final date = CivilDate(year, month, 1);
            for (final offset in [0, 1, 27]) {
              final next = date.addDays(offset);
              expect(next.differenceInDays(date), offset);
              expect(next.addDays(-offset), date);
            }
          }
        }
      },
    );
  });
}
