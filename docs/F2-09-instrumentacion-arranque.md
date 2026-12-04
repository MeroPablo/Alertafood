# F2-09 — Instrumentación de arranque nativo/Dart

**Alcance:** preparación local inicial y posterior ensayo Android expresamente autorizado con «AUTORIZO». Ensayo finalizado, limpieza propia confirmada y APK normal nuevo restaurado/abierto; el usuario confirmó con «SI» que ve correctamente su inventario. No dependencias, permisos nuevos, inventario como fixture ni publicación. T-02 sigue pendiente.

**Estado:** preparación local comprobada (190 pruebas Flutter,55 PowerShell,15 checks JVM y2 guardas Gradle aprobados; análisis limpio). Ambos APK inspeccionados y diagnóstico excluido del normal. En Android se recogieron eventos nativos y de dispatcher, pero **sin resultados ni entrada al dispatcher antes de reabrir** durante la ventana150s. Primer resultado posted solo recogido después; sucesor cancelado al limpiar. Entrega en segundo plano no validada, causa concreta no demostrada.

## Ensayo Android autorizado y resultado

### Conexión, armado y observación

Tras preguntar expresamente por instalar/prueba aislada/recoger evidencia/restaurar sin borrar inventario, el usuario respondió **«AUTORIZO»**. Primer intento: hashes correctos, pero `adb devices` no encontró dispositivos y la consulta de reloj falló con device not found. Se detuvo antes de instalar/abrir/armar, sin crear evidencia de reloj ni reiniciar ADB/teléfono.

Tras **«LISTO»**, conexión recuperada y ambos hashes nuevamente correctos. `clock-offset-before-trial.json` guardado: teléfono adelantado entre10,94 y12,00s al medir, sin modificar relojes. Runner con run `f2_09_probe_1796311111654001`, espera manual240s y observación150s después de armado/HOME. Tras **«YA»**, marcador armed con PID28635, UTC del teléfono15:39:08.296180 y expiry15:47:08.296180. Consulta externa UTC host15:40:42.4875584 confirmó actividad propia no resumed/PID28635 vivo (`activity-at-arm-confirmation.json`). Run **ya utilizado**, no rearmar.

Muestreo adicional:3 consultas correctas UTC host15:40:57.4606210,15:41:07.5997124 y15:41:17.7695617, todas con actividad propia no resumed/PID28635 vivo. Evidencia `activity-observation.json`. Confirma esos instantes, no proceso muerto ni aviso entregado.

### Evidencia antes y después de reabrir

- `device-evidence/outcome.json`: armedtrue, observationCompletedtrue, resultsPresentBeforeReopenfalse, cleanupConfirmedtrue, normalRestoredtrue, backgroundVerifiedfalse, failureStagecollect_before_reopen. Exit1 esperado por ausencia de resultados; observación no abortada. Reloj monotónico host: armado24405ms, observación24564ms.
- `collection-01` y `collection-02`, ambas antes de reabrir: marcador armado, controller armed/scheduled, `application_started` scopebuild y `native_scheduled` phasefirst. **Sin native_started, bootstrap dispatcherEntered/taskReceived, eventos worker ni first/second JSON** en esas rondas. La segunda ronda no sustituyó la primera.
- `collection-03`, después de reabrir para limpiar: nativestartedfirst, dispatcherEntered, taskReceivedfirst y firstposted. PIDs28635;differentIsolatetrue/fila1/thousandths125/zona resuelta/successorEnqueuedtrue. No second JSON. WorkInfo firstsucceeded→succeeded y secondscheduled→cancelled al limpiar. No recorrido posted/observed completo ni aserciones UI completas acreditadas.
- Reloj **del mismo teléfono**: native_scheduledfirst elapsedRealtime268235472ms; native_startedfirst268393242ms:157770ms entre ambos puntos. Native_started UTC15:41:46.622, dispatcherEntered15:41:47.845888, taskReceived15:41:48.240620, first comenzó15:41:48.325515 y terminó15:41:48.980295; native_completed15:41:48.995. La instrumentación posterior al STARTED avanzó en segundos, sin señalar una demora larga en filas/zona/avisos dentro de ese callback.
- Eso acota el tramo observado **anterior al punto STARTED del plugin**, no distingue todavía espera de WorkManager, loader, construcción/registro del motor u otras causas previas. STARTED se emite después de varias etapas nativas; ausencia de archivos sigue siendo evidencia best effort. No demostrar que reabrir causó la ejecución ni atribuirlo a Android/OEM/plugin sin más evidencia. No hubo native_exception registrado en las rondas.
- Captura JobScheduler:15 snapshots supportedtrue. Primero job9waiting/TIMING_DELAY; segundo enumera job9 pero su estado devuelve query_failed_or_job_disappeared; siguientes13 no enumeran propios. Asociación solo por paquete, sin seguimiento continuo de IDs omitidos. No equivale a cancelación ni éxito.

### Limpieza y restauración

Marcador cleaned, cleanupFinishedok y ausencia de NotificationRecord del run confirmados por el runner. Se preservaron BD/JSON/cache técnica, sin inventario personal como fixture, uninstall ni limpieza de datos. El APK normal nuevo de hash `6C20E8761A58A3849034F613971D0BD1F1B9B974E73621EE8C892D7584AA89A5` quedó restaurado/abierto. Consulta externa final UTC host15:42:35.611925 confirmó actividad propia RESUMED/PID29354 en `normal-after-restoration.json`. **El usuario confirmó con «SI» que ve correctamente su inventario**. No repetir automáticamente.

`clock-offset-after-trial.json`: teléfono adelantado entre11,60 y12,69s al medir después. Los intervalos pre/post no autorizan asumir desfase constante; no se ajustó reloj alguno. Comparar orden de rondas y duración monotónica host; no ordenar UTC host de snapshots contra UTC del teléfono directamente. Ambos procesos PC de observación finalizaron. La equivalencia systemTemp→code_cache volvió a permitir recoger los logs Dart en este dispositivo.

## Qué observa y qué no

- `F2ProbeApplication`: handler público instalado antes de que una Activity cree el motor UI; application_started y native_scheduled recogidos en Android. Inicio del proceso **sin Activity** por un worker sigue sin probarse: PID28635 permaneció vivo.
- `NativeProbeLog`: application_started tiene **scope build/unassigned**. Estados nativos solo se asocian a tarea si coinciden taskName, run, fase y uniqueName cuando existe. Algunos eventos del plugin omiten uniqueName: se exige entonces run/fase válidos del input, sin guardar el payload. Excepciones sin asociación válida son solo build/unassigned; código cerrado, no mensaje, stack ni TaskDebugInfo completo.
- `NativeProbeFiles`: escritura fuera del looper principal mediante cola64 no bloqueante/un hilo;128 eventos máximos por logger/proceso,1024 archivos nativos por run incluidos parciales, JSON máximo4096 bytes. UUID por sesión evita colisiones tras reutilización de PID. Archivos nuevos `.pending` → rename atómico; no borrar ni sobrescribir evidencia. Cola llena, almacenamiento no disponible o cap alcanzado pueden perder eventos: best effort, nunca entrega garantizada.
- `probe_bootstrap_diagnostic.dart`: entrada síncrona del dispatcher **antes** de inicializar WidgetsFlutterBinding y antes de SQLite/plugins. Después de validar input, taskReceived se registra antes del primer diagnóstico asíncrono. Solo opt-in por define compilado. Máximo16 intentos por logger/isolate y2048 entradas de carpeta; sesión aleatoria, códigos/campos cerrados. IO síncrono corto puede alterar tiempos; un fallo se descarta sin propagar.
- Native usa UTC epoch y `SystemClock.elapsedRealtime`; Dart usa UTC y Stopwatch desde creación del logger. **No son el mismo origen monotónico**. El evento dispatcherEntered identifica el build, no la tarea: solo taskReceived valida run/fase recibidos. Otro motor/isolate no implica otro proceso.
- La API pública no expone cada etapa interna loader/constructor de motor/arranque del isolate ni confirma exactamente cuándo se arma el watchdog. Un evento STARTED ocurre en el punto donde lo emite el plugin revisado, no es prueba de entrada a `startWork` ni de aviso entregado. No modificar caché para inventar más trazas.

## Aislamiento del build

Cambios acotados en `mobile/android/app/build.gradle.kts`:

1. Sin propiedad Gradle `f2ProbeRun`, no se añaden fuentes nativas ni Application diagnóstica ni checks JVM. `lib/` y MainActivity originales no cambian.
2. Con propiedad, exige run válido, target `tool/f2_09_minimal_probe.dart`, define `F2_09_MINIMAL_RUN` exactamente coincidente y `F2_09_NATIVE_DIAGNOSTICS=true`, sin duplicados de esas claves.
3. Solo admite tareas debug explícitas (`assembleDebug`, `checkF2Probe`, `compileDebugUnitTestKotlin`). No tareas genéricas que puedan incluir release/profile. Fuentes exclusivas `src/f2Probe/kotlin`, tests `src/f2ProbeTest/kotlin`; no sabores nuevos ni cambio de applicationId.
4. Placeholder applicationName se sustituye solo para debug opt-in y el run se guarda en BuildConfig diagnóstico. El APK normal debe construirse después sin propiedad/defines y comprobar manifest **y DEX**, no solo confiar en el código Gradle.

## Archivos

- `mobile/android/app/src/f2Probe/kotlin/com/example/alertafood/f2probe/{F2ProbeApplication,NativeProbeLog,NativeProbeFiles}.kt`.
- `mobile/android/app/src/f2ProbeTest/kotlin/com/example/alertafood/f2probe/F2ProbeChecks.kt`: checks JVM sin JUnit ni paquetes nuevos; fixtures conservados bajo build/app/f2-probe-jvm-temp, nunca datos personales.
- `mobile/integration_test/support/probe_bootstrap_diagnostic.dart`, dos llamadas opt-in en `notification_probe_worker.dart` y `mobile/test/probe_bootstrap_diagnostic_test.dart`.
- `mobile/tool/f2_09_native/Invoke-MinimalProbe.ps1`: comprueba artefactos previos en code_cache/f2_09_native y recoge solo nombres propios native/bootstrap finales válidos, máximo512 por ronda. No recoge `.pending`, paths libres ni otros runs; no altera el criterio de entrega.
- `mobile/tool/f2_09_native/MinimalProbeControl.Tests.ps1`: dos casos nuevos de filtrado/cap de bootstrap. No se amplió el seguimiento de IDs desaparecidos de JobScheduler: continúa siendo una limitación independiente.

Native escribe en codeCacheDir/f2_09_native; Dart en Directory.systemTemp/f2_09_native. En este ensayo Android ambas rutas permitieron recoger eventos bajo code_cache/f2_09_native; no se garantiza equivalencia en otros dispositivos. No se cambia la BD ni la limpieza de fixtures. Los logs son caché privada best effort y pueden desaparecer con presión de almacenamiento.

## Comprobaciones y artefactos

- Formato Dart acotado a3 archivos, análisis sin incidencias y190 pruebas host aprobadas. Nuevas pruebas: contrato cerrado, scope build/task, entradas inválidas, sink/reloj fallidos, cap y guard sin define.
- 55 casos PowerShell aprobados sin ADB/dispositivo; sintaxis y guard por defecto comprobados.
- Primer intento Gradle falló por `java.util.Base64` interpretado a través de la extensión `java` del DSL: corregido usando import Base64. Segundo intento detectó selección ambigua de variantes al usar todo runtimeClasspath en JavaExec: se seleccionan ahora solo artefactos jar de Kotlin para el check puro. No se cambió ninguna versión ni se descargaron paquetes para corregirlo; Gradle se ejecuta `--offline`.
- Tercer intento: compilación Kotlin y15 checks JVM aprobaron (contrato, filtrado, concurrencia, reutilización PID/sesión, cap, clocks/sink fallidos, escritura real en fixtures JVM sin sobrescritura y destino no escribible). El empaquetado directo Gradle falló después por fallback sintético CMake3.22.1 ausente. El comando estándar Flutter resolvió el build con su configuración de NDK: **no se instaló CMake ni se cambió SDK/caché**. Advertencias de DSL/KGP de compatibilidad futura permanecen; un warning de expresión redundante en un check Kotlin no impidió la ejecución.
- Dos guardas Gradle negativas aprobadas: opt-in con `lib/main.dart` y opt-in con tarea release fueron rechazados antes de compilar. Logs `guard-normal-target.log` y `guard-release.log` junto a run.txt. Intento Flutter con la propiedad en variable de entorno no la hizo visible en este flujo; la guarda falló de forma conservadora. Se usa la opción explícita documentada por `flutter build apk --help -v`: `--android-project-arg=f2ProbeRun=<run>`; no se relaja la guarda ni se modifica el entorno persistente.
- Run **ya instalado/armado/limpiado**: `f2_09_probe_1796311111654001`; carpeta `mobile/build/f2-09/20261203-101831-native-bootstrap/`. APK diagnóstico `notification-native-bootstrap.apk`, build Flutter correcto67s, SHA256 `7BD99356C97143C26501F49A5E5AA37B14E7813992AE9012DA2C95B228AB6BED`. Manifest compilado selecciona F2ProbeApplication, compile37 y allowBackupfalse, sin permisos VIBRATE/foreground; DEX contiene F2ProbeApplication/NativeProbeLog/NativeProbeFiles y **no** F2ProbeChecksKt. Kernel Dart contiene la fuente bootstrap diagnóstica.
- APK normal **restaurado al finalizar este ensayo**, `alertafood-normal.apk` en la misma carpeta, build Flutter correcto92,8s, SHA256 `6C20E8761A58A3849034F613971D0BD1F1B9B974E73621EE8C892D7584AA89A5`. Sin Application diagnóstica en manifest, sin las tres clases diagnósticas ni checks JVM en DEX y sin fuente bootstrap en kernel Dart. Mismos min26/target36/backupfalse y permisos reducidos. `apk-isolation-inspection.json` conserva hashes/comprobaciones de ambos. El APK normal anterior FD1... permanece conservado; no es la última instalación tras este ensayo.

Esta preparación no demuestra solucionado el retraso. Cualquier instalación futura necesita autorización independiente y comprobar hashes, run no usado, permisos ya concedidos, recogida antes de reabrir y restauración normal segura. No activar recordatorios reales ni avanzar a F2-10.

## Revisión local posterior: entrega del callback al looper

Tras el siguiente «SIGUE», se revisó únicamente código y bytecode **local**, sin ADB, instalación, compilación ni ejecución nueva en Android. `javap` del JDK existente permitió comprobar el embedding realmente resuelto, no una versión web supuesta:

- Artefacto `io.flutter:flutter_embedding_debug:1.0.0-4d35714800b9266b6693a58e1225ecd7e9e45ed7`, SHA256 `1EF71782040C4ABEEE093C88FB0410414AC8FBF65A7E874F2C647C14F402DCCD`.
- Auditoría retenida en `mobile/build/f2-09/20261203-101831-native-bootstrap/flutter-loader-bytecode-audit.txt` (solo código de biblioteca, sin datos del teléfono).
- `BackgroundWorker.kt:127–131` pasa a `ensureInitializationCompleteAsync` un `Handler(Looper.getMainLooper())` ordinario. En el embedding inspeccionado, si el loader ya está inicializado, ese método **postea** el callback en el handler recibido y retorna; no lo ejecuta inline (`initialized` bytecode37, `Handler.post`46). En la otra rama utiliza un executor/Future y un handler asíncrono intermedio, pero la entrega final vuelve a postear en el handler recibido.
- Bytecode del constructor FlutterEngine: utiliza FlutterLoader/startInitialization/ensureInitializationComplete cuando corresponde y registra plugins dentro de la construcción. Por tanto, entre la entrada a `startWork` y el STARTED registrado siguen existiendo colas y operaciones nativas no observadas individualmente. No se encontró una espera explícita de Activity resumed en el método del loader revisado.
- La semántica estándar de handlers síncronos frente a barreras de sincronización ofrece una **hipótesis a medir**, no evidencia de una barrera en este ensayo. No se midió la cola/looper, no se conoce el instante real de entrada a `startWork` y no se afirma que el callback se hubiese posteado durante la ventana. Las trazas actuales no permiten distinguir esta hipótesis de espera del scheduler o construcción del motor.

La primera llamada auxiliar a javap intentó inspeccionar una clase anónima `FlutterLoader$3` que no existe en ese artefacto; no es fallo de la app. El método observado usa lambdas presentes en FlutterLoader. La auditoría posterior del propio FlutterLoader terminó correctamente. No se descargaron fuentes Android ni herramientas nuevas; sources/ del SDK no estaba instalado. Esta revisión no repitió pruebas Flutter ni modifica el resultado de las anteriores.

### Preparación de comparación posterior autorizada

El usuario autorizó posteriormente la preparación local con «AUTORIZOÇ», tras aclarar que no necesitaba conectar el teléfono. Estado de implementación/comprobaciones en [sonda del looper](F2-09-sonda-looper.md). La propuesta siguiente se conserva como motivación; no autoriza ejecución Android.

Añadir **solo al build diagnóstico** una medición acotada de mensajes propios ordinarios y asíncronos en el looper principal, con IDs de pareja, instante de envío/ejecución monotónico y scope build/unassigned. Medir ambos sin cambiar el Handler del plugin, ejecutar trabajos, forzar frames, retirar barreras ni inspeccionar/persistir mensajes ajenos. Registrar capacidad no disponible en API antiguas, límites de muestras/tiempo y cancelación de sondas; no instalar dependencias.

Archivos previstos: clases exclusivas bajo `mobile/android/app/src/f2Probe/kotlin/.../f2probe/`, contrato y checks JVM en `src/f2ProbeTest/`, filtros/pruebas de recogida solo si cambia el formato, y este informe. Sin editar caché, `lib/`, MainActivity, permisos ni configuración de WorkManager. Riesgos: observación altera tiempos, mensajes retrasados después de limpiar, pérdida best effort y confundir un evento build con tarea. Se probarían límites, orden, identidad y retrasos con relojes/colas falsos y luego ambos APK para mantener exclusión del normal. Un resultado async sin sync sería una señal a investigar, no prueba automática de una barrera específica ni de entrega. Preparar esta medición **no autorizaría otro ensayo en el teléfono**.

## Comando de reproducción local

Desde `mobile/`, usando el Flutter ya instalado:

```powershell
$flutter = "$env:LOCALAPPDATA\AlertaFoodToolchain\flutter\bin\flutter.bat"
$run = 'f2_09_probe_1796311111654001'
& $flutter build apk --debug --no-pub --target=tool/f2_09_minimal_probe.dart "--dart-define=F2_09_MINIMAL_RUN=$run" --dart-define=F2_09_NATIVE_DIAGNOSTICS=true "--android-project-arg=f2ProbeRun=$run"
```

Conservar el APK diagnóstico **antes** de construir el normal. El build normal usa `--target=lib/main.dart`, sin esos defines ni propiedad. No ejecutar builds simultáneos sobre el mismo directorio de salida. Los checks JVM se invocan desde `mobile/android/` con `gradlew.bat --offline :app:checkF2Probe`, más `-Pf2ProbeRun`, `-Ptarget` y `-Pdart-defines` (los dos defines codificados Base64, separados por coma). No agregar `assembleDebug` a la invocación directa de checks: en este entorno el empaquetado se hace mediante Flutter.
