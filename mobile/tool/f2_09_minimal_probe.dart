// Target diagnóstico manual. Nunca importado por lib/main.dart.
// Sin integration_test/flutter_test/flutter_driver. No usar flutter drive.
import 'package:material_ui/material_ui.dart';

import 'minimal_probe/minimal_probe_controller.dart';
import 'minimal_probe/minimal_probe_store.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  MinimalProbeController? controller;
  try {
    controller = MinimalProbeController(
      MinimalProbeStore(const String.fromEnvironment('F2_09_MINIMAL_RUN')),
    );
  } on FormatException {
    // Define inválido: UI explicativa, sin tocar archivos ni plugins de datos.
  }
  runApp(
    MaterialApp(
      locale: const Locale('es'),
      supportedLocales: const [Locale('es')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: controller == null
          ? const Scaffold(
              body: SafeArea(
                child: Text(
                  'Falta un identificador de prueba válido. No se accedió al inventario.',
                ),
              ),
            )
          : MinimalProbeScreen(controller: controller),
    ),
  );
}

class MinimalProbeScreen extends StatefulWidget {
  const MinimalProbeScreen({required this.controller, super.key});
  final MinimalProbeController controller;
  @override
  State<MinimalProbeScreen> createState() => _MinimalProbeScreenState();
}

class _MinimalProbeScreenState extends State<MinimalProbeScreen> {
  @override
  void initState() {
    super.initState();
    _action(widget.controller.load);
  }

  Future<void> _action(Future<void> Function() action) async {
    final pending = action();
    if (mounted) setState(() {});
    await pending;
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    return Scaffold(
      appBar: AppBar(title: const Text('Prueba mínima de avisos')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const Text(
              'Solo datos ficticios. No usa tu inventario. Un aviso genérico silencioso, '
              'demora mínima de 90 segundos y plazo de 8 minutos. Sin nuevos permisos.',
            ),
            const SizedBox(height: 16),
            Text(controller.message),
            if (controller.busy) const LinearProgressIndicator(),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: controller.canArm
                  ? () => _action(controller.arm)
                  : null,
              child: const Text('Armar prueba aislada'),
            ),
            const SizedBox(height: 16),
            const Text(
              'Después del armado sal a Inicio. No reabras ni limpies hasta que '
              'se recojan los registros externos. No descartes el aviso de prueba.',
            ),
            OutlinedButton(
              onPressed: controller.canCheck
                  ? () => _action(controller.checkAndClean)
                  : null,
              child: const Text('Verificar y limpiar prueba'),
            ),
          ],
        ),
      ),
    );
  }
}
