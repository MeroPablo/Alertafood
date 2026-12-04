import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/time/time_providers.dart';
import '../application/food_form_validation.dart';
import '../application/food_providers.dart';
import '../domain/expiration_policy.dart';

class FoodDetailScreen extends ConsumerStatefulWidget {
  const FoodDetailScreen({super.key, required this.id});
  final int id;
  @override
  ConsumerState<FoodDetailScreen> createState() => _FoodDetailScreenState();
}

class _FoodDetailScreenState extends ConsumerState<FoodDetailScreen> {
  bool _confirming = false;
  bool _deleting = false;
  String? _error;
  final _errorKey = GlobalKey();
  bool get _busy => _confirming || _deleting;

  void _inventory() {
    if (!_busy) context.go('/inventario');
  }

  Future<void> _delete() async {
    if (_busy) return;
    final targetId = widget.id;
    setState(() => _confirming = true);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Eliminar este alimento?'),
        content: const Text('Esta acción no se puede deshacer'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (!mounted || widget.id != targetId) return;
    setState(() {
      _confirming = false;
      _deleting = confirmed == true;
      _error = null;
    });
    if (confirmed != true) return;
    try {
      await ref.read(deleteFoodProvider)(targetId);
    } catch (error) {
      if (!mounted || widget.id != targetId) return;
      setState(() {
        _deleting = false;
        _error = isMissingFood(error)
            ? 'El alimento ya no está disponible. No se ha confirmado su eliminación.'
            : 'No se pudo eliminar el alimento. Tus datos se conservan; puedes volver a intentarlo.';
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final errorContext = _errorKey.currentContext;
        if (errorContext != null) {
          Scrollable.ensureVisible(errorContext, alignment: 0.2);
        }
      });
      return;
    }
    if (!mounted || widget.id != targetId) return;
    // El refresco es independiente del commit: no volver a ejecutar delete.
    context.go('/inventario');
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Alimento eliminado. Recordatorios aún no disponibles.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final detail = ref.watch(foodDetailProvider(widget.id));
    final catalog = ref.watch(categoryCatalogProvider);
    final today = ref.watch(todayProvider);
    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _inventory();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Detalle del alimento'),
          leading: IconButton(
            tooltip: 'Volver al inventario',
            icon: const Icon(Icons.arrow_back),
            onPressed: _busy ? null : _inventory,
          ),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 800),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (_error != null)
                    Semantics(
                      key: _errorKey,
                      liveRegion: true,
                      child: Text(_error!),
                    ),
                  if (_deleting) const Text('Eliminando…'),
                  detail.when(
                    skipLoadingOnRefresh: false,
                    skipLoadingOnReload: false,
                    loading: () => Semantics(
                      label: 'Cargando alimento',
                      child: const Center(child: CircularProgressIndicator()),
                    ),
                    error: (error, stack) => Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          isMissingFoodRead(error)
                              ? 'El alimento ya no está disponible'
                              : 'No se pudo cargar el alimento. Tus datos no se han borrado.',
                        ),
                        if (!isMissingFoodRead(error))
                          TextButton(
                            onPressed: _busy
                                ? null
                                : () => ref.invalidate(
                                    foodDetailProvider(widget.id),
                                  ),
                            child: const Text('Reintentar'),
                          ),
                        TextButton(
                          onPressed: _busy ? null : _inventory,
                          child: const Text('Volver al inventario'),
                        ),
                      ],
                    ),
                    data: (food) {
                      var category = food.categoryId == null
                          ? 'Sin categoría'
                          : 'Categoría no disponible';
                      for (final item in catalog.asData?.value ?? []) {
                        if (item.id == food.categoryId) category = item.name;
                      }
                      final assessment = const ExpirationPolicy().evaluate(
                        expirationDate: food.expirationDate,
                        today: today,
                      );
                      final status = switch (assessment.status) {
                        ExpirationStatus.caducado => 'Caducado',
                        ExpirationStatus.proximo => 'Próximo a vencer',
                        ExpirationStatus.vigente => 'Vigente',
                      };
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Semantics(
                            header: true,
                            child: Text(
                              food.name,
                              style: Theme.of(context).textTheme.headlineMedium,
                            ),
                          ),
                          Text(
                            '${food.quantity.format()} ${food.quantity.unit.symbol}',
                          ),
                          Text(category),
                          if (catalog.hasError)
                            TextButton(
                              onPressed: _busy
                                  ? null
                                  : () =>
                                        ref.invalidate(categoryCatalogProvider),
                              child: const Text('Reintentar categorías'),
                            ),
                          Text(
                            'Caducidad: ${FoodFormValidation.formatDate(food.expirationDate)}',
                          ),
                          Text('$status · ${assessment.message}'),
                          Text(
                            'Fecha de entrada: ${FoodFormValidation.formatDate(food.entryDate)}',
                          ),
                          Text(food.notes.isEmpty ? 'Sin notas' : food.notes),
                          const SizedBox(height: 16),
                          const Text(
                            'Recordatorios aún no disponibles. No se programan notificaciones.',
                          ),
                          FilledButton(
                            onPressed: _busy
                                ? null
                                : () => context.go(
                                    '/alimentos/${widget.id}/editar',
                                  ),
                            child: const Text('Editar'),
                          ),
                          OutlinedButton(
                            onPressed: _busy ? null : _delete,
                            child: const Text('Eliminar'),
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
