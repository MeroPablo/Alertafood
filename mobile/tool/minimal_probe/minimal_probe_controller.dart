// Estado puro del ensayo manual. Sin Flutter, plugins ni framework de tests.
enum MinimalProbeStatus { loading, fresh, armed, cleaned, blocked }

abstract interface class MinimalProbePort {
  Future<MinimalProbeStatus> load();
  Future<void> arm();
  Future<void> inspect();
  Future<void> cleanup();
}

final class MinimalProbeController {
  MinimalProbeController(this.port);
  final MinimalProbePort port;
  MinimalProbeStatus status = MinimalProbeStatus.loading;
  bool busy = false;
  String message = 'Comprobando solo los artefactos de este ensayo…';
  bool get canArm => !busy && status == MinimalProbeStatus.fresh;
  bool get canCheck =>
      !busy &&
      const {
        MinimalProbeStatus.armed,
        MinimalProbeStatus.blocked,
      }.contains(status);

  Future<void> load() async {
    if (busy) return;
    busy = true;
    try {
      status = await port.load();
      message = switch (status) {
        MinimalProbeStatus.fresh =>
          'Listo para armar una sola ejecución ficticia.',
        MinimalProbeStatus.armed => 'Ensayo ya armado. No volverá a encolarse.',
        MinimalProbeStatus.cleaned =>
          'Ensayo ya limpiado. No reutilizar este identificador.',
        _ => 'Artefactos incompletos. Solo se permite intentar la limpieza propia.',
      };
    } catch (_) {
      status = MinimalProbeStatus.blocked;
      message = 'No se pudo comprobar el ensayo. No se permite armarlo.';
    } finally {
      busy = false;
    }
  }

  Future<void> arm() async {
    if (!canArm) return;
    busy = true;
    try {
      await port.arm();
      status = MinimalProbeStatus.armed;
      message = 'Armado, no entrega validada. Sal a Inicio y no reabras hasta recoger evidencias.';
    } catch (_) {
      status = MinimalProbeStatus.blocked;
      message = 'El armado falló. No repetir; usa la limpieza propia.';
    } finally {
      busy = false;
    }
  }

  Future<void> checkAndClean() async {
    if (!canCheck) return;
    busy = true;
    var verified = false;
    try {
      await port.inspect();
      verified = true;
    } catch (_) {
      // Falta de resultado/permiso/plazo no se convierte en éxito.
    }
    try {
      await port.cleanup();
      status = MinimalProbeStatus.cleaned;
      message = verified
          ? 'Aserciones internas aprobadas y limpieza propia solicitada. No acredita proceso cerrado.'
          : 'Recorrido no validado. Aviso/canal propios retirados y cancelación solicitada.';
    } catch (_) {
      status = MinimalProbeStatus.blocked;
      message =
          'Limpieza incompleta. No declarar restauración ni volver a armar.';
    } finally {
      busy = false;
    }
  }
}
