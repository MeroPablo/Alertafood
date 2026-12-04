import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/time/time_providers.dart';
import '../data/food_record.dart';
import 'food_providers.dart';
import 'inventory_query.dart';

final inventoryFiltersProvider =
    NotifierProvider<InventoryFilters, InventoryFilterState>(
      InventoryFilters.new,
    );

final class InventoryFilterState {
  const InventoryFilterState({
    this.query = '',
    this.category = const CategoryFilter.all(),
  });
  final String query;
  final CategoryFilter category;
}

/// Intencionadamente no autoDispose: conserva el borrador literal en el scope.
class InventoryFilters extends Notifier<InventoryFilterState> {
  @override
  InventoryFilterState build() {
    ref.listen(categoryCatalogProvider, (previous, next) {
      if (next.isLoading || next.hasError || next.asData == null) return;
      final selected = state.category;
      if (selected.kind == CategoryFilterKind.category &&
          !next.requireValue.any((category) => category.id == selected.id)) {
        state = InventoryFilterState(query: state.query);
      }
    });
    return const InventoryFilterState();
  }

  void search(String query) =>
      state = InventoryFilterState(query: query, category: state.category);
  void select(CategoryFilter category) =>
      state = InventoryFilterState(query: state.query, category: category);
  void clear() => state = const InventoryFilterState();
}

final filteredInventoryProvider = Provider<AsyncValue<List<FoodRecord>>>((ref) {
  final source = ref.watch(inventoryProvider);
  final filters = ref.watch(inventoryFiltersProvider);
  return source.whenData(
    (foods) => filterInventory(
      foods,
      query: filters.query,
      category: filters.category,
    ),
  );
});

final inventorySummaryProvider = Provider<AsyncValue<InventorySummary>>((ref) {
  final source = ref.watch(inventoryProvider);
  final today = ref.watch(todayProvider);
  return source.whenData((foods) => summarizeInventory(foods, today));
});
