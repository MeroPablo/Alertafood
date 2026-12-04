import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../application/food_providers.dart';
import '../data/food_record.dart';
import 'new_food_screen.dart';

/// Carga aislada del provider de detalle: invalidarlo tras commit no desmonta
/// el formulario que todavía debe completar su await y navegar.
class EditFoodScreen extends ConsumerStatefulWidget {
  const EditFoodScreen({super.key, required this.id});
  final int id;
  @override
  ConsumerState<EditFoodScreen> createState() => _EditFoodScreenState();
}

class _EditFoodScreenState extends ConsumerState<EditFoodScreen> {
  late Future<FoodRecord> _snapshot;
  @override
  void initState() {
    super.initState();
    _snapshot = _load();
  }

  @override
  void didUpdateWidget(covariant EditFoodScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id != widget.id) _snapshot = _load();
  }

  Future<FoodRecord> _load() async {
    final id = widget.id;
    final port = ref.read(foodInventoryPortProvider);
    try {
      return await port.getById(id);
    } catch (error) {
      if (mounted && isMissingFoodRead(error)) {
        ref.invalidate(inventoryProvider);
        ref.invalidate(foodDetailProvider(id));
      }
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<FoodRecord>(
    future: _snapshot,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.done &&
          snapshot.hasData) {
        return FoodFormScreen(
          key: ValueKey(widget.id),
          original: snapshot.requireData,
        );
      }
      return PopScope<Object?>(
        canPop: false,
        onPopInvokedWithResult: (didPop, result) {
          if (!didPop) context.go('/alimentos/${widget.id}');
        },
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Editar alimento'),
            leading: IconButton(
              tooltip: 'Volver al detalle',
              icon: const Icon(Icons.arrow_back),
              onPressed: () => context.go('/alimentos/${widget.id}'),
            ),
          ),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (snapshot.connectionState != ConnectionState.done)
                  Semantics(
                    label: 'Cargando alimento',
                    child: const Center(child: CircularProgressIndicator()),
                  )
                else ...[
                  Text(
                    isMissingFoodRead(snapshot.error!)
                        ? 'El alimento ya no está disponible'
                        : 'No se pudo cargar el alimento. Tus datos no se han borrado.',
                  ),
                  if (!isMissingFoodRead(snapshot.error!))
                    TextButton(
                      onPressed: () => setState(() {
                        _snapshot = _load();
                      }),
                      child: const Text('Reintentar'),
                    ),
                  TextButton(
                    onPressed: () => context.go('/inventario'),
                    child: const Text('Volver al inventario'),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    },
  );
}
