import '../../../core/database/data_error.dart';
import '../../../core/database/data_validation.dart';
import '../../../core/time/civil_date.dart';
import '../domain/quantity.dart';
import 'food_record.dart';

/// Mapeo puro, sin acceso a SQLite ni dependencias de widgets.
abstract final class FoodMapping {
  static Map<String, Object?> draftValues(FoodDraft draft) {
    final name = DataValidation.name(draft.name, category: false);
    if (draft.categoryId case final id?) DataValidation.id(id);
    return {
      'name': name,
      'name_search': DataValidation.key(name),
      'category_id': draft.categoryId,
      'quantity': draft.quantity.thousandths,
      'unit': draft.quantity.unit.symbol,
      'expiration_date': draft.expirationDate.toString(),
      'notes': DataValidation.notes(draft.notes),
    };
  }

  static FoodRecord fromRow(Map<String, Object?> row) => DataValidation.stored(
    () {
      final name = row['name'] as String;
      if (DataValidation.name(name, category: false) != name ||
          DataValidation.key(name) != row['name_search']) {
        throw const DataError(
          DataErrorKind.storage,
          'El nombre almacenado no es válido.',
        );
      }
      final id = row['id'] as int;
      DataValidation.id(id);
      final categoryId = row['category_id'] as int?;
      if (categoryId != null) DataValidation.id(categoryId);
      return FoodRecord(
        id: id,
        name: name,
        categoryId: categoryId,
        quantity: Quantity.fromThousandths(
          row['quantity'] as int,
          unit: QuantityUnit.parse(row['unit'] as String),
        ),
        expirationDate: CivilDate.parse(row['expiration_date'] as String),
        entryDate: CivilDate.parse(row['entry_date'] as String),
        notes: DataValidation.notes(row['notes'] as String),
        createdAt: DataValidation.parseTimestamp(row['created_at'] as String),
        updatedAt: DataValidation.parseTimestamp(row['updated_at'] as String),
        reminderFromDate: CivilDate.parse(row['reminder_from_date'] as String),
      );
    },
  );
}
