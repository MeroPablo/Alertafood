import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/foods/presentation/inventory_screen.dart';
import '../features/foods/presentation/new_food_screen.dart';
import '../features/foods/presentation/food_detail_screen.dart';
import '../features/foods/presentation/edit_food_screen.dart';
import '../features/categories/presentation/categories_screen.dart';
import '../features/dashboard/presentation/dashboard_screen.dart';
import '../features/recipes/presentation/recipes_screen.dart';

int? foodRouteId(String? value) {
  if (value == null) return null;
  final match = RegExp(r'^[1-9][0-9]*$').firstMatch(value);
  if (match == null || match.end != value.length) return null;
  final id = int.tryParse(value);
  return id != null && id > 0 ? id : null;
}

class UnavailableFoodRoute extends StatelessWidget {
  const UnavailableFoodRoute({super.key});
  @override
  Widget build(BuildContext context) => PopScope<Object?>(
    canPop: false,
    onPopInvokedWithResult: (didPop, result) {
      if (!didPop) context.go('/inventario');
    },
    child: Scaffold(
      appBar: AppBar(title: const Text('AlertaFood')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const Text('Esta pantalla no está disponible.'),
            TextButton(
              onPressed: () => context.go('/inventario'),
              child: const Text('Volver al inventario'),
            ),
          ],
        ),
      ),
    ),
  );
}

final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    initialLocation: '/inventario',
    routes: [
      GoRoute(path: '/', builder: (context, state) => const DashboardScreen()),
      GoRoute(
        path: '/recetas',
        builder: (context, state) => const RecipesScreen(),
      ),
      GoRoute(
        path: '/categorias',
        builder: (context, state) => const CategoriesScreen(),
      ),
      GoRoute(
        path: '/inventario',
        builder: (context, state) => const InventoryScreen(),
      ),
      GoRoute(
        path: '/alimentos/nuevo',
        builder: (context, state) => const NewFoodScreen(),
      ),
      GoRoute(
        path: '/alimentos/:id/editar',
        builder: (context, state) {
          final id = foodRouteId(state.pathParameters['id']);
          return id == null
              ? const UnavailableFoodRoute()
              : EditFoodScreen(key: ValueKey('edit-$id'), id: id);
        },
      ),
      GoRoute(
        path: '/alimentos/:id',
        builder: (context, state) {
          final id = foodRouteId(state.pathParameters['id']);
          return id == null
              ? const UnavailableFoodRoute()
              : FoodDetailScreen(key: ValueKey('detail-$id'), id: id);
        },
      ),
    ],
    errorBuilder: (context, state) => const UnavailableFoodRoute(),
  );
  ref.onDispose(router.dispose);
  return router;
});
