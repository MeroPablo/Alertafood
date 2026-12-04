import '../../categories/data/category_record.dart';
import '../../categories/data/category_repository.dart';
import '../data/food_record.dart';
import '../data/food_repository.dart';

abstract interface class FoodInventoryPort {
  Future<List<FoodRecord>> list();
  Future<FoodRecord> create(FoodDraft draft);
  Future<FoodRecord> getById(int id);
  Future<FoodRecord> update(int id, FoodDraft draft);
  Future<void> delete(int id);
}

abstract interface class CategoryCatalogPort {
  Future<List<CategoryRecord>> list();
  Future<CategoryRecord> getById(int id);
  Future<CategoryRecord> create(String name);
  Future<CategoryRecord> rename(int id, String name);
  Future<void> delete(int id);
}

final class SqliteFoodInventory implements FoodInventoryPort {
  const SqliteFoodInventory(this.repository);
  final FoodRepository repository;
  @override
  Future<List<FoodRecord>> list() => repository.list();
  @override
  Future<FoodRecord> create(FoodDraft draft) => repository.create(draft);
  @override
  Future<FoodRecord> getById(int id) => repository.getById(id);
  @override
  Future<FoodRecord> update(int id, FoodDraft draft) =>
      repository.update(id, draft);
  @override
  Future<void> delete(int id) => repository.delete(id);
}

final class SqliteCategoryCatalog implements CategoryCatalogPort {
  const SqliteCategoryCatalog(this.repository);
  final CategoryRepository repository;
  @override
  Future<List<CategoryRecord>> list() => repository.list();
  @override
  Future<CategoryRecord> getById(int id) => repository.getById(id);
  @override
  Future<CategoryRecord> create(String name) => repository.create(name);
  @override
  Future<CategoryRecord> rename(int id, String name) =>
      repository.rename(id, name);
  @override
  Future<void> delete(int id) => repository.delete(id);
}
