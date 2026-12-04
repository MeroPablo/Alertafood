// Solo Android autorizado y datos ficticios. No ejecuta la app ni sus widgets.
// Los archivos f2_04_test_* se conservan; nunca se llama deleteDatabase.
import 'dart:io';

import 'package:alertafood/core/database/alertafood_database.dart';
import 'package:alertafood/core/database/data_error.dart';
import 'package:alertafood/core/database/schema_v1.dart';
import 'package:alertafood/core/time/civil_date.dart';
import 'package:alertafood/features/categories/data/category_repository.dart';
import 'package:alertafood/features/foods/data/food_record.dart';
import 'package:alertafood/features/foods/data/food_repository.dart';
import 'package:alertafood/features/foods/domain/quantity.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

Matcher dataError(DataErrorKind kind) =>
    isA<DataError>().having((e) => e.kind, 'kind', kind);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  var counter = 0;
  late AlertaFoodDatabase store;
  late FoodRepository foods;
  late CategoryRepository categories;
  late String testPath;
  late DateTime localNow;
  late DateTime utcNow;

  FoodDraft draft({
    String name = 'Leche',
    int? categoryId,
    int thousandths = 500,
    CivilDate? expiration,
  }) => FoodDraft(
    name: name,
    categoryId: categoryId,
    quantity: Quantity.fromThousandths(thousandths, unit: QuantityUnit.kg),
    expirationDate: expiration ?? CivilDate(2027, 5, 10),
    notes: 'Prueba ficticia',
  );

  AlertaFoodDatabase newStore() => AlertaFoodDatabase(
    factory: databaseFactory,
    path: testPath,
    localNow: () => localNow,
    utcNow: () => utcNow,
  );

  Future<Map<String, Object?>> state() async =>
      (await (await store.connection).query('notification_state')).single;

  Map<String, Object?> foodFields(FoodRecord record) => {
    'id': record.id,
    'name': record.name,
    'category_id': record.categoryId,
    'quantity': record.quantity.thousandths,
    'unit': record.quantity.unit.symbol,
    'expiration_date': record.expirationDate.toString(),
    'entry_date': record.entryDate.toString(),
    'notes': record.notes,
    'created_at': record.createdAt.toIso8601String(),
    'updated_at': record.updatedAt.toIso8601String(),
    'reminder_from_date': record.reminderFromDate.toString(),
  };

  Future<Map<String, List<Map<String, Object?>>>> snapshot(
    Database db,
  ) async => {
    'foods': await db.query('foods', orderBy: 'id'),
    'categories': await db.query('categories', orderBy: 'id'),
    'notification_state': await db.query('notification_state', orderBy: 'id'),
    'notification_deliveries': await db.query(
      'notification_deliveries',
      orderBy: 'local_date',
    ),
  };

  Future<void> rejectSqlUnchanged(
    Database db,
    Future<int> Function() action,
  ) async {
    final before = await snapshot(db);
    await expectLater(action(), throwsA(isA<DatabaseException>()));
    expect(await snapshot(db), before);
  }

  setUp(() async {
    if (!Platform.isAndroid) {
      throw StateError('Esta suite requiere SQLite real de Android.');
    }
    final root = await databaseFactory.getDatabasesPath();
    final directory = await Directory(
      p.join(
        root,
        'f2_04_test_${DateTime.now().microsecondsSinceEpoch}_${counter++}',
      ),
    ).create();
    testPath = p.join(directory.path, 'f2_04_test_fixture.db');
    expect(p.basename(testPath), isNot(AlertaFoodDatabase.filename));
    localNow = DateTime(2027, 5, 10, 9);
    utcNow = DateTime.utc(2027, 5, 10, 13, 0, 0, 123);
    store = newStore();
    foods = FoodRepository(store);
    categories = CategoryRepository(store);
  });

  tearDown(() async => store.close());

  testWidgets(
    'android_metadata normal del framework se admite y conserva intacta',
    (_) async {
      // Apertura nativa sin callbacks: Android crea sus metadatos antes de v1.
      final native = await databaseFactory.openDatabase(
        testPath,
        options: OpenDatabaseOptions(singleInstance: false),
      );
      late List<Map<String, Object?>> metadataRows;
      late List<Map<String, Object?>> metadataColumns;
      late List<Map<String, Object?>> metadataObject;
      try {
        metadataObject = await native.rawQuery(
          'SELECT type, name, sql FROM sqlite_master WHERE name = ?',
          ['android_metadata'],
        );
        expect(metadataObject, hasLength(1));
        expect(metadataObject.single['type'], 'table');
        expect(
          (metadataObject.single['sql']! as String).trim().replaceAll(
            RegExp(r'\s+'),
            ' ',
          ),
          'CREATE TABLE android_metadata (locale TEXT)',
        );
        metadataColumns = await native.rawQuery(
          'PRAGMA table_info(android_metadata)',
        );
        expect(metadataColumns, [
          {
            'cid': 0,
            'name': 'locale',
            'type': 'TEXT',
            'notnull': 0,
            'dflt_value': null,
            'pk': 0,
          },
        ]);
        metadataRows = await native.query('android_metadata', orderBy: 'rowid');
        expect(await native.getVersion(), 0);
      } finally {
        await native.close();
      }
      final db = await store.connection;
      expect(await db.getVersion(), 1);
      expect(await categories.list(), hasLength(7));
      expect(
        await db.query('android_metadata', orderBy: 'rowid'),
        metadataRows,
      );
      expect(
        await db.rawQuery('PRAGMA table_info(android_metadata)'),
        metadataColumns,
      );
      expect(
        await db.rawQuery(
          'SELECT type, name, sql FROM sqlite_master WHERE name = ?',
          ['android_metadata'],
        ),
        metadataObject,
      );
      await foods.create(draft());
      final before = await snapshot(db);
      await store.close();
      store = newStore();
      final reopened = await store.connection;
      expect(await snapshot(reopened), before);
      expect(
        await reopened.query('android_metadata', orderBy: 'rowid'),
        metadataRows,
      );
      expect(
        await reopened.rawQuery('PRAGMA table_info(android_metadata)'),
        metadataColumns,
      );
      expect(
        await reopened.rawQuery(
          'SELECT type, name, sql FROM sqlite_master WHERE name = ?',
          ['android_metadata'],
        ),
        metadataObject,
      );
    },
  );

  testWidgets(
    'android_metadata adulterada se rechaza sin reparar ni perder filas',
    (_) async {
      final category = await categories.create('Metadatos fixture');
      await foods.create(draft(categoryId: category.id));
      final db = await store.connection;
      final before = await snapshot(db);
      // Solo este fixture aislado, sin eliminar tabla ni tocar la fila locale.
      await db.execute('ALTER TABLE android_metadata ADD COLUMN extra TEXT');
      final metadataRows = await db.query('android_metadata', orderBy: 'rowid');
      final metadataColumns = await db.rawQuery(
        'PRAGMA table_info(android_metadata)',
      );
      final metadataObject = await db.rawQuery(
        'SELECT type, name, sql FROM sqlite_master WHERE name = ?',
        ['android_metadata'],
      );
      expect(metadataColumns, hasLength(2));
      await store.close();
      store = newStore();
      await expectLater(
        store.connection,
        throwsA(dataError(DataErrorKind.schema)),
      );
      final raw = await databaseFactory.openDatabase(
        testPath,
        options: OpenDatabaseOptions(readOnly: true, singleInstance: false),
      );
      try {
        expect(await snapshot(raw), before);
        expect(await raw.getVersion(), 1);
        expect(
          await raw.query('android_metadata', orderBy: 'rowid'),
          metadataRows,
        );
        expect(
          await raw.rawQuery('PRAGMA table_info(android_metadata)'),
          metadataColumns,
        );
        expect(
          await raw.rawQuery(
            'SELECT type, name, sql FROM sqlite_master WHERE name = ?',
            ['android_metadata'],
          ),
          metadataObject,
        );
      } finally {
        await raw.close();
      }
    },
  );

  testWidgets('v1, índices, semillas únicas y FK en cada conexión', (_) async {
    final db = await store.connection;
    expect(await db.getVersion(), 1);
    expect(
      (await categories.list()).map((c) => c.name).toSet(),
      SchemaV1.seeds.toSet(),
    );
    expect((await state())['revision'], 0);
    expect((await state())['dirty'], 0);
    for (final index in SchemaV1.indexes.keys) {
      expect(
        await db.rawQuery(
          'SELECT name FROM sqlite_master WHERE type = ? AND name = ?',
          ['index', index],
        ),
        hasLength(1),
      );
    }
    expect(
      (await db.rawQuery('PRAGMA index_info(foods_expiration_id)'))
          .map((r) => r['name']),
      ['expiration_date', 'id'],
    );
    expect(
      (await db.rawQuery('PRAGMA index_info(foods_category_expiration_id)'))
          .map((r) => r['name']),
      ['category_id', 'expiration_date', 'id'],
    );
    final other = newStore();
    try {
      final db2 = await other.connection;
      for (final connection in [db, db2]) {
        expect(
          Sqflite.firstIntValue(
            await connection.rawQuery('PRAGMA foreign_keys'),
          ),
          1,
        );
        expect(
          Sqflite.firstIntValue(
            await connection.rawQuery('PRAGMA busy_timeout'),
          ),
          AlertaFoodDatabase.busyTimeoutMilliseconds,
        );
      }
      final record = await foods.create(draft());
      final row = Map<String, Object?>.from(
        (await db.query(
          'foods',
          where: 'id = ?',
          whereArgs: [record.id],
        )).single,
      )..remove('id');
      row['category_id'] = 999999;
      for (final connection in [db, db2]) {
        final before = await snapshot(connection);
        await expectLater(
          connection.insert('foods', row),
          throwsA(isA<DatabaseException>()),
        );
        expect(await snapshot(connection), before);
      }
      final otherFoods = FoodRepository(other);
      final otherCategories = CategoryRepository(other);
      final firstCategory = await categories.create(
        'Relación primera conexión',
      );
      final linkedOnSecond = await otherFoods.create(
        draft(categoryId: firstCategory.id),
      );
      await categories.delete(firstCategory.id);
      expect(foodFields(await otherFoods.getById(linkedOnSecond.id)), {
        ...foodFields(linkedOnSecond),
        'category_id': null,
      });
      final secondCategory = await otherCategories.create(
        'Relación segunda conexión',
      );
      final linkedOnFirst = await foods.create(
        draft(categoryId: secondCategory.id),
      );
      await otherCategories.delete(secondCategory.id);
      expect(foodFields(await foods.getById(linkedOnFirst.id)), {
        ...foodFields(linkedOnFirst),
        'category_id': null,
      });
      expect(await db.rawQuery('PRAGMA foreign_key_check'), isEmpty);
      expect(await db2.rawQuery('PRAGMA foreign_key_check'), isEmpty);
    } finally {
      await other.close();
    }
  });

  testWidgets('CRUD, relaciones, relojes al escribir y reapertura exacta', (
    _,
  ) async {
    final category = await categories.create('  Prueba propia  ');
    final first = await foods.create(
      draft(
        categoryId: category.id,
        thousandths: 1,
        expiration: CivilDate(1, 1, 1),
      ),
    );
    final second = await foods.create(
      draft(thousandths: 999999999, expiration: CivilDate(9999, 12, 31)),
    );
    expect(first.quantity.thousandths, 1);
    expect(first.entryDate, CivilDate(2027, 5, 10));
    expect(first.reminderFromDate, CivilDate(2027, 5, 10));
    expect(first.createdAt, utcNow);
    final pendingDraft = draft(categoryId: category.id, name: ' Editado ');
    localNow = DateTime(2027, 5, 11, 10);
    utcNow = DateTime.utc(
      2027,
      5,
      9,
      1,
      2,
      3,
      456,
    ); // Reloj retrocedido permitido.
    final edited = await foods.update(first.id, pendingDraft);
    expect(edited.name, 'Editado');
    expect(edited.entryDate, first.entryDate);
    expect(edited.createdAt, first.createdAt);
    expect(edited.updatedAt, utcNow);
    expect(edited.reminderFromDate, CivilDate(2027, 5, 12));
    await categories.rename(category.id, 'Renombrada');
    expect((await foods.getById(first.id)).categoryId, category.id);
    await categories.delete(category.id);
    final detached = await foods.getById(first.id);
    expect(detached.categoryId, isNull);
    expect(detached.reminderFromDate, edited.reminderFromDate);
    expect(detached.updatedAt, edited.updatedAt);
    expect(detached.createdAt, edited.createdAt);
    expect(detached.entryDate, edited.entryDate);
    expect(
      (await state())['revision'],
      6,
    ); // categoría + dos altas + edición + renombre + borrado.
    expect((await state())['dirty'], 1);
    final beforeReopen = await snapshot(await store.connection);
    await store.close();
    store = newStore();
    foods = FoodRepository(store);
    categories = CategoryRepository(store);
    expect(await snapshot(await store.connection), beforeReopen);
    expect(foodFields(await foods.getById(first.id)), foodFields(detached));
    expect(foodFields(await foods.getById(second.id)), foodFields(second));
    await expectLater(
      categories.getById(category.id),
      throwsA(dataError(DataErrorKind.notFound)),
    );
    expect((await foods.getById(second.id)).quantity.thousandths, 999999999);
    expect((await foods.getById(first.id)).updatedAt, utcNow);
    expect(
      (await foods.getById(second.id)).expirationDate,
      CivilDate(9999, 12, 31),
    );
    await foods.delete(first.id);
    final afterDelete = await snapshot(await store.connection);
    await store.close();
    store = newStore();
    foods = FoodRepository(store);
    categories = CategoryRepository(store);
    expect(await snapshot(await store.connection), afterDelete);
    expect(foodFields(await foods.getById(second.id)), foodFields(second));
    await expectLater(
      categories.getById(category.id),
      throwsA(dataError(DataErrorKind.notFound)),
    );
    await expectLater(
      foods.getById(first.id),
      throwsA(dataError(DataErrorKind.notFound)),
    );
    expect((await foods.list()).map((r) => r.id), [second.id]);
  });

  testWidgets('semillas borradas o renombradas no se reponen', (_) async {
    final initial = await categories.list();
    final fruits = initial.singleWhere((c) => c.name == 'Frutas');
    final other = initial.singleWhere((c) => c.name == 'Otros');
    await categories.rename(fruits.id, 'Frutas nuevas');
    await categories.delete(other.id);
    await store.close();
    store = newStore();
    categories = CategoryRepository(store);
    final names = (await categories.list()).map((c) => c.name).toList();
    expect(names, hasLength(6));
    expect(names, contains('Frutas nuevas'));
    expect(names, isNot(contains('Frutas')));
    expect(names, isNot(contains('Otros')));
  });

  testWidgets('unicidad Unicode, parámetros SQL y orden estable', (_) async {
    final accent = await categories.create('  ÁRBOL  ');
    final beforeDuplicate = await snapshot(await store.connection);
    await expectLater(
      categories.create(' árbol '),
      throwsA(dataError(DataErrorKind.conflict)),
    );
    expect(await snapshot(await store.connection), beforeDuplicate);
    await categories.rename(
      accent.id,
      'árbol',
    ); // El propio nombre no colisiona.
    await categories.create('arbol');
    await categories.create('a  b');
    await categories.create('a b');
    await categories.create('é');
    await categories.create('e\u0301'); // No normalización Unicode implícita.
    final emojiName = List.filled(50, '🥑').join();
    await categories.create(emojiName);
    final beforeLongName = await snapshot(await store.connection);
    await expectLater(
      categories.create('${emojiName}x'),
      throwsA(dataError(DataErrorKind.validation)),
    );
    expect(await snapshot(await store.connection), beforeLongName);
    const literal = "x'); DROP TABLE foods; -- %_";
    final malicious = await categories.create(literal);
    final one = await foods.create(
      draft(
        name: literal,
        categoryId: malicious.id,
        expiration: CivilDate(2027, 5, 12),
      ),
    );
    final two = await foods.create(
      draft(name: literal, expiration: CivilDate(2027, 5, 10)),
    );
    final three = await foods.create(
      draft(name: literal, expiration: CivilDate(2027, 5, 10)),
    );
    expect((await foods.getById(one.id)).name, literal);
    expect((await foods.list()).map((r) => r.id), [two.id, three.id, one.id]);
    final beforeRenameConflict = await snapshot(await store.connection);
    await expectLater(
      categories.rename(malicious.id, 'ÁRBOL'),
      throwsA(dataError(DataErrorKind.conflict)),
    );
    expect(await snapshot(await store.connection), beforeRenameConflict);
    expect((await categories.getById(malicious.id)).name, literal);
  });

  testWidgets('inexistentes y rango máximo no escriben ni cambian revisión', (
    _,
  ) async {
    final original = await foods.create(draft());
    final before = await state();
    final beforeRows = await snapshot(await store.connection);
    await expectLater(
      foods.update(999999, draft()),
      throwsA(dataError(DataErrorKind.notFound)),
    );
    await expectLater(
      foods.delete(999999),
      throwsA(dataError(DataErrorKind.notFound)),
    );
    await expectLater(
      categories.rename(999999, 'Otro'),
      throwsA(dataError(DataErrorKind.notFound)),
    );
    await expectLater(
      categories.delete(999999),
      throwsA(dataError(DataErrorKind.notFound)),
    );
    await expectLater(
      foods.create(draft(categoryId: 999999)),
      throwsA(dataError(DataErrorKind.notFound)),
    );
    localNow = DateTime(9999, 12, 31, 9, 0, 0, 0, 1);
    await expectLater(
      foods.create(draft()),
      throwsA(dataError(DataErrorKind.validation)),
    );
    await expectLater(
      foods.update(original.id, draft()),
      throwsA(dataError(DataErrorKind.validation)),
    );
    expect(await state(), before);
    expect(await snapshot(await store.connection), beforeRows);
    expect(await foods.list(), hasLength(1));
    expect(
      (await foods.getById(original.id)).reminderFromDate,
      original.reminderFromDate,
    );
  });

  testWidgets('fallo SQLite inyectado revierte CRUD, FK y revisión juntos', (
    _,
  ) async {
    final category = await categories.create('Rollback');
    final record = await foods.create(draft(categoryId: category.id));
    final db = await store.connection;
    final beforeRows = await snapshot(db);
    final beforeState = await state();
    await db.execute(
      "CREATE TRIGGER f2_04_fail BEFORE UPDATE ON notification_state BEGIN SELECT RAISE(ABORT, 'f2_04_injected'); END",
    );
    for (final action in <Future<void> Function()>[
      () async {
        await foods.create(draft());
      },
      () async {
        await foods.update(record.id, draft(name: 'No guardado'));
      },
      () => foods.delete(record.id),
      () async {
        await categories.create('No guardada');
      },
      () async {
        await categories.rename(category.id, 'No renombrada');
      },
      () => categories.delete(category.id),
    ]) {
      await expectLater(action(), throwsA(dataError(DataErrorKind.storage)));
      expect(await snapshot(db), beforeRows);
      expect(await state(), beforeState);
      expect((await categories.getById(category.id)).name, 'Rollback');
    }
    await db.execute('DROP TRIGGER f2_04_fail');
    await foods.update(
      record.id,
      draft(name: 'Guardado', categoryId: category.id),
    );
    expect((await state())['revision'], (beforeState['revision']! as int) + 1);
  });

  testWidgets(
    'CHECK SQL restringe tipos, rangos, unidades, textos y estructura',
    (_) async {
      final record = await foods.create(draft());
      final db = await store.connection;
      for (final invalid in <Map<String, Object?>>[
        {'id': -1},
        {'name': null},
        {'quantity': null},
        {'unit': null},
        {'name_search': null},
        {'expiration_date': null},
        {'entry_date': null},
        {'notes': null},
        {'created_at': null},
        {'updated_at': null},
        {'reminder_from_date': null},
        {'quantity': 0},
        {'quantity': 1000000000},
        {'quantity': 1.5},
        {'quantity': 'texto'},
        {'unit': 'l'},
        {'category_id': 0},
        {'expiration_date': '0000-01-01'},
        {'expiration_date': '2027-13-01'},
        {'expiration_date': '2027-01-00'},
        {'expiration_date': '27-01-01'},
        {'entry_date': '2027-1-01'},
        {'reminder_from_date': '10000-01-01'},
        {'created_at': '2027-01-01T24:00:00.000Z'},
        {'updated_at': '2027-01-01T00:00:00Z'},
        {'name': ''},
        {'name': 'a\u0000b'},
        {'name_search': 'a\u0000b'},
        {'notes': 'a\u0000b'},
        {'name': List.filled(101, 'a').join()},
        {'notes': List.filled(501, '🥑').join()},
      ]) {
        await rejectSqlUnchanged(
          db,
          () => db.update(
            'foods',
            invalid,
            where: 'id = ?',
            whereArgs: [record.id],
          ),
        );
      }
      for (final invalid in <Map<String, Object?>>[
        {'id': 2},
        {'revision': null},
        {'dirty': null},
        {'generation': null},
        {'revision': -1},
        {'dirty': 2},
        {'generation': 1.5},
        {'next_local_date': '2027-05-10'},
        {'zone_id': 'Zona'},
        {'zone_id': 'Zo\u0000na', 'next_local_date': '2027-05-10'},
        {'last_error_code': 'co\u0000de'},
        {'last_error_code': List.filled(65, 'x').join()},
      ]) {
        await rejectSqlUnchanged(
          db,
          () => db.update('notification_state', invalid),
        );
      }
      final category = (await categories.list()).first;
      for (final invalid in <Map<String, Object?>>[
        {'id': -1},
        {'name': ''},
        {'name_key': ''},
        {'name': null},
        {'name_key': null},
        {'created_at': null},
        {'name': 'a\u0000b'},
        {'name_key': 'a\u0000b'},
        {'name': List.filled(51, '🥑').join()},
        {'created_at': '0000-01-01T00:00:00.000Z'},
      ]) {
        await rejectSqlUnchanged(
          db,
          () => db.update(
            'categories',
            invalid,
            where: 'id = ?',
            whereArgs: [category.id],
          ),
        );
      }
      await db.insert('notification_deliveries', {
        'local_date': '2027-05-10',
        'state': 'claimed',
        'inventory_revision': 1,
        'claimed_at_utc': '2027-05-10T13:00:00.123Z',
      });
      for (final invalid in <Map<String, Object?>>[
        {'local_date': '2027-00-01'},
        {'local_date': null},
        {'state': null},
        {'inventory_revision': null},
        {'claimed_at_utc': null},
        {'last_error_code': 'co\u0000de'},
        {'state': 'desconocido'},
        {'inventory_revision': -1},
        {'inventory_revision': 0.5},
        {'claimed_at_utc': '2027-05-10T13:00:00Z'},
        {'posted_at_utc': '2027-05-10T13:60:00.123Z'},
      ]) {
        await rejectSqlUnchanged(
          db,
          () => db.update('notification_deliveries', invalid),
        );
      }
      await rejectSqlUnchanged(
        db,
        () => db.insert('notification_deliveries', {
          'local_date': '2027-05-10',
          'state': 'claimed',
          'inventory_revision': 1,
          'claimed_at_utc': '2027-05-10T13:00:00.123Z',
        }),
      );
      // Los CHECK son estructurales; el mapeo Dart detecta fechas gregorianas imposibles.
      await db.update(
        'foods',
        {'expiration_date': '2027-02-31'},
        where: 'id = ?',
        whereArgs: [record.id],
      );
      await expectLater(
        foods.list(),
        throwsA(dataError(DataErrorKind.storage)),
      );
      expect(
        await db.query('foods'),
        hasLength(1),
      ); // Fallo de lectura, no inventario vacío.
    },
  );

  testWidgets('esquema v1 alterado se rechaza sin repararlo ni perder filas', (
    _,
  ) async {
    await foods.create(draft());
    final db = await store.connection;
    await db.execute('DROP INDEX foods_expiration_id');
    await store.close();
    store = newStore();
    await expectLater(
      store.connection,
      throwsA(dataError(DataErrorKind.schema)),
    );
    final raw = await databaseFactory.openDatabase(
      testPath,
      options: OpenDatabaseOptions(readOnly: true, singleInstance: false),
    );
    try {
      expect(await raw.query('foods'), hasLength(1));
      expect(await raw.getVersion(), 1);
      expect(
        await raw.rawQuery('SELECT name FROM sqlite_master WHERE name = ?', [
          'foods_expiration_id',
        ]),
        isEmpty,
      );
    } finally {
      await raw.close();
    }
  });

  testWidgets(
    'IDs nunca se reutilizan y referencias antiguas no mutan nuevos registros',
    (_) async {
      final categoryA = await categories.create('Categoría A');
      final foodA = await foods.create(
        draft(name: 'Alimento A', categoryId: categoryA.id),
      );
      await foods.delete(foodA.id);
      await categories.delete(categoryA.id);
      await store.close();
      store = newStore();
      categories = CategoryRepository(store);
      foods = FoodRepository(store);
      final categoryB = await categories.create('Categoría B');
      final foodB = await foods.create(
        draft(name: 'Alimento B', categoryId: categoryB.id),
      );
      expect(categoryB.id, greaterThan(categoryA.id));
      expect(foodB.id, greaterThan(foodA.id));
      final before = await snapshot(await store.connection);
      for (final staleAction in <Future<void> Function()>[
        () async {
          await foods.getById(foodA.id);
        },
        () async {
          await foods.update(foodA.id, draft(name: 'Obsoleto'));
        },
        () => foods.delete(foodA.id),
        () async {
          await categories.getById(categoryA.id);
        },
        () async {
          await categories.rename(categoryA.id, 'Obsoleta');
        },
        () => categories.delete(categoryA.id),
        () async {
          await foods.create(draft(categoryId: categoryA.id));
        },
        () async {
          await foods.update(foodB.id, draft(categoryId: categoryA.id));
        },
      ]) {
        await expectLater(
          staleAction(),
          throwsA(dataError(DataErrorKind.notFound)),
        );
        expect(await snapshot(await store.connection), before);
      }
      expect(foodFields(await foods.getById(foodB.id)), foodFields(foodB));
      expect((await categories.getById(categoryB.id)).name, categoryB.name);
    },
  );

  testWidgets(
    'coma y punto, todas las unidades y microsegundos sobreviven con precisión definida',
    (_) async {
      utcNow = DateTime.utc(2027, 5, 10, 13, 1, 2, 123, 456);
      final expectedTimestamp = DateTime.utc(2027, 5, 10, 13, 1, 2, 123);
      final created = <FoodRecord>[];
      for (final unit in QuantityUnit.values) {
        for (final text in ['0,5', '0.5']) {
          created.add(
            await foods.create(
              FoodDraft(
                name: 'Cantidad ${unit.symbol} $text',
                quantity: Quantity.parse(text, unit: unit),
                expirationDate: CivilDate(2028, 2, 29),
              ),
            ),
          );
        }
      }
      final db = await store.connection;
      for (final record in created) {
        expect(record.quantity.thousandths, 500);
        expect(record.createdAt, expectedTimestamp);
        expect(record.updatedAt, expectedTimestamp);
        expect(record.notes, '');
        expect(record.categoryId, isNull);
        final row = (await db.query(
          'foods',
          where: 'id = ?',
          whereArgs: [record.id],
        )).single;
        expect(row['quantity'], 500);
        expect(row['unit'], record.quantity.unit.symbol);
        expect(row['created_at'], '2027-05-10T13:01:02.123Z');
        expect(row['updated_at'], '2027-05-10T13:01:02.123Z');
        expect(row['category_id'], isNull);
      }
      final before = await snapshot(db);
      await store.close();
      store = newStore();
      foods = FoodRepository(store);
      expect(await snapshot(await store.connection), before);
      for (final record in created) {
        expect(foodFields(await foods.getById(record.id)), foodFields(record));
      }
    },
  );

  testWidgets(
    'NUL se rechaza en validación antes de escribir; NULL opcionales se conservan',
    (_) async {
      await store.connection;
      final before = await snapshot(await store.connection);
      for (final invalidAction in <Future<void> Function()>[
        () async {
          await categories.create('Nombre\u0000oculto');
        },
        () async {
          await foods.create(draft(name: 'Nombre\u0000oculto'));
        },
        () async {
          await foods.create(
            FoodDraft(
              name: 'Nombre',
              quantity: Quantity.parse('1', unit: QuantityUnit.unidad),
              expirationDate: CivilDate(2027, 5, 10),
              notes: 'Nota\u0000oculta',
            ),
          );
        },
      ]) {
        await expectLater(
          invalidAction(),
          throwsA(dataError(DataErrorKind.validation)),
        );
        expect(await snapshot(await store.connection), before);
      }
      final record = await foods.create(draft());
      expect((await foods.getById(record.id)).categoryId, isNull);
      final technical = await state();
      for (final column in [
        'next_local_date',
        'zone_id',
        'last_reconciled_revision',
        'last_error_code',
      ]) {
        expect(technical[column], isNull);
      }
    },
  );

  testWidgets(
    'dos conexiones concurrentes: unicidad y revisión igual a commits sin parciales',
    (_) async {
      final firstDb = await store.connection;
      final other = newStore();
      try {
        await other.connection;
        final otherCategories = CategoryRepository(other);
        final otherFoods = FoodRepository(other);
        Future<Object> attempt(
          CategoryRepository repository,
          String name,
        ) async {
          try {
            return await repository.create(name);
          } on DataError catch (error) {
            return error;
          }
        }

        final outcomes = await Future.wait([
          attempt(categories, '  CONCURRENTE  '),
          attempt(otherCategories, 'concurrente'),
        ]);
        expect(outcomes.whereType<DataError>(), hasLength(1));
        expect(
          outcomes.whereType<DataError>().single.kind,
          DataErrorKind.conflict,
          reason:
              'sqliteResultCode=${outcomes.whereType<DataError>().single.sqliteResultCode}',
        );
        expect(outcomes.where((value) => value is! DataError), hasLength(1));
        final catalog = await categories.list();
        expect(catalog, hasLength(8));
        final winner = catalog.singleWhere(
          (record) => record.name.toLowerCase() == 'concurrente',
        );
        expect((await state())['revision'], 1);
        final records = await Future.wait(
          List.generate(
            12,
            (index) => (index.isEven ? foods : otherFoods).create(
              draft(
                name: 'Concurrente $index',
                categoryId: winner.id,
                thousandths: index + 1,
              ),
            ),
          ),
        );
        expect(records.map((record) => record.id).toSet(), hasLength(12));
        final persisted = await foods.list();
        expect(persisted, hasLength(12));
        for (final record in records) {
          expect(
            foodFields(await otherFoods.getById(record.id)),
            foodFields(record),
          );
          expect(record.categoryId, winner.id);
        }
        expect((await state())['revision'], 13);
        expect((await state())['dirty'], 1);
        expect((await state())['generation'], 0);
        expect(await firstDb.query('notification_deliveries'), isEmpty);
        expect(await firstDb.rawQuery('PRAGMA foreign_key_check'), isEmpty);
      } finally {
        await other.close();
      }
    },
  );

  const extraObjects = {
    'trigger': "CREATE TRIGGER f2_04_unapproved BEFORE DELETE ON categories BEGIN DELETE FROM foods WHERE category_id = OLD.id; END",
    'index': 'CREATE INDEX f2_04_unapproved ON foods(name)',
    'table': 'CREATE TABLE f2_04_unapproved (value TEXT)',
    'view': 'CREATE VIEW f2_04_unapproved AS SELECT id FROM foods',
    'literal_prefix': 'CREATE TABLE sqliteXextra (value TEXT)',
  };
  for (final extra in extraObjects.entries) {
    testWidgets(
      'objeto extra ${extra.key} se rechaza sin ejecutar trigger ni perder datos',
      (_) async {
        final category = await categories.create('Conservar asociación');
        await foods.create(draft(categoryId: category.id));
        final db = await store.connection;
        final before = await snapshot(db);
        // Solo crear el trigger: nunca se elimina la categoría en este fixture.
        await db.execute(extra.value);
        final objectsBefore = await db.rawQuery(
          'SELECT type, name, sql FROM sqlite_master ORDER BY type, name',
        );
        await store.close();
        store = newStore();
        await expectLater(
          store.connection,
          throwsA(dataError(DataErrorKind.schema)),
        );
        final raw = await databaseFactory.openDatabase(
          testPath,
          options: OpenDatabaseOptions(readOnly: true, singleInstance: false),
        );
        try {
          expect(await snapshot(raw), before);
          expect(await raw.getVersion(), 1);
          expect(
            await raw.rawQuery(
              'SELECT type, name, sql FROM sqlite_master ORDER BY type, name',
            ),
            objectsBefore,
          );
          expect((await raw.query('foods')).single['category_id'], category.id);
        } finally {
          await raw.close();
        }
      },
    );
  }

  for (final version in [0, 2, 99]) {
    testWidgets(
      'versión desconocida $version conserva fixture y user_version',
      (_) async {
        final fixture = await databaseFactory.openDatabase(
          testPath,
          options: OpenDatabaseOptions(singleInstance: false),
        );
        await fixture.execute(
          'CREATE TABLE fixture_sentinel (value TEXT NOT NULL)',
        );
        await fixture.insert('fixture_sentinel', {'value': 'conservar'});
        await fixture.setVersion(version);
        await fixture.close();
        await expectLater(
          store.connection,
          throwsA(dataError(DataErrorKind.schema)),
        );
        expect(await File(testPath).exists(), isTrue);
        final raw = await databaseFactory.openDatabase(
          testPath,
          options: OpenDatabaseOptions(readOnly: true, singleInstance: false),
        );
        try {
          expect(await raw.getVersion(), version);
          expect(
            (await raw.query('fixture_sentinel')).single['value'],
            'conservar',
          );
          expect(
            await raw.rawQuery(
              'SELECT name FROM sqlite_master WHERE name = ?',
              ['foods'],
            ),
            isEmpty,
          );
        } finally {
          await raw.close();
        }
      },
    );
  }
}
