import '../../../core/time/civil_date.dart';

enum ExpirationStatus { caducado, proximo, vigente }

/// Resultado derivado: no se persiste porque depende de la fecha de consulta.
final class ExpirationAssessment {
  const ExpirationAssessment._(this.daysRemaining);

  final int daysRemaining;

  ExpirationStatus get status {
    if (daysRemaining < 0) return ExpirationStatus.caducado;
    if (daysRemaining <= 3) return ExpirationStatus.proximo;
    return ExpirationStatus.vigente;
  }

  String get message {
    if (daysRemaining == 0) return 'Vence hoy';
    final count = daysRemaining.abs();
    final period = count == 1 ? '1 día' : '$count días';
    return daysRemaining < 0 ? 'Venció hace $period' : 'Vence en $period';
  }
}

/// No consulta un reloj: cada evaluación requiere un hoy civil explícito.
final class ExpirationPolicy {
  const ExpirationPolicy();

  ExpirationAssessment evaluate({
    required CivilDate expirationDate,
    required CivilDate today,
  }) => ExpirationAssessment._(expirationDate.differenceInDays(today));
}
