import 'package:alertafood/core/time/civil_date.dart';
import 'package:alertafood/features/foods/application/inventory_query.dart';
import 'package:alertafood/features/foods/domain/quantity.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../food_test_support.dart';

void main() {
  final rows = [
    foodRecord(id: 4, name: 'Arroz  integral', categoryId: 2),
    foodRecord(id: 2, name: 'ARROZ', categoryId: 1),
    foodRecord(id: 3, name: 'Arroz %_ Á', categoryId: null),
    foodRecord(
      id: 1,
      name: 'Arroz á',
      categoryId: 2,
      expiration: CivilDate(2027, 5, 9),
    ),
  ];
  List<int> ids({
    String query = '',
    CategoryFilter category = const CategoryFilter.all(),
  }) => filterInventory(
    rows,
    query: query,
    category: category,
  ).map((r) => r.id).toList();

  test(
    'Subcadena trim/minúsculas, orden independiente de entrada y sin mutación',
    () {
      expect(ids(query: '  ARRO  '), [1, 2, 3, 4]);
      expect(ids(query: '   '), [1, 2, 3, 4]);
      expect(rows.map((r) => r.id), [4, 2, 3, 1]);
      expect(filterInventory(rows.reversed).map((r) => r.id), [1, 2, 3, 4]);
      expect(filterInventory([]), isEmpty);
      expect(ids(query: 'ausente'), isEmpty);
    },
  );

  test('No elimina tildes ni compacta espacios; % y _ son literales', () {
    expect(ids(query: 'Á'), [1, 3]);
    expect(ids(query: 'a'), [1, 2, 3, 4]);
    expect(ids(query: 'arroz integral'), isEmpty);
    expect(ids(query: 'arroz  integral'), [4]);
    expect(ids(query: '%'), [3]);
    expect(ids(query: '_'), [3]);
    expect(ids(query: '%_'), [3]);
  });

  test(
    'La caducidad tiene prioridad sobre ID; ID desempata fechas iguales',
    () {
      final unsorted = [
        foodRecord(id: 1, expiration: CivilDate(2027, 6, 1)),
        foodRecord(id: 99, expiration: CivilDate(2027, 5, 1)),
        foodRecord(id: 55, expiration: CivilDate(2027, 5, 1)),
      ];
      expect(filterInventory(unsorted).map((food) => food.id).toList(), [
        55,
        99,
        1,
      ]);
      expect(unsorted.map((food) => food.id).toList(), [1, 99, 55]);
    },
  );

  test('AND con ID, Todas y Sin categoría distinto de Otros (ID2)', () {
    expect(ids(category: const CategoryFilter.uncategorized()), [3]);
    expect(ids(category: const CategoryFilter.category(2)), [1, 4]);
    expect(
      ids(query: 'integral', category: const CategoryFilter.category(1)),
      isEmpty,
    );
    expect(ids(query: 'Á', category: const CategoryFilter.category(2)), [1]);
    expect(
      const CategoryFilter.all(),
      isNot(const CategoryFilter.uncategorized()),
    );
    expect(const CategoryFilter.category(2), const CategoryFilter.category(2));
  });

  test('Resumen cinco registros 2/2/1 cuenta registros, no cantidades', () {
    final today = CivilDate(2027, 5, 10);
    final foods = [
      for (final (index, delta) in [-2, -1, 0, 3, 4].indexed)
        foodRecord(
          id: index + 1,
          expiration: today.addDays(delta),
          quantity: Quantity.parse(
            index.isEven ? '999999,999' : '0,001',
            unit: QuantityUnit.values[index],
          ),
        ),
    ];
    final summary = summarizeInventory(foods, today);
    expect(
      [summary.total, summary.expired, summary.upcoming, summary.current],
      [5, 2, 2, 1],
    );
    final empty = summarizeInventory([], today);
    expect(
      [empty.total, empty.expired, empty.upcoming, empty.current],
      [0, 0, 0, 0],
    );
  });

  test('Resumen evalúa extremos civiles sin sumar hoy+3 ni desbordar', () {
    final first = CivilDate(1, 1, 1);
    final last = CivilDate(9999, 12, 31);
    final foods = [
      foodRecord(expiration: first),
      foodRecord(id: 2, expiration: last),
    ];
    final atFirst = summarizeInventory(foods, first);
    expect([atFirst.expired, atFirst.upcoming, atFirst.current], [0, 1, 1]);
    final atLast = summarizeInventory(foods, last);
    expect([atLast.expired, atLast.upcoming, atLast.current], [1, 1, 0]);
  });
}
