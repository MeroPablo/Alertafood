# Arquitectura propuesta — AlertaFood Android

**Estado: diseño de Fase 1 aceptado, no implementado.** El usuario aceptó el conjunto [PT-01 a PT-04 y sus límites](decisiones-fase-1.md). La redacción de propuestas y alternativas se conserva como trazabilidad; la resolución de versiones, compatibilidad y POC T-01/T-02 siguen pendientes y no se autoriza ejecutarlas todavía.

## 1. Objetivos y alternativas

Aplicación local, sin cuentas obligatorias, backend ni API remota. SQLite es la fuente de verdad. Separar presentación, reglas de negocio y adaptadores del dispositivo; mantener el dominio testeable sin Flutter ni reloj real.

Recomendación: **feature-first pragmática**, repositorios e inyección con Riverpod sin generación de código, navegación GoRouter. Alternativa evaluada: `ValueNotifier`/`ChangeNotifier`, constructores y `Navigator` del SDK, con menos paquetes pero coordinación manual de consultas, errores y entrada desde notificaciones. No se introducen capas vacías, repositorios genéricos ni una clase de caso de uso por cada acción trivial.

## 2. Estructura futura y responsabilidades

```text
mobile/
├── android/                    # Integración y permisos Android, no backend
├── lib/
│   ├── main.dart
│   ├── app/                    # Arranque, composición, router y lifecycle
│   ├── core/
│   │   ├── database/           # Conexión, esquema, migraciones
│   │   ├── notifications/      # Planificador, worker y adaptador de plataforma
│   │   ├── time/               # Fecha civil y reloj sustituible
│   │   ├── theme/
│   │   └── widgets/            # Solo componentes realmente compartidos
│   └── features/
│       ├── dashboard/presentation/
│       ├── foods/
│       │   ├── domain/
│       │   ├── data/
│       │   └── presentation/
│       ├── categories/
│       │   ├── domain/
│       │   ├── data/
│       │   └── presentation/
│       └── alerts/presentation/
├── test/
└── integration_test/
```

Es propuesta; estas carpetas no se crean durante Fase 1. Las pantallas llaman controladores, los controladores repositorios/servicios y estos adaptadores SQLite o Android. Dashboard y Alertas reutilizan consultas del inventario, sin duplicar datos ni cálculo de caducidad.

| Contrato propuesto | Responsabilidad |
| --- | --- |
| `FoodRepository` | Alta, consulta por ID/lista, edición y eliminación; resultados tipados |
| `CategoryRepository` | Catálogo, creación, renombrado y eliminación conservando alimentos |
| `CivilClock` | Instante UTC, fecha civil local y zona del dispositivo; reemplazable en pruebas |
| `ExpirationPolicy` | Diferencia calendario y estados exclusivos: negativo / 0–3 / mayor que 3 |
| `Quantity` | Texto decimal validado ↔ milésimas enteras, sin conversión binaria intermedia |
| `ReminderPlanner` | Próximas 09:00 locales y elegibilidad; función pura para fechas y horarios |
| `ReminderReconciler` | Pendientes, permisos, generación de trabajos, cancelación y fallos parciales |
| `DailyReminderWorker` | Entrada headless que consulta inventario actual y publica un aviso agrupado si procede |

Dominio no importa SQL, widgets o plugins. El worker no depende de un widget, `BuildContext` ni contenedor global de Riverpod: crea un grafo mínimo de dependencias con la misma BD y reglas.

## 3. Datos, reloj y estado de interfaz

- Fechas de caducidad/entrada civiles `YYYY-MM-DD`; timestamps técnicos UTC. Diferencia de ordinales de fechas, no `Duration.inDays` entre medianoches locales con cambios de horario.
- Cantidad exacta como entero de milésimas; esquema y límites en [base-datos.md](base-datos.md). No persistir estados o días que envejecen al cambiar el reloj.
- Alta/edición de alimento guarda `reminder_from_date`, la primera fecha de aviso permitida según el corte de las 09:00 al confirmar la escritura. Es metadato de planificación, no un estado de caducidad. La lista de próximos lo ignora; el worker sí lo comprueba para no incluir cambios de después de las09:00 en un aviso retrasado de hoy.
- En primer plano, temporizador hasta siguiente medianoche y verificación al retomar; volver a programar el temporizador tras cambios detectados de hora/zona. No sumar 24 horas para hallar las próximas 09:00.
- Consultas: cargando, datos —incluido vacío— y error. Escrituras: validando, guardando, guardado, fallo de datos o guardado con recordatorios pendientes.
- Errores tipados de validación, conflicto, no encontrado, almacenamiento y programación. No convertir fallos en vacíos ni reintentar un CRUD confirmado al reintentar solo recordatorios.
- Invalidar vistas dependientes después de commit. Guardar y marcar revisión pendiente en una misma transacción; efectos Android posteriores, sin transacción distribuida ficticia.

## 4. Dependencias candidatas y compatibilidad

Consulta de metadatos públicos de pub.dev realizada durante este diseño, **2026-12-01**. Son versiones observadas para evaluar, no instaladas, no lockfile y no garantía de resolución conjunta. Flutter observado 3.50.1 / Dart 3.14.0.

| Candidato observado | Versión | Restricción SDK declarada observada | Justificación |
| --- | --- | --- | --- |
| `sqflite` | 2.4.6 | Dart ^3.12; Flutter ≥3.44 | SQLite Android y migraciones |
| `path` | 1.9.1 | Dart ^3.4 | Construcción de ruta de BD |
| `flutter_riverpod` | 3.5.0 | Dart ^3.12; Flutter ≥3.0 | Estado e inyección testeables, sin generadores |
| `go_router` | 18.1.5 | Dart ^3.12; Flutter ≥3.44 | Rutas por ID y entrada desde aviso |
| `flutter_local_notifications` | 23.0.4 | Dart ^3.12; Flutter ≥3.44 | Canal, permiso y publicación local desde callback |
| `timezone` | 0.11.2 | Dart ^3.10 | Aritmética de próximas 09:00 en zona local |
| `flutter_timezone` | 5.1.1 | Dart ≥3.4 <4; Flutter ≥3.22 | Obtener zona del dispositivo, sin ubicación |
| `workmanager` | 0.10.10 | Dart ≥3.5 <4; Flutter ≥3.38 | Trabajo persistente Android sin abrir la app; adicional justificado por RF-10 |
| `intl` | 0.20.3 | Dart ^3.9 | Formato español, no análisis financiero mediante double |
| `flutter_lints` | 6.0.0 | Dart ^3.8 | Análisis estático en desarrollo |

También se proponen `flutter_localizations`, `flutter_test` e `integration_test` del SDK. El pubspec local de `flutter_localizations` observado declara `intl: ^0.20.3`. No se añaden clientes HTTP, Firebase, fuentes remotas, `path_provider`, mock frameworks o SQLite de escritorio sin necesidad demostrada. Dependencias transitivas para otros sistemas no implican crear ni soportar esas plataformas.

Fuentes de metadatos: API `https://pub.dev/api/packages/<nombre>` para cada fila. Antes de usar candidatos, revisar documentación nativa de sus versiones, licencias, mantenimiento y dependencias transitivas. El SDK Dart satisface nominalmente los rangos observados; eso **no demuestra** compatibilidad entre paquetes ni configuración Android.

**Puerta técnica T-01:** en una futura tarea autorizada, resolver versiones, crear `pubspec.lock` y comprobar minSdk, compileSdk/targetSdk, AGP, Gradle, JDK, desugaring y requisitos de plugins. API 26 como mínimo y SDK 36 de compilación son objetivos propuestos, no garantías. JBR 25 de Android Studio funcionó con doctor, pero Gradle/AGP deben soportarlo; si no, proponer JDK compatible sin cambiar Java global ni instalar automáticamente.

## 5. Avisos: estrategia recomendada y alternativa descartada

El usuario aprobó horario objetivo diario 09:00 y un solo grupo con elegibilidad 0–3. **No se promete puntualidad absoluta, ejecución diaria garantizada ni exactamente una vez.**

Alternativa evaluada: preprogramar un aviso por fecha a 30 días y renovar un horizonte. Un texto/count fijo puede quedar obsoleto si el sistema entrega tarde o cambian los datos; necesita un guard adicional y mucha conciliación. No se recomienda como línea base sin ese guard.

**PT-04 propone trabajo persistente WorkManager de una ejecución para cada próxima fecha local a las 09:00, más mantenimiento periódico único.** El callback consulta SQLite antes de mostrar mediante el adaptador de notificación. Evita snapshots de nombres o avisos repetidos estáticos.

### Ciclo de planificación y ejecución

1. Consultar permiso/canal, zona, reloj, revisión y generación actuales. Objetivo: próximas 09:00 civiles; después de esa hora, mañana. Propuesta PF-06 permite el aviso pendiente de hoy si son exactamente las 09:00.
2. Registrar un one-off persistente con demora hasta el objetivo, sin restricciones de red/carga/dispositivo inactivo. Su demora es mínima, no alarma exacta. Nombres de instancia por fecha y generación, distintos del tipo lógico de tarea.
3. Al despertar, inicializar plugins y BD sin UI; verificar generación vigente, fecha esperada igual a fecha local actual y hora no anterior a las 09:00. Trabajo de fecha antigua: descartar, no convertirlo en aviso inmediato de otro día.
4. Consultar elegibles `[hoy, hoy+3]` sobre inventario actual, con `reminder_from_date <= fecha_objetivo`. Así un alta/edición de las10:00 no participa en el aviso de hoy aunque Android lo ejecute a las11:00. Sin permiso o participantes: no mostrar ni consumir la reclamación de entrega. Asegurar siempre el siguiente objetivo futuro.
5. En transacción corta, revalidar revisión/generación y reclamar fecha única en `notification_deliveries`. Antes de mostrar, volver a comprobar condiciones temporales y permiso. Publicar contenido genérico y acción interna Alertas; registrar resultado.
6. En todas las salidas normales —éxito, permiso denegado, cero elegibles, obsoleto o reclamado— asegurar el siguiente one-off futuro. Un cierre abrupto puede impedirlo; mantenimiento y reapertura reparan eventualmente.

El periódico único de mantenimiento, aproximadamente diario, **no muestra avisos**, no exige red y no se reemplaza al guardar cada alimento. Solo asegura la programación futura si falta; tampoco garantiza reparación en 24 horas. No sustituir un one-off válido ni cancelar al worker que se está ejecutando al encolar el siguiente: comprobar políticas únicas reales del plugin en T-02.

CRUD confirmado marca `dirty`; conciliación reprograma/cancela según inventario, sin notificación inmediata por alta/edición posterior a las 09:00. La notificación no lleva nombres ni cantidades (PF-05). Si ya está visible y no hay elegibles, se propone retirarla; tocar cualquier aviso consulta la lista actual.

### Reinicio, permisos y cambios horarios

- Recuperar permiso o detectar hora/zona: invalidar generación y revisar próximas 09:00 sin retroactividad, conforme a lo aprobado.
- PF-06 propone extender a reinicio/reapertura y saltar horarios perdidos. Verificar restauración real de trabajos del plugin y receptores Android; no asumirla automáticamente.
- `flutter_timezone` obtiene la zona, no detecta todos sus cambios por sí solo. Primero revisar capacidades de plugins; si hace falta, proponer un receptor Android mínimo para solicitar conciliación, sin duplicar las reglas ni publicar por una segunda vía.
- El callback revalida fecha/hora aunque no se haya recibido evento. Al retomar se verifica siempre. No solicitar ubicación ni contactos para detectar zona.
- Al detectar cambio de reloj/zona, la propuesta técnica rebasa los marcadores de participación a la fecha del próximo objetivo local, junto con la nueva generación y sin modificar caducidades ni reabrir fechas ya reclamadas. Esta recuperación requiere la aceptación de PF-02/PT-04 y pruebas de cambios hacia atrás/adelante.
- Force-stop, Doze y restricciones OEM pueden impedir o retrasar ejecución; Android puede exigir abrir la app tras force-stop. Mostrar esta limitación en Alertas y no pedir alarmas exactas o ignorar batería como solución predeterminada.

### Consistencia y límites inevitables

Las transacciones SQLite, generaciones y trabajos únicos reducen carreras entre UI y callbacks, pero un actor Dart no coordina automáticamente isolates/procesos. Serializar efectos de plataforma, revalidar revisiones y conciliar tras mutaciones; comprobarlo con pruebas de concurrencia.

Reclamar antes de mostrar favorece no duplicar, pero un cierre entre claim y publicación puede omitir el aviso. Propuesta: tratarlo como incierto y no repetir automáticamente; requiere aceptación en PT-04. Si falla el adaptador, informar/registrar fallo sin inventar éxito. Permiso concedido no equivale a aviso programado correctamente.

No puede garantizarse atomicidad entre borrar un alimento en SQLite y retirar un aviso del sistema. Guardar datos, marcar pendiente, cancelar/reconciliar y comunicar el fallo parcial. Un aviso visible puede quedar transitoriamente desactualizado; la entrada siempre usa inventario actual.

**Puerta técnica T-02:** POC autorizada de headless, políticas de one-off/periódico, autorreencolado, reinicio, permisos, reloj/zona, Doze, force-stop, revisión concurrente y crash antes/después de claim/show. Si no se satisface el contrato de usuario, detener el módulo de alertas y revisar la estrategia; no ampliar nativamente ni instalar otro paquete sin aprobación.

## 6. Seguridad, configuración y pruebas

Privacidad propuesta PF-10: BD interna, excluir inventario de respaldo y transferencia en lo controlable; no afirmar cifrado ni garantía universal OEM. Manifest propuesto: permiso de notificación donde corresponda y permisos/receptores normales estrictamente requeridos por trabajos/reinicio, sujetos a revisión. Sin Internet necesario en release para el negocio; no confundir permisos de depuración con los de la app entregada.

No logs de nombres, notas, inventario o identificadores personales; registrar códigos técnicos acotados. Sin secretos en código. Revisar manifest fusionado para dependencias transitivas antes del APK.

Ver [pantallas y rutas](pantallas-navegacion.md), [SQLite](base-datos.md) y [pruebas](plan-pruebas.md). Este documento no demuestra compilación, persistencia, puntualidad o funcionamiento de plugins; todavía no existe la aplicación.
