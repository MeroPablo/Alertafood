import '../../../core/time/civil_date.dart';
import '../data/food_record.dart';
import '../domain/expiration_policy.dart';

enum CategoryFilterKind { all, uncategorized, category }

final class CategoryFilter {
  const CategoryFilter.all() : kind = CategoryFilterKind.all, id = null;
  const CategoryFilter.uncategorized()
    : kind = CategoryFilterKind.uncategorized,
      id = null;
  const CategoryFilter.category(int categoryId)
    : assert(categoryId > 0),
      kind = CategoryFilterKind.category,
      id = categoryId;

  final CategoryFilterKind kind;
  final int? id;

  bool matches(int? categoryId) => switch (kind) {
    CategoryFilterKind.all => true,
    CategoryFilterKind.uncategorized => categoryId == null,
    CategoryFilterKind.category => categoryId == id,
  };

  @override
  bool operator ==(Object other) =>
      other is CategoryFilter && other.kind == kind && other.id == id;
  @override
  int get hashCode => Object.hash(kind, id);
}

/// Opera sobre la lectura existente: sin SQL, comodines ni normalización extra.
/// Copia antes de ordenar; ni la lista original ni sus registros se modifican.
List<FoodRecord> filterInventory(
  Iterable<FoodRecord> foods, {
  String query = '',
  CategoryFilter category = const CategoryFilter.all(),
}) {
  final name = query.trim().toLowerCase();
  final result = foods
      .where(
        (food) =>
            food.name.toLowerCase().contains(name) &&
            category.matches(food.categoryId),
      )
      .toList();
  result.sort((a, b) {
    final date = a.expirationDate.compareTo(b.expirationDate);
    return date == 0 ? a.id.compareTo(b.id) : date;
  });
  return List.unmodifiable(result);
}

final class InventorySummary {
  const InventorySummary({
    required this.total,
    required this.expired,
    required this.upcoming,
    required this.current,
  });
  final int total;
  final int expired;
  final int upcoming;
  final int current;
}

InventorySummary summarizeInventory(
  Iterable<FoodRecord> foods,
  CivilDate today,
) {
  var total = 0;
  var expired = 0;
  var upcoming = 0;
  var current = 0;
  for (final food in foods) {
    total++;
    switch (const ExpirationPolicy()
        .evaluate(expirationDate: food.expirationDate, today: today)
        .status) {
      case ExpirationStatus.caducado:
        expired++;
      case ExpirationStatus.proximo:
        upcoming++;
      case ExpirationStatus.vigente:
        current++;
    }
  }
  return InventorySummary(
    total: total,
    expired: expired,
    upcoming: upcoming,
    current: current,
  );
}
