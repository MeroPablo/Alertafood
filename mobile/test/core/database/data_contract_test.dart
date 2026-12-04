import 'package:alertafood/core/database/data_error.dart';
import 'package:alertafood/core/database/data_validation.dart';
import 'package:alertafood/core/time/civil_date.dart';
import 'package:alertafood/features/categories/data/category_mapping.dart';
import 'package:alertafood/features/foods/data/food_mapping.dart';
import 'package:alertafood/features/foods/data/food_record.dart';
import 'package:alertafood/features/foods/domain/quantity.dart';
import 'package:flutter_test/flutter_test.dart';

Matcher errorKind(DataErrorKind kind) =>
    isA<DataError>().having((e) => e.kind, 'kind', kind);
String repeated(String value, int count) => List.filled(count, value).join();

void main() {
  test('nombres recortados; puntos Unicode, no unidades UTF16', () {
    expect(
      DataValidation.name('\u2003 Frutas \u00a0', category: true),
      'Frutas',
    );
    expect(
      DataValidation.name(repeated('🥑', 50), category: true).runes.length,
      50,
    );
    expect(
      DataValidation.name(repeated('🥑', 100), category: false).runes.length,
      100,
    );
    for (final value in ['', ' \u2003\u00a0', repeated('🥑', 51), 'a\u0000b']) {
      expect(
        () => DataValidation.name(value, category: true),
        throwsA(errorKind(DataErrorKind.validation)),
      );
    }
    expect(
      () => DataValidation.name(repeated('a', 101), category: false),
      throwsA(errorKind(DataErrorKind.validation)),
    );
  });

  test('claves conservan tildes, espacios internos y formas Unicode', () {
    expect(CategoryMapping.nameValues('  LÁCTEOS  '), {
      'name': 'LÁCTEOS',
      'name_key': 'lácteos',
    });
    expect(DataValidation.key('A  B'), 'a  b');
    expect(DataValidation.key('Á'), isNot(DataValidation.key('A')));
    expect(DataValidation.key('é'), isNot(DataValidation.key('e\u0301')));
  });

  test('notas no se recortan y cuentan puntos Unicode', () {
    expect(DataValidation.notes(' '), ' ');
    expect(DataValidation.notes(repeated('🥑', 500)).runes.length, 500);
    expect(
      () => DataValidation.notes(repeated('🥑', 501)),
      throwsA(errorKind(DataErrorKind.validation)),
    );
    expect(DataValidation.notes(''), '');
    expect(
      () => DataValidation.notes('nota\u0000oculta'),
      throwsA(errorKind(DataErrorKind.validation)),
    );
  });

  test('fechas estrictas y caducidad pasada permitida', () {
    expect(DataValidation.date('0001-01-01'), CivilDate(1, 1, 1));
    expect(DataValidation.date('2028-02-29'), CivilDate(2028, 2, 29));
    for (final text in [
      '2027-02-29',
      '2028-02-31',
      '0000-01-01',
      '10000-01-01',
      ' 2027-01-01',
      '2027-1-1',
    ]) {
      expect(
        () => DataValidation.date(text),
        throwsA(errorKind(DataErrorKind.validation)),
      );
    }
  });

  test('corte 09:00 exacto, submilisegundo y cambios de calendario', () {
    expect(
      DataValidation.reminderFrom(DateTime(2028, 2, 29, 8, 59, 59)),
      CivilDate(2028, 2, 29),
    );
    expect(
      DataValidation.reminderFrom(DateTime(2028, 2, 29, 9)),
      CivilDate(2028, 2, 29),
    );
    expect(
      DataValidation.reminderFrom(DateTime(2028, 2, 29, 9, 0, 0, 0, 1)),
      CivilDate(2028, 3, 1),
    );
    expect(
      DataValidation.reminderFrom(DateTime(2027, 12, 31, 10)),
      CivilDate(2028, 1, 1),
    );
    expect(
      DataValidation.reminderFrom(DateTime(9999, 12, 31, 9)),
      CivilDate(9999, 12, 31),
    );
    expect(
      () => DataValidation.reminderFrom(DateTime(9999, 12, 31, 9, 0, 0, 1)),
      throwsA(errorKind(DataErrorKind.validation)),
    );
  });

  test('instantes UTC canónicos con precisión de milisegundos', () {
    final instant = DateTime.utc(2027, 5, 10, 1, 2, 3, 4, 567);
    expect(DataValidation.utcTimestamp(instant), '2027-05-10T01:02:03.004Z');
    expect(
      DataValidation.parseTimestamp('0001-01-01T00:00:00.000Z'),
      DateTime.utc(1),
    );
    for (final value in [
      '2027-02-31T00:00:00.000Z',
      '2027-05-10T24:00:00.000Z',
      '2027-05-10T00:00:00Z',
      '2027-05-10T00:00:00.000+00:00',
    ]) {
      expect(() => DataValidation.parseTimestamp(value), throwsFormatException);
    }
  });

  test('DTO a mapa y vuelta conserva milésimas, unidad y fechas civiles', () {
    final values = FoodMapping.draftValues(
      FoodDraft(
        name: '  Leche 🥛  ',
        quantity: Quantity.parse('0,001', unit: QuantityUnit.liter),
        expirationDate: CivilDate(1, 1, 1),
        notes: ' nota ',
      ),
    );
    expect(values['quantity'], 1);
    expect(values['name'], 'Leche 🥛');
    expect(values['name_search'], 'leche 🥛');
    expect(values['category_id'], isNull);
    final row = <String, Object?>{
      ...values,
      'id': 1,
      'entry_date': '2027-05-10',
      'reminder_from_date': '2027-05-11',
      'created_at': '2027-05-10T01:02:03.004Z',
      'updated_at': '2027-05-09T01:02:03.004Z',
    };
    final record = FoodMapping.fromRow(row);
    expect(record.quantity.thousandths, 1);
    expect(record.quantity.unit, QuantityUnit.liter);
    expect(record.expirationDate, CivilDate(1, 1, 1));
    expect(record.entryDate, CivilDate(2027, 5, 10));
    expect(record.notes, ' nota ');
    expect(record.updatedAt.isBefore(record.createdAt), isTrue);
    for (final replacement in <Map<String, Object?>>[
      {'quantity': 0},
      {'quantity': 1.5},
      {'expiration_date': '2027-02-31'},
      {'name_search': 'otro'},
      {'unit': 'l'},
      {'id': -1},
      {'category_id': 0},
      {'name': null},
      {'quantity': null},
      {'notes': null},
      {'created_at': null},
      {'updated_at': null},
      {'expiration_date': null},
      {'entry_date': null},
      {'reminder_from_date': null},
      {'name': 'a\u0000b'},
      {'notes': 'a\u0000b'},
    ]) {
      expect(
        () => FoodMapping.fromRow({...row, ...replacement}),
        throwsA(errorKind(DataErrorKind.storage)),
      );
    }
  });

  test(
    'categoría mapeada verifica correspondencia nombre/clave y timestamp',
    () {
      final row = <String, Object?>{
        'id': 1,
        'name': 'Lácteos',
        'name_key': 'lácteos',
        'created_at': '2027-05-10T01:02:03.004Z',
      };
      expect(CategoryMapping.fromRow(row).name, 'Lácteos');
      expect(
        () => CategoryMapping.fromRow({...row, 'name_key': 'lacteos'}),
        throwsA(errorKind(DataErrorKind.storage)),
      );
      for (final replacement in <Map<String, Object?>>[
        {'name': null},
        {'name_key': null},
        {'created_at': null},
        {'name': 'a\u0000b'},
        {'name_key': 'a\u0000b'},
      ]) {
        expect(
          () => CategoryMapping.fromRow({...row, ...replacement}),
          throwsA(errorKind(DataErrorKind.storage)),
        );
      }
    },
  );
}
