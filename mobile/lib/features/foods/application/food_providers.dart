import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/alertafood_database.dart';
import '../../../core/database/data_error.dart';
import '../../../core/time/time_providers.dart';
import '../../categories/data/category_record.dart';
import '../../categories/data/category_repository.dart';
import '../data/food_record.dart';
import '../data/food_repository.dart';
import 'food_ports.dart';

export '../../../core/time/time_providers.dart' show localNowProvider;

// El propietario es el scope de la aplicación, no una pantalla. Abrir es diferido.
final databaseProvider = Provider<AlertaFoodDatabase>((ref) {
  final database = AlertaFoodDatabase(localNow: ref.watch(localNowProvider));
  ref.onDispose(() {
    unawaited(
      database.close().onError((error, stack) {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: StateError('No se pudo cerrar el almacenamiento local.'),
            library: 'AlertaFood',
          ),
        );
      }),
    );
  });
  return database;
});

final foodInventoryPortProvider = Provider<FoodInventoryPort>(
  (ref) => SqliteFoodInventory(FoodRepository(ref.watch(databaseProvider))),
);
final categoryCatalogPortProvider = Provider<CategoryCatalogPort>(
  (ref) =>
      SqliteCategoryCatalog(CategoryRepository(ref.watch(databaseProvider))),
);

final inventoryProvider = FutureProvider<List<FoodRecord>>(
  (ref) => ref.watch(foodInventoryPortProvider).list(),
  retry: (count, error) => null,
);
final categoryCatalogProvider = FutureProvider<List<CategoryRecord>>(
  (ref) => ref.watch(categoryCatalogPortProvider).list(),
  retry: (count, error) => null,
);

final foodDetailProvider = FutureProvider.family<FoodRecord, int>((
  ref,
  id,
) async {
  final port = ref.watch(foodInventoryPortProvider);
  try {
    return await port.getById(id);
  } catch (error) {
    if (ref.mounted && isMissingFoodRead(error)) {
      ref.invalidate(inventoryProvider);
    }
    rethrow;
  }
}, retry: (count, error) => null);

// La categoría y el alimento comparten notFound en el contrato F2-04.
// No exponer mensajes técnicos arbitrarios ni tratar una categoría como alimento.
bool isMissingFood(Object error) =>
    error is DataError &&
    error.kind == DataErrorKind.notFound &&
    error.message == 'El alimento ya no existe. No se ha recreado.';

// En una lectura por ID no hay categoría que pueda producir notFound.
bool isMissingFoodRead(Object error) =>
    error is DataError && error.kind == DataErrorKind.notFound;

final createFoodProvider = Provider<Future<FoodRecord> Function(FoodDraft)>((
  ref,
) {
  final port = ref.watch(foodInventoryPortProvider);
  return (draft) async {
    final record = await port.create(draft);
    if (ref.mounted) ref.invalidate(inventoryProvider);
    return record;
  };
});

final updateFoodProvider =
    Provider<Future<FoodRecord> Function(int, FoodDraft)>((ref) {
      final port = ref.watch(foodInventoryPortProvider);
      return (id, draft) async {
        late final FoodRecord record;
        try {
          record = await port.update(id, draft);
        } catch (error) {
          if (ref.mounted && isMissingFood(error)) {
            ref.invalidate(inventoryProvider);
            ref.invalidate(foodDetailProvider(id));
          }
          rethrow;
        }
        if (ref.mounted) {
          ref.invalidate(inventoryProvider);
          ref.invalidate(foodDetailProvider(id));
        }
        return record;
      };
    });

final deleteFoodProvider = Provider<Future<void> Function(int)>((ref) {
  final port = ref.watch(foodInventoryPortProvider);
  return (id) async {
    try {
      await port.delete(id);
    } catch (error) {
      if (ref.mounted && isMissingFood(error)) {
        ref.invalidate(inventoryProvider);
        ref.invalidate(foodDetailProvider(id));
      }
      rethrow;
    }
    if (ref.mounted) {
      ref.invalidate(inventoryProvider);
      ref.invalidate(foodDetailProvider(id));
    }
  };
});
