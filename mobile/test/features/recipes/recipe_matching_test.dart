import 'package:alertafood/core/time/civil_date.dart';
import 'package:alertafood/features/recipes/application/recipe_providers.dart';
import 'package:alertafood/features/recipes/domain/recipe_catalog.dart';
import 'package:alertafood/features/recipes/domain/recipe_matching.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../food_test_support.dart';

void main() {
  test('Catálogo íntegro de ocho recetas, ingredientes únicos y pasos', () {
    final ids = recipeIngredients.map((ingredient) => ingredient.id).toSet();
    expect(ids.length, recipeIngredients.length);
    expect(localRecipes.length, 8);
    expect(localRecipes.map((recipe) => recipe.id).toSet().length, 8);
    for (final recipe in localRecipes) {
      expect(recipe.ingredients, isNotEmpty);
      expect(recipe.ingredients.toSet().length, recipe.ingredients.length);
      expect(recipe.ingredients.every(ids.contains), isTrue);
      expect(recipe.steps, isNotEmpty);
    }
  });

  test('Nombres y alias explícitos normalizan caso, espacios y acentos', () {
    expect(recognizeIngredient('  TÓMATES  ')?.id, 'tomate');
    expect(recognizeIngredient('PATATAS')?.id, 'papa');
    expect(
      recognizeIngredient('  frijoles   cocidos ')?.id,
      'frijoles_cocidos',
    );
    expect(recognizeIngredient('ALUBIAS COCIDAS')?.id, 'frijoles_cocidos');
  });

  test('No reconoce substrings, alimentos distintos ni calificadores', () {
    for (final name in [
      'salsa de tomate',
      'huevo de chocolate',
      'frijoles',
      'queso sin lactosa',
      'arroz integral',
      'tengo arroz',
      '',
    ]) {
      expect(recognizeIngredient(name), isNull, reason: name);
    }
  });

  test('Texto separado por comas, punto y coma o líneas; deduplicado', () {
    final parsed = parseManualIngredients(
      'Tomates, huevo; HUEVOS\npatatas,, tomate',
    );
    expect(parsed.ids, {'tomate', 'huevo', 'papa'});
    expect(parsed.unknown, isEmpty);
    expect(() => parsed.ids.add('arroz'), throwsUnsupportedError);
  });

  test('Desconocidos explícitos sin inventar sustituciones', () {
    final parsed = parseManualIngredients(
      'chocolate, CHOCOLATE, tomate, frijoles',
    );
    expect(parsed.ids, {'tomate'});
    expect(parsed.unknown, ['chocolate', 'frijoles']);
    expect(parseManualIngredients(' ,;\n ').ids, isEmpty);
  });

  test('Límites de entrada sin truncar ni aceptar nombres excesivos', () {
    expect(() => parseManualIngredients('a' * 601), throwsFormatException);
    expect(() => parseManualIngredients('a' * 51), throwsFormatException);
    expect(
      () => parseManualIngredients(List.filled(31, 'huevo').join(',')),
      throwsFormatException,
    );
    expect(parseManualIngredients('😀' * 50).unknown.single.runes.length, 50);
  });

  test('Sin ingredientes no sugiere y no ofrece todo el recetario', () {
    expect(suggestRecipes(available: {}), isEmpty);
    expect(suggestRecipes(available: {'inexistente'}), isEmpty);
  });

  test('Coincidencias completas e incompletas explican faltantes exactos', () {
    final results = suggestRecipes(available: {'tomate', 'huevo', 'aceite'});
    final eggs = results.firstWhere(
      (result) => result.recipe.id == 'huevo_tomate',
    );
    expect(eggs.complete, isTrue);
    expect(eggs.missing, isEmpty);
    final rice = results.firstWhere(
      (result) => result.recipe.id == 'arroz_tomate',
    );
    expect(rice.complete, isFalse);
    expect(rice.missing, ['arroz', 'cebolla', 'agua']);
    expect(results.first.complete, isTrue);
    expect(() => rice.missing.add('pan'), throwsUnsupportedError);
  });

  test('Completas primero incluso si las incompletas aprovechan próximos', () {
    final results = suggestRecipes(
      available: {'pan', 'queso', 'tomate', 'huevo'},
      upcoming: {'huevo'},
    );
    expect(results.first.recipe.id, 'tostada');
    expect(results.first.complete, isTrue);
  });

  test('Dentro del grupo prioriza próximos distintos y después cobertura', () {
    final results = suggestRecipes(
      available: {'pan', 'queso', 'tomate', 'pepino'},
      upcoming: {'pepino'},
    );
    expect(results.first.recipe.id, 'ensalada');
    expect(results.first.useSoon, ['pepino']);
    final partial = suggestRecipes(available: {'huevo', 'papa'});
    expect(partial.first.recipe.id, 'tortilla_papa');
    expect(
      suggestRecipes(
        available: {'tomate'},
        upcoming: {'huevo'},
      ).every((result) => result.useSoon.isEmpty),
      isTrue,
    );
  });

  test('Orden estable e ingredientes disponibles no se modifican', () {
    final ids = {'tomate', 'arroz'};
    final first = suggestRecipes(available: ids)
        .map((value) => value.recipe.id)
        .toList();
    expect(
      suggestRecipes(available: ids).map((value) => value.recipe.id),
      first,
    );
    expect(ids, {'tomate', 'arroz'});
  });

  test('Inventario excluye caducados, conserva hoy y límites 0 a 3', () {
    final today = CivilDate(2027, 5, 10);
    final inventory = prepareRecipeInventory([
      foodRecord(id: 1, name: 'huevo', expiration: today.addDays(-1)),
      foodRecord(id: 2, name: 'tomate', expiration: today),
      foodRecord(id: 3, name: 'papa', expiration: today.addDays(3)),
      foodRecord(id: 4, name: 'arroz', expiration: today.addDays(4)),
      foodRecord(id: 5, name: 'salsa de tomate', expiration: today),
    ], today);
    expect(inventory.expired, 1);
    expect(inventory.unknown, 1);
    expect(inventory.entries.map((entry) => entry.food.id), [2, 3, 4]);
    expect(inventory.entries.map((entry) => entry.expiration.daysRemaining), [
      0,
      3,
      4,
    ]);
  });

  test('Medianoche retira un ingrediente que acaba de caducar', () {
    final day = CivilDate(2027, 5, 10);
    final rows = [foodRecord(name: 'tomate', expiration: day)];
    expect(prepareRecipeInventory(rows, day).entries, hasLength(1));
    expect(prepareRecipeInventory(rows, day.addDays(1)).entries, isEmpty);
    expect(rows.single.name, 'tomate');
  });
}
