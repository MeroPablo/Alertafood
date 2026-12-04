# AlertaFood — Informe de Fase 0

## 1. Objetivo y estado

Preparar el entorno Android, las instrucciones de trabajo, los agentes y el control de versiones antes de analizar y construir la aplicación.

**Estado:** Fase 0 cerrada por aprobación del usuario en conversación. Se autorizó iniciar Fase 1 con historias de usuario y criterios de aceptación, sin publicar cambios. No se autoriza iniciar implementación ni se dan por aprobados todos los diseños de Fase 1.

Este informe resume las verificaciones realizadas durante la preparación. Las versiones, el espacio disponible y la conexión del teléfono son una fotografía del entorno comprobado, no requisitos mínimos universales ni garantías de disponibilidad futura.

## 2. Alcance confirmado

- Android exclusivamente, Flutter, Dart y SQLite.
- Persistencia local y notificaciones locales.
- Funciones principales sin conexión e interfaz en español.
- Sin backend, API remota, web ni iOS.
- Funciones futuras excluidas salvo autorización, según [DERCAS.md](../DERCAS.md).

Las instrucciones locales de [AGENTS.md](../AGENTS.md) aclaran la diferencia respecto del documento web heredado de una carpeta superior, conservando las restricciones de seguridad y publicación. No se modificó ese documento superior.

## 3. Entorno verificado

| Componente | Resultado registrado |
| --- | --- |
| Sistema | Windows 11 Home, 64 bits |
| Procesador | Intel Core i5-1135G7 |
| Memoria | Aproximadamente 8 GB de RAM |
| Virtualización | Activada en firmware; no se validó un emulador |
| Flutter | 3.50.1, canal estable |
| Dart | 3.14.0, incluido con Flutter |
| Android Studio | 2026.2.2.11, instalación por WinGet confirmada |
| Java utilizado por Flutter | OpenJDK 25.0.4.1, JBR de Android Studio |
| SDK Android | Plataforma `android-36` |
| Build-Tools | 36.0.0 |
| Platform-Tools / ADB | 37.0.3 / 1.0.41 |
| Command-line Tools | 23.0.0 |
| Licencias Android | `flutter doctor -v` informó todas aceptadas |
| Git | 2.55.0.windows.5 |
| OpenCode | 2.2.5 |
| Teléfono de prueba | TECNO BG6, Android 13, API 33, ARM64 |
| Espacio libre registrado | Aproximadamente 14,6 GiB en C: |

El teléfono fue reconocido como `device` por ADB y como dispositivo Android por Flutter. No se incluye su identificador en este documento.

Con 8 GB de RAM se priorizó el teléfono físico. No se instaló ni probó un emulador y no se liberó espacio eliminando archivos del usuario.

### Ubicaciones y configuración

| Elemento | Ubicación |
| --- | --- |
| Flutter | `%LOCALAPPDATA%\AlertaFoodToolchain\flutter` |
| SDK Android | `%LOCALAPPDATA%\Android\Sdk` |
| Android Studio | `C:\Program Files\Android\Android Studio` |
| Java de Flutter | `C:\Program Files\Android\Android Studio\jbr` |

- El `PATH` del usuario incluye Flutter `bin`, Android `platform-tools` y Command-line Tools `bin`.
- `ANDROID_HOME` apunta al SDK local.
- La configuración de Flutter apunta al SDK y al JBR de Android Studio.
- Java 8 preexistente se mantuvo intacto; no se cambió indiscriminadamente el Java global.
- Las terminales previamente abiertas pueden necesitar volver a abrirse para leer el nuevo `PATH`.

El resultado satisfactorio de `doctor` no demuestra que una aplicación con una combinación concreta de Gradle, Android Gradle Plugin y paquetes compile con ese JDK. Esa compatibilidad debe verificarse antes de la primera compilación y ajustarse solo con autorización.

## 4. Comprobaciones realizadas y límites

| Comprobación | Resultado y alcance |
| --- | --- |
| `flutter --version` y `dart --version` | Herramientas instaladas y ejecutables |
| `flutter doctor -v` | Flutter y cadena Android satisfactorios; red disponible |
| Visual Studio en `doctor` | Advertencia para desarrollar Windows; no bloqueante para Android |
| `adb devices -l` y `flutter devices` | Teléfono conectado y autorizado en la última verificación |
| Documentos Markdown | 14 secciones DERCAS, 12 requisitos funcionales y 13 secciones AGENTS comprobadas |
| Documentos Word | Conservados y legibles; no sustituidos ni eliminados |
| Perfiles de agentes | Siete archivos, modos, referencias y reglas comprobados |
| Refuerzo de permisos | 239 casos satisfactorios en simulador local; no equivalen a validar el motor real |
| Reviewer | Lectura efectiva y revisión independiente ejecutadas; sin bloqueos confirmados en el refuerzo final |
| Exclusiones Git | 19 casos comprobados con `git check-ignore`, sin crear archivos de prueba |

No se ejecutaron `flutter analyze`, `flutter test` ni pruebas funcionales de AlertaFood: todavía no existe aplicación. Tampoco se compiló un APK ni se instaló AlertaFood en el teléfono.

## 5. Organización de agentes

Los siete perfiles están en [`.opencode/agents/`](../.opencode/agents/):

| Perfil | Modo | Alcance |
| --- | --- | --- |
| `coordinador` | Principal | Organiza y delega a los seis especialistas; sin edición ni terminal |
| `analista` | Subagente | Requisitos e historias, solo lectura |
| `arquitecto` | Subagente | Diseño técnico y compatibilidad, solo lectura |
| `flutter-developer` | Subagente | Edición autorizada en `mobile/` y comandos Flutter/Dart enumerados |
| `database-developer` | Subagente | Edición autorizada en datos y pruebas; sin cambios de UI |
| `qa-tester` | Subagente | Edición autorizada de pruebas, sin cambios de producción |
| `reviewer` | Subagente | Revisión independiente, solo lectura |

### Política aplicada

- Denegación por defecto de acciones no permitidas.
- Lectura local y búsqueda de nombres de archivos permitidas; lectura directa de `.env` y `.env.*` denegada.
- Búsquedas de contenido y consultas a documentación oficial sujetas a confirmación.
- Edición limitada por rol y con confirmación para los especialistas implementadores y QA.
- Terminal denegada por defecto; excepciones concretas con confirmación para desarrollo y QA.
- Git, `gh`, intérpretes alternativos, MCP, `execute` y acceso a directorios externos sin excepciones habilitadas en estos perfiles.
- Delegación exclusiva del coordinador a los seis especialistas; sin delegación recursiva.
- Sin modelos fijados ni cambios de configuración global durante la creación y el refuerzo de perfiles.

### Riesgos residuales

1. Las reglas de herramientas no son un sandbox: tests, dependencias y compilación pueden ejecutar código o escribir archivos.
2. El permiso de `grep` se evalúa por expresión, no por ruta; su confirmación y el alcance no sensible siguen siendo necesarios. No se afirma protección transversal absoluta de secretos.
3. Los argumentos wildcard deben revisarse antes de confirmar comandos; no validan semánticamente cada argumento.
4. El simulador comprobó reglas según la semántica documentada, no el motor de permisos ni todas las configuraciones heredadas.
5. Solo el reviewer se ejecutó para estas revisiones. No se verificó individualmente el runtime de los otros seis perfiles ni se intentaron operaciones peligrosas para probar bloqueos.

Si una herramienta necesaria está bloqueada, reportar el bloqueo y solicitar la tarea o el agente adecuados. No usar scripts, terminales alternativas o delegación para eludir permisos. `flutter create` requerirá revisión de permisos y autorización específica en Fase 2.

## 6. Git local

- Repositorio inicializado en esta carpeta, rama `main`, sin commits ni remotos.
- No se añadieron archivos al staging ni se publicó contenido.
- `.gitignore` excluye configuración privada habitual, claves Android, bases de datos locales, cachés, temporales y artefactos de compilación.
- Documentos originales, perfiles, código fuente futuro y `pubspec.lock` no quedan excluidos.
- Las plantillas `.env.example` admitidas no deben contener secretos.

No hay copia remota ni historial de commits: inicializar Git no equivale a disponer de una copia de seguridad. La publicación requiere exactamente `APROBADO` y el flujo de revisión de `luis149` indicado en `AGENTS.md`. Crear o configurar un remoto es una acción aparte que necesita autorización.

## 7. Decisiones que siguen pendientes

Estas decisiones corresponden a Fase 1 y no se aprueban por documentarlas:

- Arquitectura final y separación interna de presentación, negocio y datos.
- Uso de Riverpod y GoRouter; selección y versiones de todos los paquetes.
- Tipos, restricciones, índices, migraciones y política de relaciones SQLite.
- Obligatoriedad de categoría, unidades, cantidades decimales y eliminación de categorías utilizadas.
- Criterios detallados de fechas y límites con ejemplos verificables, conservando las reglas de DERCAS.
- Hora, frecuencia, permisos y recuperación de recordatorios tras reinicios o cambios horarios.
- Tratamiento de fallos parciales entre persistencia y notificaciones.
- Política de respaldo Android y privacidad.
- Historias de usuario, pantallas, navegación y plan de pruebas.

## 8. Cierre autorizado y siguiente etapa

El usuario autorizó el cierre de Fase 0 y el inicio de la primera tarea de Fase 1 sin crear todavía `mobile/`. Ese cierre no equivale a autorizar commits, publicación o funcionalidades. La propuesta inicial de historias se registra en [requisitos.md](requisitos.md), con sus decisiones pendientes de validación.

Orden propuesto para Fase 1, una tarea a la vez:

1. Analista: historias de usuario y criterios de aceptación trazables a RF-01 a RF-12.
2. Analista y arquitecto: resolver decisiones abiertas de negocio y sus riesgos técnicos.
3. Diseño de pantallas y navegación para Android.
4. Arquitecto: propuesta de arquitectura y matriz de compatibilidad de dependencias.
5. Database Developer: propuesta de esquema SQLite y migraciones, sin datos reales.
6. QA y reviewer: revisión de diseños y criterios antes de autorizar Fase 2.

La propuesta de requisitos ya está redactada y pendiente de validación. Los entregables de arquitectura y base de datos se crearán mediante tareas aprobadas. Este informe no instala paquetes ni autoriza esos cambios.
