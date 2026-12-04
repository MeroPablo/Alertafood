import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/data_error.dart';
import '../../foods/application/food_providers.dart';
import '../data/category_record.dart';

bool isMissingCategory(Object error) =>
    error is DataError && error.kind == DataErrorKind.notFound;

// Invalidar no espera lecturas: un fallo al refrescar jamás repite el commit.
final createCategoryProvider =
    Provider<Future<CategoryRecord> Function(String)>((ref) {
      final port = ref.watch(categoryCatalogPortProvider);
      return (name) async {
        final saved = await port.create(name);
        if (ref.mounted) ref.invalidate(categoryCatalogProvider);
        return saved;
      };
    });

final renameCategoryProvider =
    Provider<Future<CategoryRecord> Function(int, String)>((ref) {
      final port = ref.watch(categoryCatalogPortProvider);
      void refresh() {
        if (!ref.mounted) return;
        ref.invalidate(categoryCatalogProvider);
        ref.invalidate(inventoryProvider);
        ref.invalidate(foodDetailProvider);
      }

      return (id, name) async {
        late final CategoryRecord saved;
        try {
          saved = await port.rename(id, name);
        } catch (error) {
          if (isMissingCategory(error)) refresh();
          rethrow;
        }
        refresh();
        return saved;
      };
    });

final deleteCategoryProvider = Provider<Future<void> Function(int)>((ref) {
  final port = ref.watch(categoryCatalogPortProvider);
  void refresh() {
    if (!ref.mounted) return;
    ref.invalidate(categoryCatalogProvider);
    ref.invalidate(inventoryProvider);
    // Toda la familia: incluso detalles fuera de pantalla retienen categoryId.
    ref.invalidate(foodDetailProvider);
  }

  return (id) async {
    try {
      await port.delete(id);
    } catch (error) {
      if (isMissingCategory(error)) refresh();
      rethrow;
    }
    refresh();
  };
});
