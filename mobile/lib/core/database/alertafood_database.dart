import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'data_error.dart';
import 'data_validation.dart';
import 'schema_v1.dart';
import 'write_coordinator.dart';

/// No se abre implícitamente al importar ni se conecta a widgets.
final class AlertaFoodDatabase {
  AlertaFoodDatabase({
    DatabaseFactory? factory,
    this.path,
    DateTime Function()? utcNow,
    DateTime Function()? localNow,
  }) : factory = factory ?? databaseFactory,
       utcNow = utcNow ?? (() => DateTime.now().toUtc()),
       localNow = localNow ?? DateTime.now;

  static const filename = 'alertafood.db';
  static const busyTimeoutMilliseconds = 5000;
  static const _writes = WriteCoordinator();
  final DatabaseFactory factory;
  final String? path;
  final DateTime Function() utcNow;
  final DateTime Function() localNow;
  Database? _database;
  Future<Database>? _opening;

  Future<Database> get connection async {
    if (_database case final db? when db.isOpen) return db;
    return _opening ??= _open().whenComplete(() {
      _opening = null;
    });
  }

  /// Serializa solo escrituras de este isolate antes de entrar en SQLite.
  /// El callback debe usar txn y nunca invocar otro write anidado.
  Future<T> write<T>(Future<T> Function(Transaction txn) action) =>
      protect(() async {
        final db = await connection;
        final key = p.normalize(p.absolute(db.path));
        return _writes.runKeyed(key, () => db.transaction(action));
      });

  Future<Database> _open() => protect(() async {
    final resolved = path ?? p.join(await factory.getDatabasesPath(), filename);
    final db = await factory.openDatabase(
      resolved,
      options: OpenDatabaseOptions(
        version: SchemaV1.version,
        singleInstance: false,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
          await db.execute('PRAGMA busy_timeout = 5000');
          if (Sqflite.firstIntValue(await db.rawQuery('PRAGMA foreign_keys')) !=
              1) {
            throw const DataError(
              DataErrorKind.storage,
              'No se pudo activar la integridad de relaciones.',
            );
          }
        },
        onCreate: (db, version) async {
          final existing = await _userSchemaObjects(db);
          if (existing.isNotEmpty || version != SchemaV1.version) {
            throw const DataError(
              DataErrorKind.schema,
              'La base existente no tiene una versión compatible; se conserva sin reinicializar.',
            );
          }
          await SchemaV1.create(db, DataValidation.utcTimestamp(utcNow()));
        },
        onUpgrade: (db, oldVersion, newVersion) async => _unsupported(),
        onDowngrade: (db, oldVersion, newVersion) async => _unsupported(),
        onOpen: _verifySchema,
      ),
    );
    _database = db;
    return db;
  });

  static Never _unsupported() => throw const DataError(
    DataErrorKind.schema,
    'La versión de la base de datos no está soportada. Los datos se conservan; se requiere una migración aprobada.',
  );

  static String _normalizedSql(String sql) =>
      sql.trim().replaceAll(RegExp(r'\s+'), ' ');

  /// Android puede crear esta tabla antes de los callbacks de sqflite.
  /// No se crea, corrige ni modifica aquí; solo se admite su forma conocida.
  static Future<List<Map<String, Object?>>> _userSchemaObjects(
    Database db,
  ) async {
    // GLOB trata '_' como literal: no excluye objetos como sqliteXextra.
    final objects = await db.rawQuery(
      'SELECT type, name, sql FROM sqlite_master WHERE name NOT GLOB ?',
      ['sqlite_*'],
    );
    final metadata = objects
        .where((row) => row['name'] == 'android_metadata')
        .toList();
    if (metadata.isNotEmpty) {
      final validObject =
          metadata.length == 1 &&
          metadata.single['type'] == 'table' &&
          metadata.single['sql'] is String &&
          _normalizedSql(metadata.single['sql']! as String) ==
              'CREATE TABLE android_metadata (locale TEXT)';
      final columns = validObject
          ? await db.rawQuery('PRAGMA table_info(android_metadata)')
          : const <Map<String, Object?>>[];
      final validColumns =
          columns.length == 1 &&
          columns.single['cid'] == 0 &&
          columns.single['name'] == 'locale' &&
          columns.single['type'] == 'TEXT' &&
          columns.single['notnull'] == 0 &&
          columns.single['dflt_value'] == null &&
          columns.single['pk'] == 0;
      if (!validObject || !validColumns) {
        throw const DataError(
          DataErrorKind.schema,
          'Los metadatos de Android no tienen la estructura admitida. Los datos se conservan.',
        );
      }
    }
    // No se excluye ningún otro android_*, ni índices/triggers asociados.
    return objects.where((row) => row['name'] != 'android_metadata').toList();
  }

  static Future<void> _verifySchema(Database db) async {
    final expected = {...SchemaV1.tables, ...SchemaV1.indexes};
    final objects = await _userSchemaObjects(db);
    if (objects.length != expected.length) {
      throw const DataError(
        DataErrorKind.schema,
        'El conjunto de objetos del esquema no está aprobado. Los datos se conservan.',
      );
    }
    for (final entry in expected.entries) {
      final rows = objects.where((row) => row['name'] == entry.key).toList();
      if (rows.length != 1 ||
          rows.single['type'] !=
              (SchemaV1.tables.containsKey(entry.key) ? 'table' : 'index') ||
          rows.single['sql'] is! String ||
          _normalizedSql(rows.single['sql']! as String) !=
              _normalizedSql(entry.value)) {
        throw const DataError(
          DataErrorKind.schema,
          'El esquema no coincide con la versión soportada. No se modificaron los datos.',
        );
      }
    }
    final state = await db.query('notification_state', columns: ['id']);
    if (state.length != 1 || state.single['id'] != 1) {
      throw const DataError(
        DataErrorKind.schema,
        'Falta el estado técnico requerido. No se recreará automáticamente.',
      );
    }
    if ((await db.rawQuery('PRAGMA foreign_key_check')).isNotEmpty) {
      throw const DataError(
        DataErrorKind.schema,
        'La base contiene relaciones inválidas; se requiere revisión sin borrar los datos.',
      );
    }
  }

  Future<void> close() async {
    final opening = _opening;
    if (opening != null) await opening;
    final db = _database;
    if (db != null) await protect(db.close);
    _database = null;
  }

  /// Traduce fallos sin exponer mensajes del plugin ni devolver éxitos ficticios.
  static Future<T> protect<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on DataError {
      rethrow;
    } on DatabaseException catch (error) {
      if (error.isUniqueConstraintError()) {
        throw DataError(
          DataErrorKind.conflict,
          'Ya existe una categoría con ese nombre.',
          sqliteResultCode: error.getResultCode(),
        );
      }
      throw DataError(
        DataErrorKind.storage,
        'No se pudo acceder al almacenamiento. Los cambios no confirmados no se guardaron.',
        sqliteResultCode: error.getResultCode(),
      );
    } on FormatException {
      throw const DataError(
        DataErrorKind.storage,
        'Los datos almacenados no tienen un formato válido.',
      );
    } on TypeError {
      throw const DataError(
        DataErrorKind.storage,
        'Los datos almacenados no tienen el tipo esperado.',
      );
    } on RangeError {
      throw const DataError(
        DataErrorKind.storage,
        'Los datos almacenados están fuera del rango permitido.',
      );
    } on Exception {
      throw const DataError(
        DataErrorKind.storage,
        'No se pudo acceder al almacenamiento. No se confirmó la operación.',
      );
    }
  }

  static Future<void> markDirty(Transaction txn) async {
    final count = await txn.rawUpdate(
      'UPDATE notification_state SET revision = revision + 1, dirty = ? WHERE id = ?',
      [1, 1],
    );
    if (count != 1) {
      throw const DataError(
        DataErrorKind.schema,
        'Falta el estado técnico; se canceló el cambio completo.',
      );
    }
  }
}
