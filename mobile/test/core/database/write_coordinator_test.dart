import 'dart:async';

import 'package:alertafood/core/database/write_coordinator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('FIFO compartida entre dos instancias para la misma clave', () async {
    final first = WriteCoordinator();
    final second = WriteCoordinator();
    final gate = Completer<void>();
    final events = <String>[];
    final a = first.runKeyed('fifo', () async {
      events.add('a empieza');
      await gate.future;
      events.add('a termina');
      return 1;
    });
    final b = second.runKeyed('fifo', () async {
      events.add('b');
      return 2;
    });
    final c = first.runKeyed('fifo', () async {
      events.add('c');
      return 3;
    });
    expect(events, ['a empieza']);
    expect(first.pendingKeyCount, 1);
    gate.complete();
    expect(await Future.wait([a, b, c]), [1, 2, 3]);
    expect(events, ['a empieza', 'a termina', 'b', 'c']);
    expect(second.pendingKeyCount, 0);
  });

  test(
    'una excepción se propaga y libera al siguiente sin reintentar',
    () async {
      const coordinator = WriteCoordinator();
      final gate = Completer<void>();
      final failure = Exception('Fallo ficticio');
      var attempts = 0;
      final first = coordinator.runKeyed<int>('failure', () async {
        attempts++;
        await gate.future;
        throw failure;
      });
      final rejected = expectLater(first, throwsA(same(failure)));
      final next = coordinator.runKeyed('failure', () async => 42);
      gate.complete();
      await rejected;
      expect(await next, 42);
      expect(attempts, 1);
      expect(coordinator.pendingKeyCount, 0);
    },
  );

  test('rutas distintas avanzan independientemente', () async {
    final first = WriteCoordinator();
    final second = WriteCoordinator();
    final gate = Completer<void>();
    final blocked = first.runKeyed('independent-a', () async {
      await gate.future;
      return 'a';
    });
    try {
      final independent = second.runKeyed('independent-b', () async => 'b');
      expect(await independent.timeout(const Duration(seconds: 2)), 'b');
      expect(first.pendingKeyCount, 1);
    } finally {
      gate.complete();
      await blocked;
    }
    expect(second.pendingKeyCount, 0);
  });

  test(
    'limpia claves finalizadas incluso si la acción lanza sincrónicamente',
    () async {
      const coordinator = WriteCoordinator();
      for (var index = 0; index < 10; index++) {
        expect(
          await coordinator.runKeyed('cleanup-$index', () async => index),
          index,
        );
        expect(coordinator.pendingKeyCount, 0);
        await expectLater(
          coordinator.runKeyed<void>('cleanup-$index', () {
            throw StateError('Fallo síncrono ficticio');
          }),
          throwsStateError,
        );
        expect(coordinator.pendingKeyCount, 0);
      }
    },
  );

  test(
    'rechaza escrituras anidadas de igual o distinta clave sin deadlock',
    () async {
      final outer = WriteCoordinator();
      final inner = WriteCoordinator();
      await outer.runKeyed('nested-a', () async {
        await expectLater(
          inner.runKeyed('nested-a', () async => 1),
          throwsStateError,
        );
        await expectLater(
          inner.runKeyed('nested-b', () async => 2),
          throwsStateError,
        );
        expect(outer.pendingKeyCount, 1);
      });
      expect(inner.pendingKeyCount, 0);
      expect(await inner.runKeyed('nested-a', () async => 3), 3);
    },
  );
}
