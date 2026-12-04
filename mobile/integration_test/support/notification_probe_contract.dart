// Contrato exclusivo del fixture técnico; nunca importado por lib/main.dart.
final class NotificationProbeInput {
  NotificationProbeInput({
    required this.run,
    required this.stage,
    required this.expiresAt,
    required this.originIsolate,
  }) {
    if (!RegExp(r'^f2_09_probe_[1-9][0-9]{12,19}$').hasMatch(run) ||
        run.contains('\n') ||
        !const ['first', 'second'].contains(stage) ||
        !expiresAt.isUtc ||
        originIsolate <= 0) {
      throw const FormatException('Entrada de prueba no válida.');
    }
  }

  factory NotificationProbeInput.fromMap(Map<String, dynamic> values) {
    final run = values['run'];
    final stage = values['stage'];
    final expiry = values['expiresAt'];
    final origin = values['originIsolate'];
    if (run is! String ||
        stage is! String ||
        expiry is! String ||
        origin is! int) {
      throw const FormatException('Entrada de prueba incompleta.');
    }
    return NotificationProbeInput(
      run: run,
      stage: stage,
      expiresAt: DateTime.parse(expiry),
      originIsolate: origin,
    );
  }

  final String run;
  final String stage;
  final DateTime expiresAt;
  final int originIsolate;
  String get databaseName => '$run.db';
  String get resultName => '${run}_$stage.json';
  String get channel => '${run}_channel';
  String get uniqueName => '${run}_$stage';
  bool expired(DateTime now) => !now.toUtc().isBefore(expiresAt);
  Map<String, dynamic> toMap() => {
    'run': run,
    'stage': stage,
    'expiresAt': expiresAt.toIso8601String(),
    'originIsolate': originIsolate,
  };
  NotificationProbeInput get successor => NotificationProbeInput(
    run: run,
    stage: 'second',
    expiresAt: expiresAt,
    originIsolate: originIsolate,
  );
}
