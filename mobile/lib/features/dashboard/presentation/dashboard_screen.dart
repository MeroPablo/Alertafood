import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../foods/application/food_providers.dart';
import '../../foods/application/inventory_overview_providers.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('AlertaFood')),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Semantics(
                header: true,
                child: Text(
                  'Inicio',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Resumen global del inventario. Los conteos son alimentos registrados, no cantidades.',
              ),
              const SizedBox(height: 16),
              ref
                  .watch(inventorySummaryProvider)
                  .when(
                    skipLoadingOnRefresh: false,
                    skipLoadingOnReload: false,
                    loading: () => const Center(
                      child: CircularProgressIndicator(
                        semanticsLabel: 'Cargando resumen',
                      ),
                    ),
                    error: (error, stack) => Column(
                      children: [
                        const Text(
                          'No se pudo cargar el resumen. Tus datos no se han borrado.',
                        ),
                        TextButton(
                          onPressed: () => ref.invalidate(inventoryProvider),
                          child: const Text('Reintentar'),
                        ),
                      ],
                    ),
                    data: (summary) => Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final width = constraints.maxWidth >= 600
                                ? (constraints.maxWidth - 16) / 2
                                : constraints.maxWidth;
                            return Wrap(
                              spacing: 16,
                              runSpacing: 8,
                              children: [
                                for (final label in [
                                  'Total: ${summary.total}',
                                  'Caducados: ${summary.expired}',
                                  'Próximos: ${summary.upcoming}',
                                  'Vigentes: ${summary.current}',
                                ])
                                  SizedBox(
                                    width: width,
                                    child: Card(
                                      child: Padding(
                                        padding: const EdgeInsets.all(16),
                                        child: Text(
                                          label,
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleLarge,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
                        if (summary.total == 0) ...[
                          const Text('No tienes alimentos'),
                          TextButton(
                            onPressed: () =>
                                context.push<void>('/alimentos/nuevo'),
                            child: const Text('Registrar alimento'),
                          ),
                        ],
                      ],
                    ),
                  ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => context.go('/inventario'),
                child: const Text('Ver inventario'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => context.go('/recetas'),
                icon: const Icon(Icons.restaurant_menu),
                label: const Text('Qué cocinar'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
