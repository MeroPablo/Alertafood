import 'package:integration_test/integration_test_driver.dart';

/// Se conecta a una app de pruebas ya instalada y abierta manualmente.
/// Usar flutter drive --use-existing-app; no instalar ni desinstalar con Flutter.
Future<void> main() => integrationDriver(timeout: const Duration(minutes: 10));
