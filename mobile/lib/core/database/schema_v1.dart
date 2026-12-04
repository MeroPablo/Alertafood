import 'package:sqflite/sqflite.dart';

/// Única versión soportada. Futuras migraciones requieren revisión y fixtures.
abstract final class SchemaV1 {
  static const version = 1;
  static const seeds = [
    'Frutas',
    'Verduras',
    'Lácteos',
    'Carnes',
    'Cereales',
    'Bebidas',
    'Otros',
  ];

  static String _integer(String column, String range) =>
      "typeof($column) = 'integer' AND $range";
  static String _text(String column, int min, int max) =>
      "typeof($column) = 'text' AND length($column) BETWEEN $min AND $max AND instr($column, char(0)) = 0";
  static String _date(String c) =>
      "typeof($c) = 'text' AND length($c) = 10 AND "
      "$c GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]' AND "
      "substr($c, 1, 4) BETWEEN '0001' AND '9999' AND "
      "substr($c, 6, 2) BETWEEN '01' AND '12' AND "
      "substr($c, 9, 2) BETWEEN '01' AND '31'";
  static String _instant(String c) =>
      "typeof($c) = 'text' AND length($c) = 24 AND "
      "$c GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9].[0-9][0-9][0-9]Z' AND "
      "substr($c, 1, 4) BETWEEN '0001' AND '9999' AND "
      "substr($c, 6, 2) BETWEEN '01' AND '12' AND "
      "substr($c, 9, 2) BETWEEN '01' AND '31' AND "
      "substr($c, 12, 2) BETWEEN '00' AND '23' AND "
      "substr($c, 15, 2) BETWEEN '00' AND '59' AND "
      "substr($c, 18, 2) BETWEEN '00' AND '59'";

  // Solo identificadores constantes del esquema se interpolan aquí, nunca datos.
  static Map<String, String> get tables => {
    'categories':
        '''CREATE TABLE categories (
      id INTEGER PRIMARY KEY AUTOINCREMENT CHECK (${_integer('id', 'id > 0')}),
      name TEXT NOT NULL CHECK (${_text('name', 1, 50)}),
      name_key TEXT NOT NULL COLLATE BINARY CHECK (${_text('name_key', 1, 100)}),
      created_at TEXT NOT NULL CHECK (${_instant('created_at')})
    )''',
    'foods':
        '''CREATE TABLE foods (
      id INTEGER PRIMARY KEY AUTOINCREMENT CHECK (${_integer('id', 'id > 0')}),
      name TEXT NOT NULL CHECK (${_text('name', 1, 100)}),
      name_search TEXT NOT NULL CHECK (${_text('name_search', 1, 200)}),
      category_id INTEGER CHECK (category_id IS NULL OR (${_integer('category_id', 'category_id > 0')})),
      quantity INTEGER NOT NULL CHECK (${_integer('quantity', 'quantity BETWEEN 1 AND 999999999')}),
      unit TEXT NOT NULL CHECK (typeof(unit) = 'text' AND unit IN ('unidad', 'g', 'kg', 'ml', 'L')),
      expiration_date TEXT NOT NULL CHECK (${_date('expiration_date')}),
      entry_date TEXT NOT NULL CHECK (${_date('entry_date')}),
      notes TEXT NOT NULL DEFAULT '' CHECK (${_text('notes', 0, 500)}),
      created_at TEXT NOT NULL CHECK (${_instant('created_at')}),
      updated_at TEXT NOT NULL CHECK (${_instant('updated_at')}),
      reminder_from_date TEXT NOT NULL CHECK (${_date('reminder_from_date')}),
      FOREIGN KEY (category_id) REFERENCES categories(id) ON DELETE SET NULL ON UPDATE RESTRICT
    )''',
    'notification_state':
        '''CREATE TABLE notification_state (
      id INTEGER PRIMARY KEY CHECK (${_integer('id', 'id = 1')}),
      revision INTEGER NOT NULL CHECK (${_integer('revision', 'revision >= 0')}),
      dirty INTEGER NOT NULL CHECK (${_integer('dirty', 'dirty IN (0, 1)')}),
      generation INTEGER NOT NULL CHECK (${_integer('generation', 'generation >= 0')}),
      next_local_date TEXT CHECK (next_local_date IS NULL OR (${_date('next_local_date')})),
      zone_id TEXT CHECK (zone_id IS NULL OR (${_text('zone_id', 1, 128)})),
      last_reconciled_revision INTEGER CHECK (last_reconciled_revision IS NULL OR (${_integer('last_reconciled_revision', 'last_reconciled_revision >= 0')})),
      last_error_code TEXT CHECK (last_error_code IS NULL OR (${_text('last_error_code', 1, 64)})),
      CHECK ((next_local_date IS NULL) = (zone_id IS NULL))
    )''',
    'notification_deliveries':
        '''CREATE TABLE notification_deliveries (
      local_date TEXT NOT NULL PRIMARY KEY CHECK (${_date('local_date')}),
      state TEXT NOT NULL CHECK (typeof(state) = 'text' AND state IN ('claimed', 'posted', 'uncertain')),
      inventory_revision INTEGER NOT NULL CHECK (${_integer('inventory_revision', 'inventory_revision >= 0')}),
      claimed_at_utc TEXT NOT NULL CHECK (${_instant('claimed_at_utc')}),
      posted_at_utc TEXT CHECK (posted_at_utc IS NULL OR (${_instant('posted_at_utc')})),
      last_error_code TEXT CHECK (last_error_code IS NULL OR (${_text('last_error_code', 1, 64)}))
    )''',
  };

  static const indexes = {
    'categories_name_key':
        'CREATE UNIQUE INDEX categories_name_key ON categories(name_key)',
    'foods_expiration_id':
        'CREATE INDEX foods_expiration_id ON foods(expiration_date, id)',
    'foods_category_expiration_id': 'CREATE INDEX foods_category_expiration_id ON foods(category_id, expiration_date, id)',
  };

  /// sqflite ejecuta onCreate dentro de su transacción de versión.
  static Future<void> create(DatabaseExecutor db, String timestamp) async {
    for (final statement in tables.values) {
      await db.execute(statement);
    }
    for (final statement in indexes.values) {
      await db.execute(statement);
    }
    for (final name in seeds) {
      await db.insert('categories', {
        'name': name,
        'name_key': name.toLowerCase(),
        'created_at': timestamp,
      }, conflictAlgorithm: ConflictAlgorithm.abort);
    }
    await db.insert('notification_state', {
      'id': 1,
      'revision': 0,
      'dirty': 0,
      'generation': 0,
    }, conflictAlgorithm: ConflictAlgorithm.abort);
  }
}
