/// Recetario local limitado: no IA, red, sustituciones automáticas ni diagnóstico.
final class RecipeIngredient {
  const RecipeIngredient(this.id, this.name, [this.aliases = const []]);
  final String id;
  final String name;
  final List<String> aliases;
}

const recipeIngredients = [
  RecipeIngredient('arroz', 'arroz'),
  RecipeIngredient('huevo', 'huevo', ['huevos']),
  RecipeIngredient('tomate', 'tomate', ['tomates']),
  RecipeIngredient('cebolla', 'cebolla', ['cebollas']),
  RecipeIngredient('papa', 'papa', ['papas', 'patata', 'patatas']),
  RecipeIngredient('zanahoria', 'zanahoria', ['zanahorias']),
  RecipeIngredient('pasta', 'pasta'),
  RecipeIngredient('queso', 'queso'),
  RecipeIngredient('pan', 'pan'),
  RecipeIngredient('aceite', 'aceite'),
  RecipeIngredient('agua', 'agua'),
  RecipeIngredient('pepino', 'pepino', ['pepinos']),
  RecipeIngredient('frijoles_cocidos', 'frijoles cocidos', ['alubias cocidas']),
];

final class LocalRecipe {
  const LocalRecipe(this.id, this.name, this.ingredients, this.steps);
  final String id;
  final String name;
  final List<String> ingredients;
  final List<String> steps;
}

const localRecipes = [
  LocalRecipe(
    'arroz_tomate',
    'Arroz con tomate',
    ['arroz', 'tomate', 'cebolla', 'aceite', 'agua'],
    [
      'Lava el tomate y pela la cebolla. Pícalos.',
      'Sofríe la cebolla con aceite y añade el tomate.',
      'Añade el arroz y agua según las instrucciones del envase. Cocina hasta que el arroz esté hecho.',
    ],
  ),
  LocalRecipe(
    'tortilla_papa',
    'Tortilla de papa',
    ['papa', 'huevo', 'cebolla', 'aceite'],
    [
      'Lava y pela las papas y la cebolla. Córtalas en láminas finas.',
      'Cocínalas en una sartén con aceite hasta que estén tiernas.',
      'Bate los huevos, mézclalos con las verduras y cocina por ambos lados hasta que el huevo esté completamente cuajado.',
    ],
  ),
  LocalRecipe(
    'pasta_tomate',
    'Pasta con tomate',
    ['pasta', 'tomate', 'aceite', 'agua'],
    [
      'Cuece la pasta en agua siguiendo las instrucciones del envase.',
      'Lava y pica el tomate. Cocínalo con aceite hasta formar una salsa.',
      'Escurre la pasta y mézclala con la salsa caliente.',
    ],
  ),
  LocalRecipe(
    'ensalada',
    'Ensalada de tomate y pepino',
    ['tomate', 'pepino'],
    [
      'Lava bien el tomate y el pepino con agua potable.',
      'Córtalos y mézclalos. Sírvelos recién preparados.',
    ],
  ),
  LocalRecipe(
    'huevo_tomate',
    'Huevos revueltos con tomate',
    ['huevo', 'tomate', 'aceite'],
    [
      'Lava y pica el tomate. Cocínalo en una sartén con aceite.',
      'Añade los huevos batidos y remueve hasta que estén completamente cuajados.',
    ],
  ),
  LocalRecipe(
    'tostada',
    'Tostada de queso y tomate',
    ['pan', 'queso', 'tomate'],
    [
      'Lava el tomate y córtalo en rodajas.',
      'Tuesta el pan y coloca encima el queso y el tomate.',
      'Si lo deseas, calienta la tostada para fundir el queso.',
    ],
  ),
  LocalRecipe(
    'frijoles',
    'Frijoles cocidos con verduras',
    ['frijoles_cocidos', 'cebolla', 'tomate', 'aceite'],
    [
      'Utiliza frijoles ya cocidos y conservados correctamente, no legumbres crudas.',
      'Lava el tomate y pela la cebolla. Pícalos y sofríelos con aceite.',
      'Incorpora los frijoles cocidos y calienta todo por completo antes de servir.',
    ],
  ),
  LocalRecipe(
    'verduras',
    'Papas y zanahorias salteadas',
    ['papa', 'zanahoria', 'aceite', 'agua'],
    [
      'Lava y pela las papas y las zanahorias. Córtalas en trozos pequeños.',
      'Cuécelas en agua hasta que estén tiernas y escúrrelas.',
      'Saltéalas con aceite y sirve caliente.',
    ],
  ),
];
