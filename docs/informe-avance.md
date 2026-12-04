# Informe general de avance — AlertaFood

**Fecha de corte:** 1 de diciembre de 2026.  
**Estado:** Fase 2 en desarrollo; F2-01, F2-02 y F2-03 completadas.  
**Finalidad:** consolidar el trabajo realizado, sus comprobaciones y los pendientes, sin confundir diseño aprobado con funcionalidades implementadas.

## 1. Resumen ejecutivo

AlertaFood cuenta con entorno de desarrollo preparado, requisitos y diseño aceptados, una base Android compilada e instalada en un teléfono y reglas de fechas y cantidades implementadas y probadas.

El usuario confirmó que ve la pantalla inicial en su TECNO BG6. La última suite ejecutada aprobó **16 pruebas** y el análisis estático terminó sin incidencias.

**Todavía no se pueden registrar ni administrar alimentos desde la aplicación.** No hay SQLite, inventario, formularios ni notificaciones implementados. El siguiente incremento propuesto es F2-04, almacenamiento local, y requiere autorización independiente.

## 2. Objetivo y alcance acordados

La aplicación permitirá administrar alimentos del hogar, consultar sus fechas de caducidad y recibir recordatorios locales para reducir el desperdicio.

- Plataforma inicial: exclusivamente Android.
- Tecnologías: Flutter, Dart y SQLite.
- Interfaz en español y operación local de las funciones principales.
- Funciones previstas: registro, consulta, edición, eliminación, categorías, búsqueda, resumen y alertas.
- Fuera del alcance inicial: iOS, web, backend, API remota, nube, escaneo de códigos, reconocimiento de imágenes e inventarios compartidos.

Se trabaja por tareas pequeñas siguiendo DERCAS: definir, especificar, revisar, construir, asegurar y documentar. La aceptación de un diseño no autoriza por sí misma instalaciones, implementación ni publicación.

## 3. Fase 0 — Preparación del proyecto

**Estado: cerrada con aprobación del usuario.**

### Herramientas y entorno

| Componente | Versión o condición verificada |
| --- | --- |
| Flutter | 3.50.1 |
| Dart | 3.14.0 |
| Android Studio | 2026.2.2.11 |
| Android SDK / Build-Tools | Plataforma 36 / 36.0.0 |
| Java utilizado por Flutter | JBR de Android Studio, versión 25 |
| ADB | Disponible y utilizado con el teléfono autorizado |
| NDK requerido para compilar | 28.2.13676358, instalado posteriormente en F2-02 |
| Teléfono de prueba | TECNO BG6, Android 13, API 33 |

Se verificaron las licencias Android y el reconocimiento del teléfono. Se priorizó el dispositivo físico; no se instaló ni validó un emulador. La advertencia de Visual Studio para Windows no impide el desarrollo exclusivo de Android.

### Organización y seguridad

- Se prepararon las versiones Markdown de `AGENTS.md` y `DERCAS.md`, conservando los originales Word.
- Se configuraron siete perfiles: coordinador, analista, arquitecto, Flutter Developer, Database Developer, QA y reviewer.
- Se definieron permisos por rol y restricciones de edición, terminal y publicación.
- Se inicializó Git local y se preparó `.gitignore` para excluir secretos habituales, bases locales, claves de firma, cachés y artefactos generados.
- Las comprobaciones de reglas de permisos no se presentan como garantía absoluta de aislamiento.

Referencia: [informe de Fase 0](fase-0.md).

## 4. Fase 1 — Análisis y diseño

**Estado: aceptada y cerrada.** El usuario aceptó el conjunto de decisiones con «si acepto».

### Entregables realizados

- 15 historias de usuario trazadas a los 12 requisitos funcionales.
- Criterios de aceptación y reglas de negocio.
- Diseño de siete vistas y navegación Android.
- Arquitectura modular por responsabilidades.
- Diseño de SQLite, relaciones, restricciones, consultas y migraciones no destructivas.
- Estrategia de recordatorios locales y recuperación ante fallos parciales.
- Plan de pruebas funcionales, de presentación, persistencia y notificaciones.
- Objetivos de accesibilidad, rendimiento y usabilidad.

### Decisiones aceptadas

| Tema | Decisión |
| --- | --- |
| Caducidad | Caducado antes de hoy; próximo entre 0 y 3 días; vigente después de 3 días |
| Fechas | Días calendario locales, validación gregoriana estricta |
| Cantidad | Positiva, hasta tres decimales, coma o punto, sin redondeo silencioso |
| Rango de cantidad | 0,001 a 999999,999 inclusive |
| Unidades | `unidad`, `g`, `kg`, `ml`, `L` |
| Categoría | Opcional; eliminación conserva los alimentos |
| Arquitectura | Dominio separado de interfaz y adaptadores; Riverpod y GoRouter como diseño aceptado |
| Recordatorios | Un aviso agrupado con objetivo a las 09:00 locales; estrategia WorkManager de ejecución aproximada |

Android puede retrasar u omitir trabajos de segundo plano. No se promete puntualidad absoluta ni entrega exactamente una vez. Las dependencias y el comportamiento real de recordatorios siguen sujetos a validación técnica futura.

Referencias: [Fase 1](fase-1.md), [requisitos](requisitos.md), [decisiones](decisiones-fase-1.md), [arquitectura](arquitectura.md), [pantallas](pantallas-navegacion.md), [base de datos](base-datos.md) y [plan de pruebas](plan-pruebas.md).

## 5. F2-01 — Base Flutter exclusivamente Android

**Estado: completada.**

Se creó el proyecto en `mobile/`, con:

- Arranque mediante `AlertaFoodApp`.
- Pantalla de bienvenida en español, sin simular un inventario existente.
- Tema compartido con semilla verde.
- Área segura, ancho acotado y desplazamiento para horizontal y texto ampliado.
- Etiqueta Android `AlertaFood` y mínimo API 26.
- Identificador provisional `com.example.alertafood`.

La estructura separa arranque, composición, tema y presentación. El identificador y la firma de depuración no constituyen configuración definitiva de distribución.

Referencia: [F2-01](F2-01.md).

## 6. F2-02 — Validación técnica, APK y prueba en teléfono

**Estado: completada para la base y sus dependencias actuales.**

### Dependencias iniciales

Se resolvieron las dependencias de Flutter, localizaciones y pruebas del SDK, además de `material_ui` 1.12.0 y `flutter_lints` 6.0.0, con sus transitivas. Se generó el lockfile real. No se instalaron todavía paquetes de negocio para SQLite, Riverpod, GoRouter o WorkManager.

### Incidencias corregidas

| Incidencia | Trabajo realizado y resultado |
| --- | --- |
| Importación ambigua de localizaciones | Se retiró el import redundante y se comprobó la traducción Material «Cerrar» |
| NDK requerido ausente | Se instaló la versión 28.2.13676358 con autorización; la CLI Android actual resolvió la instalación que fallaba con `sdkmanager` de compatibilidad |
| AAPT2 no iniciaba dentro de Gradle | Se comprobó que AAPT2 funcionaba directamente y que el runtime estaba presente; se redujeron recursos y concurrencia solo en el proyecto y el siguiente build pasó |

La mitigación local de Gradle utiliza heap de 2 GiB, metaspace de 768 MiB, caché de código de 128 MiB, un trabajador, paralelismo desactivado y Kotlin en proceso. No se reinstaló el runtime ni se borraron cachés a ciegas. El build exitoso confirma que la configuración funcionó, pero no prueba causalidad definitiva del fallo anterior.

### Resultados y artefacto

- `flutter analyze --no-pub`: sin incidencias.
- `flutter test --no-pub`: dos pruebas widget aprobadas en esta tarea.
- `flutter build apk --debug --no-pub`: correcto en el tercer intento, 92,3 segundos.
- APK: `mobile/build/app/outputs/flutter-apk/app-debug.apk`.
- Tamaño observado: 150,56 MiB; es debug y contiene varias arquitecturas.
- Versión: 0.1.0, código 1; mínimo API 26 y target API 36.
- SHA256 registrado: `38357A5702E54B8534C72B2AEDD420D23A08693BD6545E2A0A571342CF02B150`.

### Instalación autorizada

Tras «AUTORIZO INSTALAR Y ABRIR LA APP», se verificó el hash y la ausencia previa del paquete, se instaló sin reemplazar otra app y se abrió por ADB:

- Instalación: `Success`.
- Apertura de `MainActivity`: `Status: ok`.
- Proceso activo y actividad en primer plano confirmados.
- Confirmación visual del usuario: **«SI LA VEO»**.

No se borraron datos ni se modificaron ajustes del teléfono. La confirmación corresponde a la bienvenida, no a inventario, persistencia, accesibilidad completa ni notificaciones.

Referencia: [F2-02](F2-02.md).

## 7. F2-03 — Reglas puras de fechas, caducidad y cantidades

**Estado: implementada y comprobada con autorización del usuario.**

### Componentes de producción

| Archivo | Responsabilidad |
| --- | --- |
| `mobile/lib/core/time/civil_date.dart` | Fecha gregoriana estricta entre 0001 y 9999; formato `YYYY-MM-DD`, igualdad, comparación y aritmética por ordinales |
| `mobile/lib/features/foods/domain/expiration_policy.dart` | Evaluación con fecha actual explícita; días restantes, estado y mensaje español |
| `mobile/lib/features/foods/domain/quantity.dart` | Parseo y formato exactos de cantidades en milésimas enteras, con unidad obligatoria |

### Comportamiento implementado

- Fechas imposibles y formatos no canónicos rechazados, sin normalización silenciosa.
- Cálculo civil sin restar medianoches locales, evitando depender de duraciones de 23 o 25 horas.
- Estados excluyentes: caducado, próximo y vigente.
- Mensajes «Venció hace 1 día», «Vence hoy» y «Vence en N días», con plural correcto.
- Fechas pasadas permitidas por el dominio; la advertencia visual del formulario sigue pendiente.
- Cantidades entre 1 y 999999999 milésimas, equivalentes a 0,001–999999,999 unidades.
- Coma o punto como separador decimal; sin `double` ni redondeo.
- Rechazo de cero, negativos, signos, exponentes, separadores mixtos, agrupaciones de miles y exceso de decimales.
- Unidad obligatoria, sin conversiones implícitas entre unidades.
- Formato canónico con coma y sin ceros fraccionarios innecesarios.

Ejemplo: `1.125` representa 1 unidad y 125 milésimas, no 1125 unidades. Se admiten ceros iniciales y se recortan espacios extremos en cantidades; las fechas requieren formato exacto sin recorte.

### Pruebas y revisiones

Se añadieron tres archivos de pruebas con **14 pruebas nuevas**: seis de fecha civil, tres de caducidad y cinco de cantidad.

La cobertura incluye límites −1/0/1/2/3/4 días, cambios de mes y año, bisiestos 1900/2000/2024/2100, extremos del calendario, fechas inválidas, independencia de la hora, cantidades mínimas/máximas, formatos inválidos y reversibilidad de las fracciones en las cinco unidades.

| Comprobación más reciente | Resultado registrado |
| --- | --- |
| Formato acotado a los seis archivos nuevos | Aplicado; verificación posterior sin cambios |
| `flutter analyze --no-pub` | `No issues found!` |
| `flutter test --no-pub` | **16 pruebas aprobadas: 14 nuevas y 2 widget existentes** |
| Revisión estática de QA y reviewer | Sin defectos bloqueantes confirmados |

Los especialistas revisaron en solo lectura; las ejecuciones de herramientas corresponden al coordinador. No se verificaron cambios reales de zona DST en dos zonas distintas, por lo que el caso integral F-13 sigue parcialmente cubierto.

No hubo nuevas dependencias, cambios de pantallas, build ni reinstalación en F2-03. Las reglas aún no están conectadas a la aplicación visible.

Referencia: [F2-03](F2-03.md).

## 8. Estado funcional consolidado

| Elemento | Estado al corte |
| --- | --- |
| Entorno Android | Preparado y verificado |
| Análisis y diseño | Aceptados |
| Base Flutter Android | Implementada |
| APK debug de la base | Compilado y verificado |
| Instalación y bienvenida en teléfono | Confirmadas |
| Reglas de fecha y caducidad | Implementadas y probadas |
| Reglas de cantidades exactas | Implementadas y probadas |
| SQLite y repositorios | Diseñados, no implementados |
| Inventario y formularios | Pendientes |
| Categorías en la app | Pendientes |
| Búsqueda y resumen | Pendientes |
| Recálculo de interfaz al retomar o cambiar de día | Pendiente |
| Notificaciones y permisos asociados | Pendientes |
| Pruebas integrales de persistencia y notificaciones | Pendientes |
| Rendimiento release, TalkBack y usabilidad completa | No demostrados |
| Versión final de distribución | No preparada |

No se asigna un porcentaje global: las tareas tienen complejidad diferente y no existe una estimación validada que permita calcularlo con rigor.

## 9. Próximos pasos propuestos

1. **F2-04:** SQLite v1, inicialización, categorías iniciales, repositorios, integridad referencial y pruebas aisladas con datos ficticios.
2. **F2-05:** inventario y alta de alimentos, validaciones y persistencia.
3. **F2-06:** detalle, edición y eliminación confirmada.
4. **F2-07:** categorías, conservación de alimentos al borrarlas y filtros.
5. **F2-08:** búsqueda, resumen y actualización de fechas.
6. **F2-09:** prueba técnica de trabajo en segundo plano y notificaciones Android.
7. **F2-10:** integración de Alertas y entrada desde notificaciones, tras validar la prueba técnica.
8. **F2-11:** regresión y documentación del incremento.
9. Fases posteriores: pruebas integrales, correcciones y preparación de entrega.

Este informe **no autoriza F2-04 ni instalaciones de paquetes**. Antes de implementar se presentarán el alcance, archivos, riesgos y comprobaciones correspondientes.

## 10. Control de cambios y conservación

La inspección Git al preparar este informe confirmó:

- Rama local `main`, todavía sin commits.
- Sin remotos configurados.
- Archivos del proyecto sin seguimiento; sin publicación realizada.

Git inicializado no equivale a tener copia remota ni historial recuperable. Commits, push y Pull Request requieren exactamente `APROBADO`; configurar un remoto requiere autorización propia. La revisión de publicación corresponde a `luis149` según las instrucciones del proyecto.

Se mantienen los originales Word, sin eliminarlos ni sustituirlos. Los informes de fases anteriores son registros históricos: sus menciones a elementos que entonces no existían deben interpretarse según su momento, no como el estado actual.

## 11. Elaboración de este informe

Documento solicitado por el usuario y elaborado a partir de los informes, decisiones, resultados de herramientas y confirmaciones ya registrados. Se inspeccionaron las fuentes y el estado Git; no se repitieron compilaciones, pruebas Flutter ni operaciones en el teléfono para redactarlo.

El único cambio de esta tarea es crear este archivo documental. No se modifica código, no se instalan herramientas y no se inicia una nueva funcionalidad.

## 12. Conclusión

AlertaFood dispone de una base técnica comprobada y de reglas de negocio iniciales verificadas. El avance visible en el teléfono es la bienvenida; el avance interno adicional son las reglas de fechas y cantidades. La prioridad siguiente es implementar la persistencia local para poder construir después un inventario funcional, manteniendo el trabajo por etapas y la autorización del usuario.
