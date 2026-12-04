# F2-09 — Acotar entrada del worker frente al arranque Flutter

**Alcance inicial:** «AUTORIZO» después de cerrar el ensayo de estado del proceso permitió revisión local/documentación, sin ADB ni cambios de aplicación. **Autorización posterior «AUTORIZO»/«DALE»:** incorporar el timestamp solo al diagnóstico y comprobarlo localmente, incluidos APK nuevos; no teléfono, dependencias, plugin/caché ni otro ensayo Android. No causa raíz confirmada.

## Lo que la evidencia anterior no localiza

El último ensayo, run1796353191054001, conservó15 muestras del proceso con isFrozen/isPendingFreeze/cached=false y13 eventos nativos. Native_scheduled→native_started155139ms; firstposted solo recogido tras reabrir. El estado del proceso no prueba ejecución continua de sus hilos. El temporizador propio también dejó de aportar parejas nuevas. Repetir esa misma prueba sin un punto de medida adicional no distingue scheduler, espera previa a callback del loader, construcción del motor u otros bloqueos.

## Revisión local verificada

La resolución actual en `mobile/.dart_tool/package_config.json` es **workmanager0.10.10 → workmanager_android0.10.9**. Se leyó el código ya instalado de esa versión, sin cambiarlo ni descargar/actualizar paquetes:

`C:/Users/USUARIO/AppData/Local/Pub/Cache/hosted/pub.dev/workmanager_android-0.10.9/android/src/main/kotlin/dev/fluttercommunity/workmanager/`

### Orden real de BackgroundWorker.kt

| Líneas | Punto revisado |
| --- | --- |
|110–111| Entrada de `startWork()` y asignación `startTime = System.currentTimeMillis()`. |
|121–131| Loader, posible startInitialization y ensureInitializationCompleteAsync con Handler ordinario del looper principal. |
|132–161| Callback: construcción de FlutterEngine, binding del plugin y resolución de callback/task/bundle. |
|163–173| TaskDebugInfo recibe el **startTime anterior**, y recién aquí se notifica STARTED/RETRYING. |
|178–210| Ejecuta el callback Dart y después arma watchdog de inicialización30s. |
|412–421| El handshake de Dart vuelve a postear al mainHandler antes de ejecutar la tarea. |

**Dato disponible sin alterar el plugin:** `TaskDebugInfo.startTime` es Long público (`WorkmanagerDebugHandler.kt:9–16`), y el callback STARTED de esta implementación lo recibe con la hora guardada a la entrada de startWork. Antes de esta preparación, `F2ProbeApplication.kt` descartaba ese campo. La muestra UTC propia de `NativeProbeLog` sigue midiendo el registro del callback, **no la entrada del worker**; ahora el dato reportado se conserva por separado.

Por tanto, no registrar native_started antes de reabrir **no demuestra que WorkManager no hubiera entrado ya a startWork**. Tampoco demuestra que el watchdog30s haya fallado: antes de ese punto podría no estar armado. El callback STARTED tampoco localiza exactamente dónde se consumió el tramo anterior; incluye varias operaciones.

No se encontró una espera explícita a Activity resumed en MainActivity: solo extiende FlutterActivity, sin overrides propios. La [revisión previa de bytecode del loader](F2-09-instrumentacion-arranque.md#revisión-local-posterior-entrega-del-callback-al-looper) ya identificó entrega final por Handler; no se volvió a ejecutar javap ni se reinterpretó como prueba de una barrera.

### Hilos y monitores de la sonda

- AndroidMainLoopProbe tiene su propio hilo daemon con scheduleWithFixedDelay10s, aparte de los handlers sync/async.
- MainLoopProbe usa un monitor propio para start/tick/receive/stop. Su sink entra al monitor de NativeProbeLog; el logger encola persistencia a un executor separado y no espera un Future de escritura.
- En F2ProbeApplication, log.taskStatus termina y libera su monitor antes de llamar looperProbe.start. **No se encontró una inversión explícita de esos dos monitores en estas rutas revisadas.** No es prueba de ausencia de deadlock general: Handler/Flutter/JVM/OS tienen otros locks y no hay stacks ni CPU por hilo del intervalo.
- No cambiar sincronización, Handler, prioridades, WorkManager o política de batería basándose en esta inspección. Muestrear todos los stacks o modificar freezer sería otra intervención con riesgos/privacidad, no autorizada aquí.

## Preparación propuesta y autorización posterior

Guardar en **solo el diagnóstico opt-in** el `TaskDebugInfo.startTime` recibido al emitir native_started, como dato explícitamente **reportado por el plugin**, manteniendo las muestras UTC/elapsed/uptime actuales. No atribuir al SCHEDULED el significado de entrada del worker: el mismo DTO tiene otros usos/semánticas según el emisor. Un campo como `reportedWorkerStartUtcMillis` debe aparecer solo en el evento admitido y validado de la tarea/run/fase propia; valores inválidos se tratarían como dato no disponible, sin fallar ni reintentar el worker.

### Qué permitiría contrastar

- Si la hora reportada antecede ampliamente al callback nativo tardío, en esta versión hay evidencia retrospectiva de entrada a startWork anterior al punto STARTED: enfocar loader/cola/construcción/otras operaciones del tramo, **sin declarar cuál fue la causa**.
- Si ambas horas están próximas, enfocar el tramo anterior al callback sin concluir automáticamente scheduler culpable ni ausencia de bloqueo intermedio.
- Es hora civil del teléfono: no restarla de elapsedRealtime/uptime ni del UTC del PC. Cambios de reloj civil pueden invalidar una duración inferida. Si el callback nunca se recoge, **seguiría sin haber dato de entrada**, no completar el hueco con un supuesto.
- Es información recibida después, no una observación externa contemporánea ni entrega de aviso en segundo plano. No cambia las aserciones de T-02 ni convierte firstposted tras reabrir en éxito real.

### Archivos, riesgos y comprobación previstos

- `mobile/android/app/src/f2Probe/kotlin/com/example/alertafood/f2probe/{F2ProbeApplication,NativeProbeLog}.kt`: transportar/validar el campo cerrado solo en diagnóstico.
- Checks existentes y nuevos de `src/f2ProbeTest/`: fase/run/tarea ajenos rechazados, semántica solo STARTED, campo omitido si no disponible, error/fecha civil incoherente sin inferencia automática, privacidad y límites.
- Documentar versión del evento nativo si cambia el contrato; no cambiar SQLite, outcome, JobSnapshot ni paquetes. Actualizar tests que comparan el conjunto de campos sin relajar la privacidad.
- Regresión Kotlin/PowerShell/Flutter que corresponda y builds/inspección de aislamiento diagnóstico frente a normal; no instalar herramientas/paquetes. No editar Pub Cache ni Flutter SDK. Preparación local no requiere celular.

Riesgos: llamar entrada de worker a una hora con otro origen, mezclar relojes, creer que un campo retrospectivo prueba ejecución durante toda la ventana, o incluir instrumentación en el normal. La propuesta conserva el significado de dato reportado, filtrado de identidad, pruebas de contrato/aislamiento y ausencia de clasificación automática.

La revisión inicial dejó pendiente aprobar la incorporación y no ejecutó suites/builds nuevos. **El usuario respondió después «AUTORIZO» a añadir el dato y probarlo localmente, sin celular.** Implementación y estado de comprobaciones siguientes. Un ensayo posterior requiere permiso separado y run nuevo. Último normal restaurado6C20.../PID20607/hash verificados e inventario confirmado con «SI»; no se volvió a consultar ni modificar el teléfono. No hubo publicación.

## Implementación local autorizada

- `NativeProbeLog.kt` admite argumento opcional Long nullable y exporta `reportedWorkerStartUtcMillis` **solo** en native_started de tarea/run/fase/uniqueName válidos y con valor positivo. No toma el dato del payload; null/0/negativo omiten el campo sin eliminar el evento ni alterar el worker.
- `F2ProbeApplication.kt` lee TaskDebugInfo.startTime solo para TaskStatus.STARTED y lo pasa al logger. Este repite el filtro por evento. SCHEDULED, RETRYING, finalización, errores, build y looper no adquieren el nuevo campo, aunque el llamador pase un número positivo al contrato puro.
- Eventos nativos nuevos usan **schema3**; el conjunto base de campos UTC/elapsed/uptime se conserva. No cambian schema SQLite, outcome2, JobSnapshot1, ProcessSnapshot1, bootstrap Dart ni nombres de archivo. Históricos schema1/2 se conservan, sin rellenar metadata retrospectivamente.
- No se compara automáticamente con UTC del callback ni se calcula duración: un positivo futuro o muy grande se conserva como dato reportado, sin asegurar rango civil de calendario ni realizar aritmética que pueda desbordar. Un reloj civil incoherente no se convierte en causa/entrega ni provoca descarte del evento por ese campo. La validación previa de las muestras base y cap128 siguen iguales.
- Nuevos `ReportedStartChecks.kt`:10 casos JVM con metadata ficticia; el runner `F2ProbeChecks.kt` los suma a los41 existentes. `NativeClockChecks.kt` actualiza la expectativa de versión a3 sin relajar campos cerrados. Ninguna modificación de Pub Cache, Gradle, manifiesto, MainActivity, Handler, scheduler, paquetes ni código Dart.

### Resultados locales y bloqueo inicial (resuelto localmente después)

Carpeta local nueva `mobile/build/f2-09/20261203-222752-reported-worker-start/`, run `f2_09_probe_1796354872028001` **sin instalar ni armar**. Sin consultas ADB ni actividad Android en esta preparación.

Regresión PowerShell:19 ProbeCapture +32 ProcessSnapshot +49 controlador +16 JobSnapshot aprobaron (116 casos); BoundedProcess aprobó sus primeros seis casos y falló en el siguiente helper de pipe heredado, mientras había compilaciones/análisis concurrentes. No atribuir la causa a carga ni al cambio Kotlin: esa suite no usa el logger. **Regresión126 completa no aprobada en este pase**. Se conservan los fallos originales y la repetición aislada descrita abajo; no se modificaron producción, fixtures ni límites para ocultarlos.

Resultados terminados: analyze --no-pub limpio13,8s;190 pruebas Flutter --no-pub aprobadas81s;51 checks JVM offline aprobados2m35s (15 base+17 looper+9 relojes+10 metadata); builds diagnóstico94,7s y normal90,1s aprobados. Persisten avisos de compatibilidad futura KGP/DSL/Gradle/acceso nativo; no se alteró la toolchain.

Tras «DALE», diagnóstico local focalizado del caso de stderr heredado/stdout redirigido, sin cambiar helper ni tests: budget1500ms, respuesta code124/**process_timeout**, duration3603ms, text vacío; no obtuvo stream_timeout ni cumplió el margen original2800ms. Se conserva `bounded-process-diagnostic.json` en la carpeta del run local. Confirma que en esa ejecución no se alcanzó la premisa de padre terminado dentro del plazo; **no identifica cuál operación/carga/planificación lo causó** ni exonera automáticamente la disposición de handles. Los plazos no se ampliaron para ocultar el fallo. Helper descendiente finito y fixture propios esperados/retirados, sin ADB.

Repetición aislada posterior a finalizar compilaciones: **exit1**, siete líneas PASS, después IOException en `BoundedProcess.Tests.ps1:62` al retirar el fixture todavía abierto. Revisando el orden de `Check`, PASS se emite después del finally: el caso7 sí terminó y el fallo interrumpió el caso8; los tres últimos casos no se completaron. La espera finita de3500ms del finally no garantiza que el descendiente ya haya liberado el archivo en esa ejecución. No se ha identificado el propietario ni la causa exacta; no se mataron árboles de procesos. El único fixture propio residual se retiró posteriormente, sin error. Evidencia `bounded-process-isolated-result.json`. **En ese momento la preparación no estaba cerrada como totalmente aprobada:** faltaba aislar el ciclo de vida/handles del helper y la fiabilidad del plazo, sin relajar las aserciones para fabricar éxito. Otro ensayo Android requiere autorización separada.

### Aislamiento de APK verificado

`apk-isolation-inspection.json`: manifest mediante AAPT2 y lectura literal de DEX/kernel descomprimidos; Application/logger/campo reportado/bootstrap manual solo presentes en el diagnóstico, paquete f2probe ausente del normal. `apk-jvm-test-isolation.json` comprueba las cuatro clases JVM reales (incluidas MainLoopChecksKt y ReportedStartChecksKt) y sus clases anidadas ausentes de ambos DEX. No es prueba de ejecución Android.

| APK conservado | SHA256 |
| --- | --- |
| notification-worker-start-probe.apk | `08C086DFA01A3866B9AC5DB7396CD538BB9BD5F66500B9272869E38394111D9E` |
| alertafood-normal.apk | `6C20E8761A58A3849034F613971D0BD1F1B9B974E73621EE8C892D7584AA89A5` |

Normal idéntico al último APK restaurado; no se reinstaló ni se volvió a consultar el teléfono. Cambios funcionales limitados a cinco archivos Kotlin de diagnóstico/tests; documentación actualizada en este informe, F2-09, plan de pruebas y ambos README. Sin cambios en SQLite/inventario/paquetes ni commit/push/PR. Entrega en segundo plano, causa raíz y T-02 siguen sin validar.

### Actualización posterior autorizada: comprobación local completada

El usuario autorizó revisar el fallo de procesos solo en PC. Se corrigió la limpieza de fixtures en `BoundedProcess.Tests.ps1`: ahora espera al descendiente concreto con PID/hora de creación, en vez de asumir que terminó tras una espera fija; mismos presupuestos máximos de limpieza y mismos límites/aserciones de las llamadas medidas. No se modificó `BoundedProcess.psm1` ni el controlador/aplicación. Se añadieron dos casos de fallo cerrado de limpieza.

**128 casos PowerShell aprobados** (12 procesos+116 restantes); segunda ejecución aislada12/12 también aprobada. Logs y resumen en `mobile/build/f2-09/20261203-225132-host-fixture-lifecycle/`. Los fallos históricos anteriores permanecen arriba y en sus archivos; su causa exacta no se ha probado. Ver [detalle del ciclo de vida](F2-09-control-host.md#revisión-posterior-del-ciclo-de-vida-de-fixtures-solo-pc).

La preparación local del timestamp queda comprobada con análisis/190 Flutter/51 JVM/builds/aislamiento anteriores y esta regresión128; no se repitieron suites Flutter/JVM ni APK al cambiar únicamente el test del PC. **No autoriza instalar/armar el run conservado ni acredita entrega Android/T-02**. Celular e inventario intactos; sin publicación.

## Autorización posterior de ensayo Android y primer preflight

Después de explicar instalación temporal, observación y restauración normal sin desinstalar/borrar datos/modificar inventario ni activar recordatorios reales, el usuario respondió **«AUTORIZO»**. Esta autorización posterior sí permite ese ensayo acotado; no publicación ni cambios de dependencias.

Primer preflight con helper acotado: hashes de ambos APK y run conservado coinciden; salida `device-evidence/` todavía inexistente. `adb devices` devolvió **cero dispositivos autorizados**. No se instaló, abrió ni armó la prueba; tampoco se consultó el inventario. El run1796354872028001 sigue sin usar y sus APK no se recompilaron. Esperar conexión USB/depuración autorizada y revalidar conexión única/hash normal instalado antes de ejecutar el controlador. No se reinició ADB ni el teléfono.

Tras «LISTO», segundo preflight: una conexión autorizada; APK normal realmente instalado SHA2566C20... verificado por pm path/sha256sum antes de instalar. Se conservaron siete scripts/módulos del controlador en `host-controller/` y hashes coincidentes en `host-controller-hashes.json`. Se inició el runner de esa copia con el run1796354872028001, espera manual240s y observación150s; salida nueva `device-evidence/`. **Ejecución en curso; instalación/armado/limpieza/restauración pendientes del outcome**, sin declarar éxito ni reutilizar este intento. Se indicó al usuario pulsar una sola vez Armar prueba aislada y no reabrir durante la observación. No ejecutar consultas Android paralelas que interfieran ni repetir automáticamente el runner.

## Resultado del ensayo Android autorizado

El apartado anterior describe el inicio, **ya finalizado**. Run `f2_09_probe_1796354872028001` **instalado/armado/limpiado: no reutilizar**. Runner exit1 por criterio de resultado incumplido, no por fallo de recuperación: `outcome.json` schema2 tiene armed/observationCompleted/cleanupConfirmed/normalRestored=true, backgroundVerified=false, failureStage collect_before_reopen y **failureCode results_missing**.

- Observe host105925→256643ms (**150718ms**); primera recogida256650→257954ms (**1304ms**), iniciada7ms después. Segunda recogida258032→259276ms (**1244ms**); reabrir259277→260745ms (**1468ms**); restaurar268985→287623ms (**18638ms**). No timeout técnico ni hueco prolongado de recogida registrado en este outcome. No mezclar estas marcas UTC/monotónicas del PC con la hora civil del teléfono.
- Captura completada150000ms/15 muestras de proceso y15 jobs. Todas las muestras de proceso parsed, UID10208/PID27766 coincidentes, frozen/pending/cached=false, curProcState15. No evidencia de freezer en esos instantes; no excluye transiciones entre muestras, suspensión de hilos/OEM u otra causa. Identidad de inicio del proceso no recogida; mismo PID no prueba continuidad de ejecución. Job propio presente en1s y ninguno desde11s: desaparecer no acredita entrega.
- `collection-01` y `collection-02`:11 archivos cada una/9 nativos, **sin first/second ni native_started**. `collection-03`, solo después de reabrir y limpiar:33 archivos/13 nativos, firstposted, dispatcher/taskReceived y nuevo timestamp reportado. Sin second JSON; sucesor afterCancel=cancelled y cleanupFinished=ok. Marcador final cleaned y ausencia de aviso propio confirmados por el controlador.
- Firstscheduled→native_started: elapsed313411070→313565115 (**154045ms**), uptime199296696→199450740 (**154044ms**). No indica deep sleep prolongado en ese tramo, ni prueba que el proceso estuviera ejecutándose continuamente. Solo primera pareja sync/async recibida al armar; looper_stopped/deadline solo recogido después, sin nuevas parejas.

### Qué aporta el campo nuevo en este intento

Único evento con metadata: first/native_started/schema3, PID27766 y misma sesión propia. `reportedWorkerStartUtcMillis=1796357678465`; UTC propio de registro del callback `1796357678495`. Son números próximos del **reloj civil del teléfono**, no una medida monotónica de duración ni una comparación con el reloj del PC. Se conservan ambos valores sin añadir duración calculada al reporte. No hay dato de entrada en las recogidas anteriores.

En esta ejecución **no aparece evidencia reportada de entrada a startWork ampliamente anterior al STARTED tardío**. Por ello no respalda localizar los aproximadamente154s principalmente en el tramo posterior al timestamp guardado por el plugin y anterior a STARTED. La conclusión es condicional al origen del dato y estabilidad no comprobada del reloj civil; no permite elegir scheduler, binder, bloqueo de hilos u otra causa, ni excluye otras esperas. Los datos llegaron después de reabrir, no acreditan entrega en segundo plano ni convierten firstposted en éxito de T-02.

### Restauración y cierre de este ensayo

Verificación independiente posterior: SHA256 instalado `6C20E8761A58A3849034F613971D0BD1F1B9B974E73621EE8C892D7584AA89A5`, Activity propia resumed y PID28734, hostUTC `2026-12-04T04:15:14.9604611+00:00`. Evidencia `normal-restoration-verification.json`; no se leyó inventario personal. **Confirmación visual recibida:** el usuario respondió «SI LO VEO» para esta restauración, sin reutilizar la confirmación del ensayo anterior.

`trial-evidence-summary.json` conserva conteos/metadata cerrada y estados muestreados, sin derivar duración del timestamp reportado. Originales de las tres recogidas/outcome/captura intactos. Sin desinstalar, borrar datos, cambiar paquetes/worker/controlador ni activar recordatorios sobre inventario real; no commit/push/PR. No se repitieron suites locales/builds porque no cambió código. **Entrega en segundo plano, causa raíz y T-02 siguen pendientes; no repetir automáticamente.**

## Revisión local posterior: antes de startWork

Después de confirmar inventario y responder «SIGGUE», el usuario permitió continuar la revisión local/propuesta. **Sin ADB, nuevo ensayo, cambios de aplicación/configuración/plugin/cachés ni suites/builds.** Se inspeccionó bytecode con javap del AAR ya existente, extrayendo solo una copia de classes.jar a la carpeta temporal aprobada del PC.

El plugin declara `androidx.work:work-runtime:2.11.2` en su build.gradle; es la única versión hallada en la carpeta de caché inspeccionada. AAR SHA256 `7ED55D308F72D274BAD72B224D568F70AE82B968DE40AEA31465688FB5C08D5C`. No se ejecutó una resolución Gradle nueva. Evidencia local en `C:/Users/USUARIO/AppData/Local/Temp/opencode/f2-work-entry-review-c734a1e3e25e4b958746bb33cdc6d77b/`.

### Ruta comprobada en ese bytecode

| Clase/punto | Comportamiento observado |
| --- | --- |
| SystemJobService.onStartJob | Comprueba hilo principal y entrega el trabajo a WorkLauncher. Esta es la ruta JobScheduler, no prueba de que fuera la usada en el ensayo concreto. |
| WorkLauncherImpl.startWork | Encola Processor.startWork mediante executeOnTaskThread. |
| WorkerWrapper.launch/runWorker | Usa task coroutine dispatcher; crea WorkerParameters y llama WorkerFactory.createWorkerWithDefaultFallback (offset480), antes de trySetRunning (660). |
| WorkerWrapper.runWorker | Obtiene mainThreadExecutor (716), lo convierte a dispatcher y entra a withContext (770). |
| WorkManagerTaskExecutor/main executor | Handler ordinario del main looper; execute delega en Handler.post. |
| WorkerWrapper$runWorker$result$1 | Ejecuta workForeground y después ListenableWorker.startWork (offset159), dentro del contexto anterior. La sonda usa trabajos normales, no foreground. |
| BackgroundWorker.startWork | Aquí se toma el startTime ya reportado; todavía no mide la fabricación/colas anteriores. |

Esto identifica un **tramo observable pendiente anterior al timestamp actual**, no un bloqueo demostrado. La ausencia de nuevas parejas de la sonda no permite concluir una barrera sync: también faltaron callbacks async y actividad nueva del temporizador independiente. Ni desaparecer de JobScheduler ni conservar PID identifica esta ruta/causa.

### Propuesta pendiente de autorización: marca en WorkerFactory

Estado posterior: el usuario confirmó la preparación local y autorizó la referencia compileOnly existente. [Implementación y comprobaciones de la fábrica](F2-09-fabrica-worker.md) completadas localmente (190 Flutter/128 PowerShell/65 JVM/builds offline/aislamiento); no autorización de ensayo Android. La inicialización real sigue sin probar; conservar normal6C20... para restauración porque el APK normal nuevo difiere en kernel. El texto siguiente conserva la propuesta y sus riesgos originales.

Añadir únicamente al diagnóstico opt-in un evento cerrado al recibir `createWorker`, validando clase exacta BackgroundWorker y tarea/run/fase propios en WorkerParameters, con muestras UTC/elapsed/uptime actuales. **Significa fábrica invocada, no worker ya construido, RUNNING ni startWork iniciado.** Devolver null deja que la ruta de reflexión normal construya el worker; el DefaultWorkerFactory inspeccionado también devuelve null. No envolver/reemplazar el worker ni editar el plugin.

Si la marca de fábrica se recoge antes de reabrir y STARTED sigue ausente, habría evidencia de que se alcanzó ese punto antes y faltaría localizar construcción/estado/colas/main-loop; no equivale a probar una espera concreta del main thread. Si ambas marcas solo llegan después, no identifica por sí solo scheduler/servicio/ejecutores ni permite rellenar una ausencia. La escritura asíncrona puede retrasar persistencia: ausencia de archivo no prueba falta de callback.

**Coste y riesgo importante:** para instalar una WorkerFactory propia mediante Configuration.Provider hay que apartar el inicializador predeterminado de WorkManager **solo en el diagnóstico**, manteniendo el resto de AndroidX Startup y evitando doble inicialización. El manifiesto fusionado actual contiene InitializationProvider/WorkManagerInitializer; añadir solo la factory después de onCreate no reconfigura la instancia ya creada. Cambiar inicialización puede alterar la reproducción: cualquier comparación sería de un diagnóstico intervenido, no de la misma línea base sin cambios. No modificar prioridad, executors, Handler ni batería para forzar un resultado.

Se descarta como primera opción sustituir Logger global: aunque su setLogger es público en bytecode, la clase está marcada RestrictTo(LIBRARY_GROUP), y capturar mensajes arbitrarios añade fragilidad/privacidad. Tampoco se propone leer/copiar la base interna de WorkManager ni descargar fuentes/paquetes.

Archivos previstos si se aprueba: F2ProbeApplication.kt, NativeProbeLog.kt, nueva factory de diagnóstico y sus checks; build.gradle.kts/overlay de manifest condicionado exclusivamente al opt-in para controlar inicialización; documentación. Antes de construir se debe comprobar la integración exacta con el manifest debug existente, sin sustituirlo accidentalmente. Pruebas previstas: identidad/omisión de payload/cap/fallo del logger sin cambiar retorno null, inicialización única, regresión JVM/PowerShell/Flutter y builds/aislamiento de ambos APK (incluido Startup normal intacto). No prometer validación real de Android con checks JVM puros. **Solo propuesta documentada; implementación y otro ensayo Android requieren autorizaciones separadas.**
