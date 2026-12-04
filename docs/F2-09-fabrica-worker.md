# F2-09 — Marca previa a startWork en la fábrica

## Alcance y autorización

Después de la [revisión de bytecode](F2-09-inicio-worker.md#revisión-local-posterior-antes-de-startwork), se explicó que la marca exige cambiar la configuración de arranque **solo del diagnóstico**. El usuario confirmó «si+» al precisar que se prepararía en PC sin celular, y después «sigue» para continuar las comprobaciones. No autoriza otro ensayo Android, dependencias, edición de cachés, recordatorios reales ni publicación.

Último ensayo Android1796354872028001 ya usado/limpiado, no reutilizar. Normal6C20.../RESUMED/PID28734 verificado e inventario confirmado con «SI LO VEO». Esta preparación no volvió a consultar ni modificar el teléfono.

## Implementación

- `WorkerFactoryProbe.kt`, contrato puro: acepta solo clase exacta `dev.fluttercommunity.workmanager.BackgroundWorker` y tarea propia. Lee exclusivamente `dev.fluttercommunity.workmanager.DART_TASK`, `payload_run`, `payload_stage` y `dev.fluttercommunity.workmanager.UNIQUE_NAME`, según InputDataUtils de la versión inspeccionada. No recorre Data ni decodifica payload JSON; un formato no soportado queda sin marca. Run/fase/uniqueName se validan otra vez en el logger. UniqueName ausente sigue permitido por el contrato anterior; si está presente debe coincidir.
- `ProbeWorkerFactory.kt`, adaptador Android: entrega getters de esos strings al contrato. Siempre devuelve null, incluso ante fallos de getter/logger/reloj/sink, para conservar el fallback de reflexión de WorkManager. No construye, envuelve ni reutiliza un worker. No modifica WorkerParameters, tareas ni resultados.
- `NativeProbeLog.kt`: nuevo evento **worker_factory_invoked**, scope task y fase propia; significa fábrica invocada, no instancia construida, RUNNING, startWork ni entrega. Conserva cap128, reloj UTC y muestras elapsed/uptime, filas/archivos previos y ausencia de excepciones/payload. Todos los eventos nuevos usan **schema4**. Metadata reportedWorkerStartUtcMillis sigue exclusiva de native_started positivo. Históricos schema1/2/3 no se reescriben; SQLite/outcome2/JobSnapshot1/ProcessSnapshot1/Dart no cambian.
- `F2ProbeApplication.kt`: implementa Configuration.Provider con propiedad lazy sincronizada predeterminada y una sola construcción Configuration.Builder; instala únicamente la factory. No llama WorkManager.initialize. getInstance(context) de WorkManager debe inicializar bajo demanda; el logger nullable/volatile puede estar aún indisponible sin impedir fallback. No se cambian executors, Handler, política de batería ni prioridades.
- `build.gradle.kts`: únicamente dentro del opt-in f2ProbeRun cambia el manifest debug a `src/f2Probe/AndroidManifest.xml`. Ese manifest **conserva INTERNET del debug existente**, fusiona InitializationProvider y elimina solo metadata WorkManagerInitializer. Conserva otros initializers de AndroidX Startup. El build normal sigue seleccionando `src/debug/AndroidManifest.xml` original sin cambiarlo. La selección condicional mantiene las guardas de target/defines/tareas debug previas.
- `WorkerFactoryChecks.kt`:14 checks JVM puros añadidos al runner,65 en total previstos. NativeClockChecks/ReportedStartChecks actualizan expectativas a4 sin relajar campos cerrados ni semántica del timestamp.

## Riesgos y límites

**Intervención diagnóstica:** cambia el momento/mecanismo de inicialización de WorkManager; no es la misma línea base sin cambios. Si el comportamiento varía, no atribuirlo automáticamente a la medición ni dar por corregido el problema original.

La marca es anterior a construcción/trySetRunning/salto al main executor en el bytecode inspeccionado. No separa por sí sola esas operaciones ni prueba bloqueo del main looper. Una marca anterior recogida antes de reabrir acotaría el tramo posterior; una marca ausente no prueba falta de callback (logger indisponible, cap, cola/persistencia, proceso sin ejecución u otras causas). No mezclar hora civil reportada con relojes monotónicos o UTC del host ni rellenar huecos con supuestos.

La propiedad lazy sincronizada y retirar el initializer evitan dos rutas explícitas en el diseño. **Revisión de fuente, manifiesto y bytecode no demuestra inicialización real única en un teléfono.** Tampoco los checks JVM puros ejecutan Configuration/WorkerFactory Android ni su fallback de reflexión. Eso requeriría un ensayo posterior autorizado con run nuevo.

Revisión adicional del AAR2.11.2 ya almacenado: `WorkManagerImpl.getInstance(context)` toma sLock, devuelve instancia existente o consulta Configuration.Provider del Application e inicializa bajo ese lock; initialize comprueba estado y rechaza doble inicialización explícita. La fuente propia no invoca initialize y el manifest diagnóstico retira su initializer. Evidencia `workmanager-review/WorkManagerImpl.txt`. La copia temporal classes.jar de la revisión anterior ya no estaba disponible, por lo que el primer javap no encontró la clase; se extrajo una **nueva copia** del AAR existente dentro de los artefactos, sin editar cachés ni descargar. Esto verifica la ruta estática y no su ejecución en Android.

## Historial de comprobaciones y bloqueos corregidos

Carpeta `mobile/build/f2-09/20261204-082652-worker-factory/`, run `f2_09_probe_1796390811868001` **sin instalar ni armar**. Analyze --no-pub limpio9,5s y190 pruebas Flutter --no-pub aprobadas83s. Regresión PowerShell secuencial tras terminar los comandos:128 casos aprobados, cinco suites exit0 (12+19+32+49+16), logs y `powershell-regression.json` conservados.

Primer intento Gradle offline :app:checkF2Probe **falló en compileDebugKotlin**,2m14s: unresolved reference `androidx.work`, Configuration/WorkerFactory/WorkerParameters/ListenableWorker en los dos adaptadores nuevos. **En ese intento los65 checks JVM no llegaron a ejecutarse y ambos builds no llegaron a iniciarse** por la guarda del comando. Todavía no había APK nuevo, hashes ni aislamiento empaquetado aprobados. Persisten avisos KGP/DSL/Gradle/acceso nativo previos; no se modificaron versiones para evitarlos.

El plugin declara WorkManager2.11.2 con `implementation` en su propio módulo; no expone esas clases al classpath de compilación de la app consumidora. La instrumentación anterior solo usaba tipos públicos del plugin, mientras estos adaptadores referencian directamente AndroidX WorkManager. Se propuso declarar **debugCompileOnly("androidx.work:work-runtime:2.11.2") exclusivamente dentro del opt-in**, reutilizando la versión/artefacto existentes, sin cambio de Pub/lock/runtime ni descarga. La dependencia runtime ya la aporta el plugin. **El usuario respondió «autorizo»:** se añadió esta referencia dentro de f2ProbeRun; no rutas internas de caché ni reflexión.

Tras esa aprobación se inició una segunda ejecución: checks JVM y ambos assembleDebug **con gradlew --offline**, usando el plugin Flutter y parámetros de target/arquitecturas/baseApplication/trackWidgetCreation. No se invoca pub get; esta vía permite imponer offline también a los builds, ya que el CLI Flutter build no ofrece esa opción. Se conserva el primer fallo y su reporte, sin sobrescribir APK. Los resultados de esa ejecución y la corrección adicional se describen a continuación. Esto no ejecuta automáticamente un ensayo en el teléfono.

Actualización de esa ejecución: **65 checks JVM aprobados49s** (15 base+17 looper+9 relojes+10 timestamp+14 factory); la referencia autorizada resolvió el error de compilación. El compilador señaló condiciones `== null` siempre verdaderas en los checks nuevos porque el contrato devuelve Nothing?; las llamadas/dobles y aserciones de eventos/cap/privacidad se ejecutaron, sin afirmar que esto pruebe fallback Android. Avisos KGP/DSL/Gradle previos persisten.

El primer assembleDebug offline se detuvo54s en configureCMakeDebug: CMake3.22.1 no encontrado. **Fallo de invocación del agente:** faltaban propiedades que Flutter CLI normalmente pasa (`flutter.androidSdkRoot`/`flutter.installedNdkVersions`). La revisión de FlutterPluginUtils.kt:817–871 muestra que, sin ellas, configura un build CMake sintético para provisionar NDK, aunque el NDK requerido ya esté instalado. FlutterExtension y source.properties confirman28.2.13676358 existente. No se instaló CMake/NDK ni se editó SDK/caché; una nueva llamada offline a ambos assembleDebug incluyó esas dos propiedades verificadas, sin ruta sdkmanager ni posibilidad de descargar por esa vía. Esa llamada terminó correctamente: resultados finales abajo.

Primer intento de guardar el contrato estático de fuente/XML excedió timeout10s mientras había compilaciones concurrentes y no produjo JSON; su causa no está confirmada. Repetición aislada posterior aprobó: provider/lazy únicoBuilder/sininitialize manual, remoción dirigida de metadata, Startup fusionado e INTERNET debug conservado, selección opt-in. Evidencia `initialization-source-contract.json`. Es revisión de fuente/XML, **no compilación ni validación de inicialización Android**. No se ampliaron los presupuestos del helper ni límites de tests.

No instalación, armado, ADB, inventario, paquetes ni publicación. Los APK y evidencias anteriores se conservan.

## Resultado final local: preparación comprobada

- Análisis limpio9,5s;190 Flutter83s;128 PowerShell (cinco suites exit0);65 JVM49s, incluidos14 factory. Los resultados Flutter/PowerShell de esta misma preparación no se repitieron por añadir exclusivamente la referencia de compilación Gradle; los tests Kotlin sí se ejecutaron después de esa corrección.
- Ambos builds Gradle **offline**, diagnóstico29s/normal104s, aprobados. Ninguna descarga, instalación SDK/paquete, cambio de versión ni modificación de caché/worker/SQLite/Dart. La nueva referencia debugCompileOnly autorizada aparece una sola vez dentro del opt-in; fuera de él no se añade.
- `apk-isolation-inspection.json`: AAPT2 y DEX/kernel descomprimidos confirman Application/factory/contrato/evento/campo reportado/bootstrap/run exclusivamente diagnósticos, paquete propio f2probe ausente del normal. Las cinco clases raíz de checks JVM y sus clases anidadas están ausentes de ambos APK.
- InitializationProvider, LifecycleInitializer, ProfileInstallerInitializer e INTERNET presentes en ambos manifiestos empaquetados. WorkManagerInitializer presente en normal y ausente **solo** en diagnóstico. `initialization-source-contract-final.json` comprueba una referencia compileOnly/Builder, lazy predeterminada sincronizada y ausencia de initialize manual. Es comprobación estática, no ejecución de inicialización Android.
- `local-preparation-final.json` consolida el resultado sin sobrescribir `local-preparation-status.json`, que conserva el primer fallo. Se mantienen el timeout inicial del contrato, fallo de compilación y fallo de invocación CMake como historia, no se ocultan por los resultados posteriores.

| APK conservado | SHA256 |
| --- | --- |
| notification-worker-factory-probe.apk | `040C49BC4513EBCF95175D5114F1556980362583CD46D5D9BF044D9C09056355` |
| alertafood-normal.apk | `BC285BD86CC94A4A67BD57F372C7FDC47CC94A448DACB585C45ACC5F4DF5797F` |

El APK normal recién generado **no es idéntico byte a byte** al6C20... anterior. Comparación de sus144 entradas: solo difiere `assets/flutter_assets/kernel_blob.bin`; las otras143, incluidos DEX/manifiesto/recursos/bibliotecas, coinciden en contenido. `normal-apk-entry-comparison.json` conserva hashes por entrada diferente. No se modificó código Dart, pero no se afirma equivalencia funcional del kernel nuevo ni una causa exacta de esa diferencia de compilación. El normal6C20... previamente probado/restaurado sigue conservado en la carpeta del ensayo1796354872028001; **utilizar esa copia conocida para restaurar en un futuro ensayo**, no sustituirla automáticamente por el APK nuevo. Ninguno de estos nuevos APK se instaló.

Archivos de implementación/configuración/tests afectados: build.gradle.kts, manifest diagnóstico, F2ProbeApplication, NativeProbeLog, nuevos ProbeWorkerFactory/WorkerFactoryProbe, runner y checks NativeClock/ReportedStart/nuevos WorkerFactoryChecks. Documentación: este informe, inicio-worker, F2-09, plan de pruebas y ambos README.

Run1796390811868001 aún **sin usar/instalar/armar**. La preparación local está comprobada; no la inicialización/fallback real en Android ni la causa del retraso ni entrega/T-02. Un ensayo posterior necesita autorización independiente, conservar el carácter de diagnóstico intervenido y mantener recuperación normal6C20.... Sin commit, push ni PR.
