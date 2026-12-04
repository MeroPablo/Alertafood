import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../foods/application/food_providers.dart';
import '../../foods/domain/expiration_policy.dart';
import '../application/recipe_providers.dart';
import '../domain/recipe_catalog.dart';
import '../domain/recipe_matching.dart';

class RecipesScreen extends ConsumerStatefulWidget {
  const RecipesScreen({super.key});
  @override
  ConsumerState<RecipesScreen> createState() => _RecipesScreenState();
}

class _RecipesScreenState extends ConsumerState<RecipesScreen> {
  final _text = TextEditingController();
  final _selected = <int>{};
  ManualIngredients? _manual;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _search() {
    try {
      final manual = parseManualIngredients(_text.text);
      FocusScope.of(context).unfocus();
      setState(() {
        _manual = manual;
        _error = null;
      });
    } on FormatException catch (error) {
      setState(() {
        _manual = null;
        _error = error.message;
      });
    }
  }

  void _clear() {
    _text.clear();
    setState(() {
      _selected.clear();
      _manual = null;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final source = ref.watch(recipeInventoryProvider);
    // Nunca contar snapshots anteriores mientras hay carga/error de inventario.
    final inventory = source.isLoading || source.hasError
        ? null
        : source.asData?.value;
    final selected = (inventory?.entries ?? <RecipeInventoryEntry>[]).where(
      (entry) => _selected.contains(entry.food.id),
    );
    final available = <String>{
      ...?_manual?.ids,
      for (final entry in selected) entry.ingredientId,
    };
    final upcoming = <String>{
      for (final entry in selected)
        if (entry.expiration.status == ExpirationStatus.proximo)
          entry.ingredientId,
    };
    final suggestions = _manual == null
        ? <RecipeSuggestion>[]
        : suggestRecipes(available: available, upcoming: upcoming);
    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) context.go('/inventario');
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Qué cocinar'),
          leading: IconButton(
            tooltip: 'Volver al inventario',
            icon: const Icon(Icons.arrow_back),
            onPressed: () => context.go('/inventario'),
          ),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 800),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const Text(
                    'Recetario local: 8 ideas sin internet ni inteligencia artificial.',
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Las coincidencias son por nombre, no por cantidad. Revisa cantidades, conservación y alergias antes de cocinar. No se descuenta ni modifica tu inventario.',
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    key: const ValueKey('recipe-ingredients'),
                    controller: _text,
                    minLines: 2,
                    maxLines: 4,
                    decoration: InputDecoration(
                      labelText: 'Ingredientes que tienes',
                      helperText: 'Separa con comas, punto y coma o saltos de línea. Ejemplo: arroz, huevo, tomate.',
                      helperMaxLines: 4,
                      errorText: _error,
                      errorMaxLines: 3,
                    ),
                    onChanged: (_) => setState(() {
                      _manual = null;
                      _error = null;
                    }),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'No conocemos la caducidad de los ingredientes escritos. Revisa que no estén caducados y que estén en buen estado.',
                  ),
                  ExpansionTile(
                    title: const Text('Nombres del recetario'),
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          recipeIngredients
                              .map((ingredient) => ingredient.name)
                              .join(', '),
                        ),
                      ),
                    ],
                  ),
                  ExpansionTile(
                    title: const Text('Elegir del inventario'),
                    initiallyExpanded: true,
                    children: [
                      source.when(
                        skipLoadingOnRefresh: false,
                        skipLoadingOnReload: false,
                        loading: () => const Padding(
                          padding: EdgeInsets.all(16),
                          child: CircularProgressIndicator(
                            semanticsLabel: 'Cargando ingredientes',
                          ),
                        ),
                        error: (error, stack) => Column(
                          children: [
                            const Text(
                              'No se pudo cargar el inventario. Puedes escribir los ingredientes. Tus datos no se han cambiado.',
                            ),
                            TextButton(
                              onPressed: () =>
                                  ref.invalidate(inventoryProvider),
                              child: const Text('Reintentar inventario'),
                            ),
                          ],
                        ),
                        data: (data) => Column(
                          children: [
                            if (data.entries.isEmpty)
                              const Text(
                                'No hay ingredientes reconocidos y sin caducar para seleccionar.',
                              ),
                            if (data.expired > 0)
                              Text('Caducados excluidos: ${data.expired}.'),
                            if (data.unknown > 0)
                              Text(
                                'Nombres sin correspondencia en este recetario: ${data.unknown}.',
                              ),
                            for (final entry in data.entries)
                              CheckboxListTile(
                                key: ValueKey('recipe-food-${entry.food.id}'),
                                title: Text(entry.food.name),
                                subtitle: Text(
                                  '${ingredientName(entry.ingredientId)} · ${entry.expiration.message}',
                                ),
                                value: _selected.contains(entry.food.id),
                                onChanged: (value) => setState(() {
                                  if (value == true) {
                                    _selected.add(entry.food.id);
                                  } else {
                                    _selected.remove(entry.food.id);
                                  }
                                  _manual = null;
                                }),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    key: const ValueKey('find-recipes'),
                    onPressed: _search,
                    icon: const Icon(Icons.restaurant_menu),
                    label: const Text('Sugerir recetas'),
                  ),
                  TextButton(
                    onPressed: _clear,
                    child: const Text('Limpiar ingredientes'),
                  ),
                  if (_manual != null) ...[
                    if (_manual!.unknown.isNotEmpty)
                      Text(
                        'No reconocidos en este recetario: ${_manual!.unknown.join(', ')}. No se han sustituido por otros alimentos.',
                      ),
                    if (inventory == null)
                      const Text(
                        'Inventario no disponible: las sugerencias usan solo los ingredientes escritos.',
                      ),
                    const SizedBox(height: 12),
                    Semantics(
                      header: true,
                      child: Text(
                        'Sugerencias',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    if (available.isEmpty)
                      const Text(
                        'Escribe o selecciona al menos un ingrediente reconocido.',
                      ),
                    if (available.isNotEmpty && suggestions.isEmpty)
                      const Text(
                        'No hay recetas coincidentes en este recetario local.',
                      ),
                    const Text(
                      'Primero recetas completas por nombre; después se priorizan ingredientes seleccionados que vencen en 0 a 3 días.',
                    ),
                    for (final suggestion in suggestions)
                      _RecipeCard(suggestion),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RecipeCard extends StatelessWidget {
  const _RecipeCard(this.suggestion);
  final RecipeSuggestion suggestion;
  @override
  Widget build(BuildContext context) => Card(
    key: ValueKey('recipe-${suggestion.recipe.id}'),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              suggestion.recipe.name,
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          Text(
            suggestion.complete
                ? 'Coinciden todos los ingredientes; comprueba cantidades.'
                : 'Receta incompleta: faltan ingredientes.',
          ),
          Text(
            'Ingredientes: ${suggestion.recipe.ingredients.map(ingredientName).join(', ')}.',
          ),
          Text(
            'Coinciden: ${suggestion.matched.map(ingredientName).join(', ')}.',
          ),
          if (suggestion.missing.isNotEmpty)
            Text(
              'Faltan: ${suggestion.missing.map(ingredientName).join(', ')}.',
            ),
          if (suggestion.useSoon.isNotEmpty)
            Text(
              'Aprovecha pronto: ${suggestion.useSoon.map(ingredientName).join(', ')}.',
            ),
          const SizedBox(height: 8),
          for (var i = 0; i < suggestion.recipe.steps.length; i++)
            Text('${i + 1}. ${suggestion.recipe.steps[i]}'),
        ],
      ),
    ),
  );
}
