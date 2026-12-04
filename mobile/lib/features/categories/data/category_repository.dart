import 'package:sqflite/sqflite.dart';

import '../../../core/database/alertafood_database.dart';
import '../../../core/database/data_error.dart';
import '../../../core/database/data_validation.dart';
import 'category_mapping.dart';
import 'category_record.dart';

final class CategoryRepository {
  const CategoryRepository(this.database);
  final AlertaFoodDatabase database;

  Future<List<CategoryRecord>> list() => AlertaFoodDatabase.protect(() async {
    final db = await database.connection;
    return List.unmodifiable(
      (await db.query(
        'categories',
        orderBy: 'name_key ASC, id ASC',
      )).map(CategoryMapping.fromRow),
    );
  });

  Future<CategoryRecord> getById(int id) =>
      AlertaFoodDatabase.protect(() async {
        DataValidation.id(id);
        return _read(await database.connection, id);
      });

  Future<CategoryRecord> create(String name) =>
      AlertaFoodDatabase.protect(() async {
        final values = CategoryMapping.nameValues(name);
        return database.write((txn) async {
          final id = await txn.insert('categories', {
            ...values,
            'created_at': DataValidation.utcTimestamp(database.utcNow()),
          }, conflictAlgorithm: ConflictAlgorithm.abort);
          await AlertaFoodDatabase.markDirty(txn);
          return _read(txn, id);
        });
      });

  Future<CategoryRecord> rename(int id, String name) =>
      AlertaFoodDatabase.protect(() async {
        DataValidation.id(id);
        final values = CategoryMapping.nameValues(name);
        return database.write((txn) async {
          if (await txn.update(
                'categories',
                values,
                where: 'id = ?',
                whereArgs: [id],
                conflictAlgorithm: ConflictAlgorithm.abort,
              ) !=
              1) {
            _missing();
          }
          await AlertaFoodDatabase.markDirty(txn);
          return _read(txn, id);
        });
      });

  /// FK SET NULL conserva alimentos y no toca sus marcadores ni timestamps.
  Future<void> delete(int id) => AlertaFoodDatabase.protect(() async {
    DataValidation.id(id);
    await database.write((txn) async {
      if (await txn.delete('categories', where: 'id = ?', whereArgs: [id]) !=
          1) {
        _missing();
      }
      await AlertaFoodDatabase.markDirty(txn);
    });
  });

  static Future<CategoryRecord> _read(DatabaseExecutor db, int id) async {
    final rows = await db.query(
      'categories',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) _missing();
    return CategoryMapping.fromRow(rows.single);
  }

  static Never _missing() => throw const DataError(
    DataErrorKind.notFound,
    'La categoría ya no existe. No se ha recreado.',
  );
}
