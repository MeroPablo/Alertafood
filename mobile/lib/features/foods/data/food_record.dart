import '../../../core/time/civil_date.dart';
import '../domain/quantity.dart';

/// Entrada inmutable; la validación reutilizable reside fuera del DTO.
final class FoodDraft {
  const FoodDraft({
    required this.name,
    required this.quantity,
    required this.expirationDate,
    this.categoryId,
    this.notes = '',
  });

  final String name;
  final Quantity quantity;
  final CivilDate expirationDate;
  final int? categoryId;
  final String notes;
}

final class FoodRecord {
  const FoodRecord({
    required this.id,
    required this.name,
    required this.quantity,
    required this.expirationDate,
    required this.entryDate,
    required this.notes,
    required this.createdAt,
    required this.updatedAt,
    required this.reminderFromDate,
    this.categoryId,
  });

  final int id;
  final String name;
  final Quantity quantity;
  final CivilDate expirationDate;
  final CivilDate entryDate;
  final String notes;
  final DateTime createdAt;
  final DateTime updatedAt;
  final CivilDate reminderFromDate;
  final int? categoryId;
}
