import 'dart:async';

import 'package:alertafood/app/app.dart';
import 'package:alertafood/core/time/civil_date.dart';
import 'package:alertafood/core/time/time_providers.dart';
import 'package:alertafood/core/database/data_error.dart';
import 'package:alertafood/core/database/data_validation.dart';
import 'package:alertafood/features/categories/data/category_record.dart';
import 'package:alertafood/features/foods/application/food_ports.dart';
import 'package:alertafood/features/foods/application/food_providers.dart';
import 'package:alertafood/features/foods/data/food_record.dart';
import 'package:alertafood/features/foods/domain/quantity.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final testNow = DateTime(2027, 5, 10, 12);

FoodRecord foodRecord({
  int id = 1,
  String name = 'Leche',
  int? categoryId,
  CivilDate? expiration,
  Quantity? quantity,
  String notes = '',
  CivilDate? entryDate,
  DateTime? createdAt,
}) => FoodRecord(
  id: id,
  name: name,
  categoryId: categoryId,
  quantity: quantity ?? Quantity.parse('0,5', unit: QuantityUnit.liter),
  expirationDate: expiration ?? CivilDate(2027, 5, 10),
  entryDate: entryDate ?? CivilDate(2027, 5, 10),
  notes: notes,
  createdAt: createdAt ?? testNow.toUtc(),
  updatedAt: testNow.toUtc(),
  reminderFromDate: CivilDate(2027, 5, 11),
);

class FakeFoods implements FoodInventoryPort {
  final rows = <FoodRecord>[];
  Object? listError;
  Object? createError;
  Object? detailError;
  Object? updateError;
  Object? deleteError;
  Completer<FoodRecord>? detailLoading;
  Completer<void>? updating;
  Completer<void>? deleting;
  int listCalls = 0;
  int getCalls = 0;
  int updateCalls = 0;
  int deleteCalls = 0;
  final readIds = <int>[];
  final updatedIds = <int>[];
  final deletedIds = <int>[];
  Completer<List<FoodRecord>>? loading;
  Completer<void>? saving;
  int createCalls = 0;
  final drafts = <FoodDraft>[];
  @override
  Future<List<FoodRecord>> list() async {
    listCalls++;
    if (loading != null) return loading!.future;
    if (listError != null) throw listError!;
    return List.unmodifiable(rows);
  }

  @override
  Future<FoodRecord> create(FoodDraft draft) async {
    createCalls++;
    drafts.add(draft);
    if (saving != null) await saving!.future;
    if (createError != null) throw createError!;
    final record = foodRecord(
      id: rows.length + 1,
      name: draft.name,
      categoryId: draft.categoryId,
      expiration: draft.expirationDate,
      quantity: draft.quantity,
      notes: draft.notes,
    );
    rows.add(record);
    return record;
  }

  static const missing = DataError(
    DataErrorKind.notFound,
    'El alimento ya no existe. No se ha recreado.',
  );

  @override
  Future<FoodRecord> getById(int id) async {
    getCalls++;
    readIds.add(id);
    if (detailLoading != null) return detailLoading!.future;
    if (detailError != null) throw detailError!;
    for (final row in rows) {
      if (row.id == id) return row;
    }
    throw missing;
  }

  @override
  Future<FoodRecord> update(int id, FoodDraft draft) async {
    updateCalls++;
    updatedIds.add(id);
    drafts.add(draft);
    if (updating != null) await updating!.future;
    if (updateError != null) throw updateError!;
    final index = rows.indexWhere((row) => row.id == id);
    if (index < 0) throw missing;
    final original = rows[index];
    final updated = foodRecord(
      id: id,
      name: draft.name,
      categoryId: draft.categoryId,
      quantity: draft.quantity,
      expiration: draft.expirationDate,
      notes: draft.notes,
      entryDate: original.entryDate,
      createdAt: original.createdAt,
    );
    rows[index] = updated;
    return updated;
  }

  @override
  Future<void> delete(int id) async {
    deleteCalls++;
    deletedIds.add(id);
    if (deleting != null) await deleting!.future;
    if (deleteError != null) throw deleteError!;
    final index = rows.indexWhere((row) => row.id == id);
    if (index < 0) throw missing;
    rows.removeAt(index);
  }
}

class FakeCategories implements CategoryCatalogPort {
  Object? error;
  Object? createError;
  Object? renameError;
  Object? deleteError;
  Completer<List<CategoryRecord>>? loading;
  Completer<void>? creating;
  Completer<void>? renaming;
  Completer<void>? deleting;
  FakeFoods? foods;
  int listCalls = 0;
  int getCalls = 0;
  int createCalls = 0;
  int renameCalls = 0;
  int deleteCalls = 0;
  int _nextId = 100;
  final renamedIds = <int>[];
  final deletedIds = <int>[];
  final rows = [
    CategoryRecord(id: 1, name: 'Lácteos', createdAt: testNow.toUtc()),
  ];
  @override
  Future<List<CategoryRecord>> list() async {
    listCalls++;
    if (loading != null) return loading!.future;
    if (error != null) throw error!;
    return List.unmodifiable(rows);
  }

  static const missing = DataError(
    DataErrorKind.notFound,
    'La categoría ya no existe. No se ha recreado.',
  );

  @override
  Future<CategoryRecord> getById(int id) async {
    getCalls++;
    DataValidation.id(id);
    for (final row in rows) {
      if (row.id == id) return row;
    }
    throw missing;
  }

  String _name(String value, {int? exceptId}) {
    final name = DataValidation.name(value, category: true);
    if (rows.any(
      (row) =>
          row.id != exceptId &&
          DataValidation.key(row.name) == DataValidation.key(name),
    )) {
      throw const DataError(
        DataErrorKind.conflict,
        'Nombre de categoría duplicado.',
      );
    }
    return name;
  }

  @override
  Future<CategoryRecord> create(String name) async {
    createCalls++;
    if (creating != null) await creating!.future;
    if (createError != null) throw createError!;
    final saved = CategoryRecord(
      id: _nextId++,
      name: _name(name),
      createdAt: testNow.toUtc(),
    );
    rows.add(saved);
    return saved;
  }

  @override
  Future<CategoryRecord> rename(int id, String name) async {
    renameCalls++;
    renamedIds.add(id);
    DataValidation.id(id);
    if (renaming != null) await renaming!.future;
    if (renameError != null) throw renameError!;
    final validated = _name(name, exceptId: id);
    final index = rows.indexWhere((row) => row.id == id);
    if (index < 0) throw missing;
    final saved = CategoryRecord(
      id: id,
      name: validated,
      createdAt: rows[index].createdAt,
    );
    rows[index] = saved;
    return saved;
  }

  @override
  Future<void> delete(int id) async {
    deleteCalls++;
    deletedIds.add(id);
    DataValidation.id(id);
    if (deleting != null) await deleting!.future;
    if (deleteError != null) throw deleteError!;
    final index = rows.indexWhere((row) => row.id == id);
    if (index < 0) throw missing;
    rows.removeAt(index);
    final records = foods?.rows;
    if (records == null) return;
    for (var i = 0; i < records.length; i++) {
      final row = records[i];
      if (row.categoryId != id) continue;
      records[i] = FoodRecord(
        id: row.id,
        name: row.name,
        quantity: row.quantity,
        expirationDate: row.expirationDate,
        entryDate: row.entryDate,
        notes: row.notes,
        createdAt: row.createdAt,
        updatedAt: row.updatedAt,
        reminderFromDate: row.reminderFromDate,
      );
    }
  }
}

Widget testApp(FakeFoods foods, {FakeCategories? categories}) => ProviderScope(
  overrides: [
    foodInventoryPortProvider.overrideWithValue(foods),
    categoryCatalogPortProvider.overrideWithValue(
      categories ?? FakeCategories(),
    ),
    localNowProvider.overrideWithValue(() => testNow),
    foregroundClockEnabledProvider.overrideWithValue(false),
  ],
  child: const AlertaFoodApp(),
);

Future<void> openForm(
  WidgetTester tester,
  FakeFoods foods, {
  FakeCategories? categories,
}) async {
  await tester.pumpWidget(testApp(foods, categories: categories));
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(
    find.text('Registrar alimento'),
    160,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.tap(find.text('Registrar alimento'));
  await tester.pumpAndSettle();
}

Finder input(String label) => find.byWidgetPredicate(
  (widget) => widget is TextField && widget.decoration?.labelText == label,
);

Future<void> enter(WidgetTester tester, String label, String value) async {
  final field = input(label);
  await tester.ensureVisible(field);
  await tester.enterText(field, value);
  await tester.pump();
}

Future<void> selectUnit(WidgetTester tester, {String unit = 'L'}) async {
  final selector = find.byType(DropdownButtonFormField<QuantityUnit>);
  await tester.ensureVisible(selector);
  await tester.tap(selector);
  await tester.pumpAndSettle();
  await tester.tap(find.text(unit).last);
  await tester.pumpAndSettle();
}

Future<void> fillValid(
  WidgetTester tester, {
  String quantity = '0,5',
  String date = '10/05/2027',
}) async {
  await enter(tester, 'Nombre', '  Leche  ');
  await enter(tester, 'Cantidad', quantity);
  await selectUnit(tester);
  await enter(tester, 'Caducidad (DD/MM/AAAA)', date);
}

Future<void> tapSave(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Guardar'));
  await tester.tap(find.text('Guardar'));
  await tester.pump();
}
