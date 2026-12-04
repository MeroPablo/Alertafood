// Entrada directa para tres recorridos Android con fixtures aislados.
// Compilar esta entrada y conectar el driver a la app ya instalada manualmente.
// No ejecutar automáticamente ni usar la base del inventario personal.
import 'food_actions_test.dart' as actions;
import 'inventory_test.dart' as inventory;

void main() {
  inventory.main();
  actions.main();
}
