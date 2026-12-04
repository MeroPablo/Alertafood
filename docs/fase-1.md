# Fase 1 — Paquete de análisis y diseño de AlertaFood

**Estado:** Fase 1 aceptada y cerrada. Tras revisar el resumen conjunto, el usuario respondió **«si acepto»**. Se fija la línea base de requisitos, pantallas, navegación, datos, arquitectura y objetivos de calidad; este cierre no autoriza por sí mismo Fase 2 ni publicación. Posteriormente se autorizó solo [F2-01](F2-01.md), que registra la creación de la base; las referencias siguientes describen el estado al cierre de Fase 1.

## 1. Objetivo y entregables

| Actividad DERCAS de Fase 1 | Entregable | Resultado documental |
| --- | --- | --- |
| Historias y criterios | [requisitos.md](requisitos.md) | 15 historias trazadas a 12 RF, reglas confirmadas, criterios complementarios y decisiones |
| Decisiones abiertas | [decisiones-fase-1.md](decisiones-fase-1.md) | PF-01 a PF-12, matriz de calidad y PT-01 a PT-04 para revisión agrupada |
| Pantallas | [pantallas-navegacion.md](pantallas-navegacion.md) | Siete vistas, formularios, estados, mensajes, disposición textual y accesibilidad |
| Navegación | [pantallas-navegacion.md](pantallas-navegacion.md) | Rutas, retorno Android, IDs inválidos y entrada desde notificaciones |
| Base de datos | [base-datos.md](base-datos.md) | Tablas, restricciones, relaciones, índices, consultas, transacciones y migraciones |
| Arquitectura y dependencias | [arquitectura.md](arquitectura.md) | Responsabilidades, contratos, candidatos/versiones observadas y estrategia de recordatorios |
| Aseguramiento | [plan-pruebas.md](plan-pruebas.md) | Casos funcionales, widget, SQLite, notificaciones, RNF y puertas técnicas |

Los documentos son diseño, no una aplicación, maqueta gráfica ejecutable ni scripts SQL aplicados. `mobile/` no se ha creado.

## 2. Trabajo con especialistas

- Analista: consolidó decisiones pendientes preservando las aprobaciones y trazabilidad.
- Arquitecto: propuso capas, rutas, dependencias y alternativas de recordatorios; revisó una opción simplificada de WorkManager como candidata sujeta a POC.
- Database Developer: propuso SQLite, precisión decimal, claves/índices, migraciones y registro durable de pendientes. El coordinador integró la propuesta con la estrategia de workers, sin copiar un modelo de alarmas incompatible.
- QA y reviewer: revisaron el paquete y una segunda pasada de las correcciones, con dictamen documental favorable y sin nuevos bloqueos confirmados. No ejecutaron pruebas de app inexistente.

Cada consulta especializada fue de solo lectura sobre el mismo entregable de Fase 1, sin edición concurrente. El coordinador integra los documentos y conserva el control de aprobación.

## 3. Decisiones relevantes y límites

La propuesta mantiene Flutter/Dart/SQLite, categorías y cantidades aprobadas y fecha local. Recomienda Riverpod y GoRouter, cantidad como entero de milésimas y una notificación agrupada generada a partir de SQLite actual, no a partir de un texto repetido obsoleto.

La estrategia de segundo plano incluye WorkManager por continuidad sin abrir la aplicación. Su ejecución es aproximada: no garantiza publicar todos los días a las 09:00. Evitar duplicados ante una entrega incierta puede omitir un aviso. **La estrategia y sus límites están aceptados como diseño**; versiones, APIs, compatibilidad y comportamiento real se comprobarán en T-01/T-02 antes de integrar alertas. No hay autorización de instalación implícita.

Las versiones se consultaron en metadatos públicos; no se ejecutó resolución de paquetes ni compilación nativa. La compatibilidad JDK/Gradle/AGP y el callback headless son puertas de Fase 2, no pruebas superadas.

No hay base de datos del usuario ni migraciones reales. No se crean cuentas, nube, API remota, permisos de ubicación/contactos, funciones de pago, exportación o iOS/web.

## 4. Revisión y aceptación

Comprobaciones realizadas sobre los ocho documentos nuevos o actualizados de esta tarea:

- 49 enlaces locales válidos y bloques de código delimitados correctamente.
- 15 historias trazadas a los 12 requisitos funcionales.
- 49 casos de prueba diseñados: 23 funcionales, 20 de notificaciones y 6 de presentación/navegación; todos **no ejecutados**.
- QA detectó casos de categorías, equivalencia decimal, secuencia diaria y frontera09:00 que se añadieron al plan.
- Reviewer detectó el riesgo de incluir un alta10:00 en un worker09:00 retrasado hasta11:00. Se corrigió el diseño con `reminder_from_date`, sin ocultar el alimento en UI, y se añadió N-18. La segunda revisión consideró resuelto el hallazgo documental.
- No se creó `mobile/`, no se instalaron paquetes, no se añadieron archivos al staging, no hay commits ni remotos.

Los resultados anteriores validan documentación y cobertura, no el motor SQLite, los plugins ni la ejecución Android. Las pruebas funcionales, SQLite, widgets, rendimiento y Android del plan siguen **no ejecutadas**; T-01 y T-02 siguen pendientes.

La aceptación del conjunto de [decisiones](decisiones-fase-1.md) cierra Fase 1 como línea base, sin excepciones comunicadas. Si una prueba técnica obliga a cambiar una decisión aceptada, presentar impacto y solicitar aprobación antes de modificarla. Las referencias históricas a propuestas en los documentos describen su formulación, no una falta de aprobación actual.

No confundir:

1. **Entregables de diseño redactados:** trabajo documental de esta tarea.
2. **Fase 1 aceptada:** aprobación del paquete y sus decisiones pendientes por el usuario.
3. **Fase 2 autorizada:** permiso separado para una primera tarea pequeña de implementación.
4. **Publicación:** exige exactamente `APROBADO`, rama por tarea y revisión de `luis149` según AGENTS; no hay remoto ni commits.

## 5. Plan propuesto de Fase 2 — no autorizado todavía

Una tarea a la vez, revisión y comprobaciones antes de la siguiente:

| Tarea | Responsable | Entregable y comprobación |
| --- | --- | --- |
| F2-01 | Flutter Developer | Proyecto solo Android en `mobile/`, español, estructura mínima y arranque; revisar permisos que hoy bloquean `flutter create` |
| F2-02 | Arquitecto + Flutter Developer | Puerta T-01: resolver versiones aprobadas, lockfile y compilación mínima con JDK/AGP/Gradle compatibles; sin cambios globales automáticos |
| F2-03 | Flutter Developer | Reglas puras de fecha/cantidad y pruebas de límites con reloj controlado |
| F2-04 | Database Developer | SQLite v1 e inicialización, repositorios, FK y pruebas aisladas; sin datos personales |
| F2-05 | Flutter Developer | Inventario y alta, estados/error, validaciones y persistencia comprobada |
| F2-06 | Flutter Developer | Detalle, edición y eliminación confirmada; pruebas por operación |
| F2-07 | Flutter Developer + Database Developer | Categorías y conservación de alimentos al borrar; unicidad y filtros |
| F2-08 | Flutter Developer | Búsqueda, resumen y actualización de fechas; pruebas de navegación |
| F2-09 | Flutter Developer + QA | Puerta T-02: POC de worker, entrega local, permisos, reencolado, reinicio y fallos parciales; revisar diseño si falla |
| F2-10 | Flutter Developer | Integrar Alertas y entrada desde notificación, solo tras validar T-02 |
| F2-11 | QA + Reviewer | Regresión y documentación del incremento; casos de dispositivo con autorización específica |

Fase 3 seguirá dedicada a pruebas integrales y correcciones; Fase 4 a entrega/APK. Aquí no se ejecuta ninguna de esas tareas ni se afirma que existen sus resultados.
