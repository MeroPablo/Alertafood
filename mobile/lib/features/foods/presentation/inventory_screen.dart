import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/page_storage.dart';

import '../../../core/time/civil_date.dart';
import '../../../core/time/time_providers.dart';
import '../../categories/data/category_record.dart';
import '../application/food_form_validation.dart';
import '../application/food_providers.dart';
import '../application/inventory_query.dart';
import '../application/inventory_overview_providers.dart';
import '../data/food_record.dart';
import '../domain/expiration_policy.dart';

class InventoryScreen extends ConsumerStatefulWidget {
  const InventoryScreen({super.key});
  @override
  ConsumerState<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends ConsumerState<InventoryScreen> {
  bool _openingForm = false;
  late final TextEditingController _query;
  late final ScrollController _scroll;
  static const _offsetKey = 'inventory-stable-offset';
  double? _restoreOffset;

  double get _savedOffset =>
      ref
              .read(appPageStorageProvider)
              .readState(context, identifier: _offsetKey)
          as double? ??
      0;

  void _rememberPosition() {
    final source = ref.read(filteredInventoryProvider);
    if (_restoreOffset != null ||
        source.isLoading ||
        source.hasError ||
        !_scroll.hasClients) {
      return;
    }
    ref
        .read(appPageStorageProvider)
        .writeState(context, _scroll.offset, identifier: _offsetKey);
  }

  @override
  void initState() {
    super.initState();
    _query = TextEditingController(
      text: ref.read(inventoryFiltersProvider).query,
    );
    _restoreOffset = _savedOffset;
    // La vista de carga es más corta: no persistir su recorte automático a cero.
    _scroll = ScrollController(
      keepScrollOffset: false,
      initialScrollOffset: _restoreOffset!,
    )..addListener(_rememberPosition);
  }

  @override
  void dispose() {
    _query.dispose();
    _scroll.removeListener(_rememberPosition);
    _scroll.dispose();
    super.dispose();
  }

  void _clear() {
    _query.clear();
    ref.read(inventoryFiltersProvider.notifier).clear();
  }

  Future<void> _register() async {
    if (_openingForm) return;
    setState(() => _openingForm = true);
    try {
      await context.push<void>('/alimentos/nuevo');
    } finally {
      if (mounted) setState(() => _openingForm = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final inventory = ref.watch(inventoryProvider);
    final filtered = ref.watch(filteredInventoryProvider);
    final filters = ref.watch(inventoryFiltersProvider);
    final categories = ref.watch(categoryCatalogProvider);
    final catalog = categories.isLoading || categories.hasError
        ? null
        : categories.asData?.value;
    final today = ref.watch(todayProvider);
    if (filtered.isLoading || filtered.hasError) {
      _restoreOffset ??= _savedOffset;
    } else if (_restoreOffset != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_scroll.hasClients || _restoreOffset == null) return;
        final source = ref.read(filteredInventoryProvider);
        if (source.isLoading || source.hasError) return;
        _scroll.jumpTo(
          _restoreOffset!.clamp(0, _scroll.position.maxScrollExtent).toDouble(),
        );
        _restoreOffset = null;
        _rememberPosition();
      });
    }
    ref.listen(inventoryFiltersProvider, (previous, next) {
      if (_query.text != next.query) {
        _query.value = TextEditingValue(
          text: next.query,
          selection: TextSelection.collapsed(offset: next.query.length),
        );
      }
    });
    return Scaffold(
      appBar: AppBar(
        title: const Text('AlertaFood'),
        actions: [
          IconButton(
            tooltip: 'Qué cocinar',
            icon: const Icon(Icons.restaurant_menu),
            onPressed: () => context.go('/recetas'),
          ),
          IconButton(
            tooltip: 'Inicio',
            icon: const Icon(Icons.home_outlined),
            onPressed: () => context.go('/'),
          ),
          IconButton(
            tooltip: 'Categorías',
            icon: const Icon(Icons.category_outlined),
            onPressed: () => context.go('/categorias'),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: PageStorage(
              bucket: ref.watch(appPageStorageProvider),
              child: ListView(
                key: const PageStorageKey('inventory-scroll'),
                controller: _scroll,
                padding: const EdgeInsets.all(16),
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      'Inventario',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Recordatorios aún no disponibles. No se enviarán notificaciones.',
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Tu inventario se almacena localmente en este dispositivo. Borrar los datos de la app o desinstalarla puede hacer que pierdas el inventario. No hay sincronización ni recuperación en la nube.',
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _openingForm ? null : _register,
                    icon: const Icon(Icons.add),
                    label: const Text('Registrar alimento'),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _query,
                    decoration: InputDecoration(
                      labelText: 'Buscar por nombre',
                      suffixIcon: IconButton(
                        tooltip: 'Limpiar búsqueda',
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _query.clear();
                          ref
                              .read(inventoryFiltersProvider.notifier)
                              .search('');
                        },
                      ),
                    ),
                    onChanged: ref
                        .read(inventoryFiltersProvider.notifier)
                        .search,
                  ),
                  const SizedBox(height: 16),
                  Semantics(
                    label: 'Filtrar por categoría',
                    child: DropdownButton<CategoryFilter>(
                      key: const ValueKey('inventory-category-filter'),
                      value: filters.category,
                      isExpanded: true,
                      itemHeight: null,
                      items: [
                        const DropdownMenuItem(
                          value: CategoryFilter.all(),
                          child: Text('Todas las categorías'),
                        ),
                        const DropdownMenuItem(
                          value: CategoryFilter.uncategorized(),
                          child: Text('Sin categoría'),
                        ),
                        for (final category in catalog ?? <CategoryRecord>[])
                          DropdownMenuItem(
                            value: CategoryFilter.category(category.id),
                            child: Text(category.name),
                          ),
                        if (filters.category.kind ==
                                CategoryFilterKind.category &&
                            !(catalog ?? <CategoryRecord>[]).any(
                              (c) => c.id == filters.category.id,
                            ))
                          DropdownMenuItem(
                            value: filters.category,
                            enabled: false,
                            child: const Text('Categoría no disponible'),
                          ),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          ref
                              .read(inventoryFiltersProvider.notifier)
                              .select(value);
                        }
                      },
                    ),
                  ),
                  if (categories.isLoading)
                    const LinearProgressIndicator(
                      semanticsLabel: 'Cargando categorías',
                    ),
                  const SizedBox(height: 16),
                  if (categories.hasError) ...[
                    const Text(
                      'No se pudo cargar el catálogo. Las categorías asignadas no están disponibles.',
                    ),
                    TextButton(
                      onPressed: () => ref.invalidate(categoryCatalogProvider),
                      child: const Text('Reintentar categorías'),
                    ),
                  ],
                  filtered.when(
                    skipLoadingOnRefresh: false,
                    skipLoadingOnReload: false,
                    loading: () => Semantics(
                      label: 'Cargando inventario',
                      child: const Center(child: CircularProgressIndicator()),
                    ),
                    error: (error, stack) => Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'No se pudo cargar el inventario. Tus datos no se han borrado.',
                        ),
                        TextButton(
                          onPressed: () => ref.invalidate(inventoryProvider),
                          child: const Text('Reintentar'),
                        ),
                      ],
                    ),
                    data: (foods) => inventory.asData?.value.isEmpty == true
                        ? const Text('No tienes alimentos')
                        : foods.isEmpty
                        ? Column(
                            children: [
                              const Text('No hay coincidencias'),
                              TextButton(
                                onPressed: _clear,
                                child: const Text('Limpiar filtros'),
                              ),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (final food in foods)
                                _FoodCard(
                                  food: food,
                                  categories: catalog,
                                  today: today,
                                ),
                            ],
                          ),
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

class _FoodCard extends StatelessWidget {
  const _FoodCard({
    required this.food,
    required this.categories,
    required this.today,
  });
  final FoodRecord food;
  final List<CategoryRecord>? categories;
  final CivilDate today;

  String get categoryLabel {
    if (food.categoryId == null) return 'Sin categoría';
    for (final category in categories ?? <CategoryRecord>[]) {
      if (category.id == food.categoryId) return category.name;
    }
    return 'Categoría no disponible';
  }

  @override
  Widget build(BuildContext context) {
    final assessment = const ExpirationPolicy().evaluate(
      expirationDate: food.expirationDate,
      today: today,
    );
    final status = switch (assessment.status) {
      ExpirationStatus.caducado => 'Caducado',
      ExpirationStatus.proximo => 'Próximo a vencer',
      ExpirationStatus.vigente => 'Vigente',
    };
    return Card(
      child: Semantics(
        button: true,
        label: 'Ver detalle de ${food.name}',
        child: InkWell(
          onTap: () => context.push<void>('/alimentos/${food.id}'),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(food.name, style: Theme.of(context).textTheme.titleLarge),
                Text('${food.quantity.format()} ${food.quantity.unit.symbol}'),
                Text(categoryLabel),
                Text(
                  'Caducidad: ${FoodFormValidation.formatDate(food.expirationDate)}',
                ),
                Text('$status · ${assessment.message}'),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
