import '../../../core/database/data_error.dart';
import '../../../core/database/data_validation.dart';
import 'category_record.dart';

abstract final class CategoryMapping {
  static Map<String, Object?> nameValues(String value) {
    final name = DataValidation.name(value, category: true);
    return {'name': name, 'name_key': DataValidation.key(name)};
  }

  static CategoryRecord fromRow(Map<String, Object?> row) =>
      DataValidation.stored(() {
        final name = row['name'] as String;
        if (DataValidation.name(name, category: true) != name ||
            DataValidation.key(name) != row['name_key']) {
          throw const DataError(
            DataErrorKind.storage,
            'El nombre de categoría almacenado no es válido.',
          );
        }
        final id = row['id'] as int;
        DataValidation.id(id);
        return CategoryRecord(
          id: id,
          name: name,
          createdAt: DataValidation.parseTimestamp(row['created_at'] as String),
        );
      });
}
