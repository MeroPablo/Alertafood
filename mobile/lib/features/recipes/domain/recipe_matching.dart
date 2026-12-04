import 'recipe_catalog.dart';

String _nameKey(String value) {
  var result = value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  const accents = {'á': 'a', 'é': 'e', 'í': 'i', 'ó': 'o', 'ú': 'u', 'ü': 'u'};
  for (final entry in accents.entries) {
    result = result.replaceAll(entry.key, entry.value);
  }
  return result;
}

/// Coincidencia exacta o alias explícito; nunca substring ni quitar calificadores.
RecipeIngredient? recognizeIngredient(String name) {
  final key = _nameKey(name);
  for (final ingredient in recipeIngredients) {
    if (_nameKey(ingredient.name) == key ||
        ingredient.aliases.any((alias) => _nameKey(alias) == key)) {
      return ingredient;
    }
  }
  return null;
}

String ingredientName(String id) =>
    recipeIngredients.firstWhere((ingredient) => ingredient.id == id).name;

final class ManualIngredients {
  ManualIngredients(Set<String> ids, List<String> unknown)
    : ids = Set.unmodifiable(ids),
      unknown = List.unmodifiable(unknown);
  final Set<String> ids;
  final List<String> unknown;
}

ManualIngredients parseManualIngredients(String text) {
  if (text.runes.length > 600) {
    throw const FormatException('Escribe como máximo 600 caracteres.');
  }
  final names = text
      .split(RegExp(r'[,;\n]'))
      .map((name) => name.trim())
      .where((name) => name.isNotEmpty)
      .toList();
  if (names.length > 30) {
    throw const FormatException(
      'Escribe como máximo 30 ingredientes separados.',
    );
  }
  final ids = <String>{};
  final unknown = <String>[];
  final seen = <String>{};
  for (final name in names) {
    if (name.runes.length > 50) {
      throw const FormatException(
        'Cada ingrediente admite hasta 50 caracteres.',
      );
    }
    if (!seen.add(_nameKey(name))) continue;
    final ingredient = recognizeIngredient(name);
    if (ingredient == null) {
      unknown.add(name);
    } else {
      ids.add(ingredient.id);
    }
  }
  return ManualIngredients(ids, unknown);
}

final class RecipeSuggestion {
  RecipeSuggestion(this.recipe, Set<String> available, Set<String> upcoming)
    : matched = List.unmodifiable(recipe.ingredients.where(available.contains)),
      missing = List.unmodifiable(
        recipe.ingredients.where((id) => !available.contains(id)),
      ),
      useSoon = List.unmodifiable(
        recipe.ingredients.where(
          (id) => available.contains(id) && upcoming.contains(id),
        ),
      );
  final LocalRecipe recipe;
  final List<String> matched;
  final List<String> missing;
  final List<String> useSoon;
  bool get complete => missing.isEmpty;
}

/// No evalúa cantidades ni seguridad. Prioriza completas, luego próximos y cobertura.
List<RecipeSuggestion> suggestRecipes({
  required Set<String> available,
  Set<String> upcoming = const {},
}) {
  final suggestions = localRecipes
      .map((recipe) => RecipeSuggestion(recipe, available, upcoming))
      .where((suggestion) => suggestion.matched.isNotEmpty)
      .toList();
  suggestions.sort((a, b) {
    if (a.complete != b.complete) return a.complete ? -1 : 1;
    var order = b.useSoon.length.compareTo(a.useSoon.length);
    if (order != 0) return order;
    order = (b.matched.length * a.recipe.ingredients.length).compareTo(
      a.matched.length * b.recipe.ingredients.length,
    );
    if (order != 0) return order;
    order = a.missing.length.compareTo(b.missing.length);
    return order != 0 ? order : a.recipe.id.compareTo(b.recipe.id);
  });
  return List.unmodifiable(suggestions);
}
