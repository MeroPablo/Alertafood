import 'package:sqflite/sqflite.dart';

import '../../../core/database/alertafood_database.dart';
import '../../../core/database/data_error.dart';
import '../../../core/database/data_validation.dart';
import '../../../core/time/civil_date.dart';
import 'food_mapping.dart';
import 'food_record.dart';

/// Cada escritura devuelve datos solo tras commit. No programa notificaciones.
final class FoodRepository {
  const FoodRepository(this.database);
  final AlertaFoodDatabase database;

  Future<List<FoodRecord>> list() => AlertaFoodDatabase.protect(() async {
    final db = await database.connection;
    final rows = await db.query(
      'foods',
      orderBy: 'expiration_date ASC, id ASC',
    );
    return List.unmodifiable(rows.map(FoodMapping.fromRow));
  });

  Future<FoodRecord> getById(int id) => AlertaFoodDatabase.protect(() async {
    DataValidation.id(id);
    return _read(await database.connection, id);
  });

  Future<FoodRecord> create(FoodDraft draft) =>
      AlertaFoodDatabase.protect(() async {
        final values = FoodMapping.draftValues(draft);
        return database.write((txn) async {
          await _requireCategory(txn, draft.categoryId);
          final timestamp = DataValidation.utcTimestamp(database.utcNow());
          final now = database.localNow();
          final marker = DataValidation.reminderFrom(now);
          final id = await txn.insert('foods', {
            ...values,
            'entry_date': CivilDate.fromDateTime(now).toString(),
            'created_at': timestamp,
            'updated_at': timestamp,
            'reminder_from_date': marker.toString(),
          }, conflictAlgorithm: ConflictAlgorithm.abort);
          await AlertaFoodDatabase.markDirty(txn);
          return _read(txn, id);
        });
      });

  Future<FoodRecord> update(int id, FoodDraft draft) =>
      AlertaFoodDatabase.protect(() async {
        DataValidation.id(id);
        final values = FoodMapping.draftValues(draft);
        return database.write((txn) async {
          await _read(txn, id);
          await _requireCategory(txn, draft.categoryId);
          final timestamp = DataValidation.utcTimestamp(database.utcNow());
          final marker = DataValidation.reminderFrom(database.localNow());
          final count = await txn.update(
            'foods',
            {
              ...values,
              'updated_at': timestamp,
              'reminder_from_date': marker.toString(),
            },
            where: 'id = ?',
            whereArgs: [id],
            conflictAlgorithm: ConflictAlgorithm.abort,
          );
          if (count != 1) _missing();
          await AlertaFoodDatabase.markDirty(txn);
          return _read(txn, id);
        });
      });

  Future<void> delete(int id) => AlertaFoodDatabase.protect(() async {
    DataValidation.id(id);
    await database.write((txn) async {
      if (await txn.delete('foods', where: 'id = ?', whereArgs: [id]) != 1) {
        _missing();
      }
      await AlertaFoodDatabase.markDirty(txn);
    });
  });

  static Future<FoodRecord> _read(DatabaseExecutor db, int id) async {
    final rows = await db.query(
      'foods',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) _missing();
    return FoodMapping.fromRow(rows.single);
  }

  static Future<void> _requireCategory(DatabaseExecutor db, int? id) async {
    if (id == null) return;
    final rows = await db.query(
      'categories',
      columns: ['id'],
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw const DataError(
        DataErrorKind.notFound,
        'La categoría seleccionada ya no existe.',
      );
    }
  }

  static Never _missing() => throw const DataError(
    DataErrorKind.notFound,
    'El alimento ya no existe. No se ha recreado.',
  );
}
