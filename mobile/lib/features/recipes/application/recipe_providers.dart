import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/time/civil_date.dart';
import '../../../core/time/time_providers.dart';
import '../../foods/application/food_providers.dart';
import '../../foods/data/food_record.dart';
import '../../foods/domain/expiration_policy.dart';
import '../domain/recipe_matching.dart';

final class RecipeInventoryEntry {
  const RecipeInventoryEntry(this.food, this.ingredientId, this.expiration);
  final FoodRecord food;
  final String ingredientId;
  final ExpirationAssessment expiration;
}

final class RecipeInventory {
  RecipeInventory(
    List<RecipeInventoryEntry> entries,
    this.expired,
    this.unknown,
  ) : entries = List.unmodifiable(entries);
  final List<RecipeInventoryEntry> entries;
  final int expired;
  final int unknown;
}

RecipeInventory prepareRecipeInventory(
  List<FoodRecord> foods,
  CivilDate today,
) {
  final entries = <RecipeInventoryEntry>[];
  var expired = 0;
  var unknown = 0;
  for (final food in foods) {
    final assessment = const ExpirationPolicy().evaluate(
      expirationDate: food.expirationDate,
      today: today,
    );
    if (assessment.status == ExpirationStatus.caducado) {
      expired++;
      continue;
    }
    final ingredient = recognizeIngredient(food.name);
    if (ingredient == null) {
      unknown++;
    } else {
      entries.add(RecipeInventoryEntry(food, ingredient.id, assessment));
    }
  }
  entries.sort((a, b) {
    final order = a.food.expirationDate.compareTo(b.food.expirationDate);
    return order != 0 ? order : a.food.id.compareTo(b.food.id);
  });
  return RecipeInventory(entries, expired, unknown);
}

final recipeInventoryProvider = Provider<AsyncValue<RecipeInventory>>((ref) {
  final today = ref.watch(todayProvider);
  return ref
      .watch(inventoryProvider)
      .whenData((foods) => prepareRecipeInventory(foods, today));
});
