# F2-09 — Dos relojes para investigar la espera

**Autorizaciones:** «COMIENZA» para preparación y comprobación local sin teléfono; posteriormente «AUTORIZO» para el ensayo aislado con restauración normal y «LISTO» tras conectar USB; otro «AUTORIZO» para preparar/ejecutar la repetición. No dependencias, permisos nuevos, cambios de inventario ni publicación. No se cambian Handler, temporizador, worker ni configuración de WorkManager. Último estado Android tras la repetición: normal6C20... restaurado/RESUMED/PID32118 y hash instalado verificados; el usuario confirmó con un nuevo «SI» que ve correctamente su inventario después de esta repetición.

**Preparación local comprobada:** análisis Flutter limpio (14,7s),190 pruebas Flutter (66s),41 checks JVM (15 base +17 looper +9 relojes;2m17s) y55 casos PowerShell aprobados, contados por separado. Builds diagnóstico (96,2s) y normal (97,3s) aprobados; aislamiento de ambos APK inspeccionado. Esa preparación no utilizó ADB. No inferir suspensión real ni causa del fallo a partir de los dobles. Persisten los avisos previos de compatibilidad futura KGP/DSL de Gradle; no impidieron las compilaciones.

**Primer ensayo Android: no aprobado.** Observación150s completada, resultados esperados no recogidos antes de reapertura; limpieza y restauración normal confirmadas. Los nuevos relojes sí se recogieron en Android: ambos avanzan prácticamente igual durante la demora, sin acreditar entrega en segundo plano ni causa concreta. La revisión posterior distingue fallo de criterio frente a fallo técnico de recogida; véase aclaración al final.

## Por qué faltaba esta medida

El ensayo anterior conservó solo la primera pareja sync/async anterior a HOME; ambas respondieron en7–8ms. Tras perder USB, el próximo evento del looper se recogió al reabrir, con deadline tardío589453ms después. No hubo parejas intermedias. Eso no acreditó una barrera síncrona; el código y los datos existentes tampoco permiten distinguir cuánto tiempo pasó con el dispositivo dormido frente a otras demoras de ejecución. Los logs antiguos no tienen uptime: **no se pueden completar retrospectivamente ni reinterpretar como prueba de suspensión**.

## Contrato nuevo, solo diagnóstico

`NativeProbeLog.kt` emite **schema2 para eventos nativos**. El schema1 de bootstrap Dart, outcome y JobSnapshot no cambia, ni se toca versión de SQLite. Se conservan todos los campos previos y se añaden:

| Campo | Fuente / significado |
| --- | --- |
| `elapsedRealtimeMillis` | Lectura Android de tiempo desde boot que incluye deep sleep, antes de uptime; campo previo conservado. |
| `uptimeMillis` | Tiempo desde boot que excluye deep sleep, leído entre las otras dos lecturas. |
| `elapsedRealtimeAfterMillis` | Segunda lectura elapsedRealtime posterior a uptime. |
| `clockSampleSpanMs` | Diferencia entre las dos lecturas elapsedRealtime: amplitud explícita de la muestra, no asumir simultaneidad. |

En Application solo se inyecta `SystemClock.uptimeMillis` junto al reloj elapsedRealtime existente. Orden fijo: UTC → elapsed antes → uptime → elapsed después. Validación: UTC positivo; relojes monotónicos no negativos; después≥antes y uptime≤después. **No exigir uptime≤antes**: con poco reposo y avance entre lecturas, uptime puede superar legítimamente la primera. Una lectura fallida/inconsistente se descarta sin propagar, reintentar ni alterar el worker; consume secuencia/cap del logger como antes. Se mantienen campos cerrados, límite128 eventos, cola/archivos/cap/tamaño y scopes anteriores.

No se registra un campo cause/frozen/suspended/delivered ni se clasifica automáticamente el comportamiento. Uptime sigue siendo reloj del dispositivo, **no tiempo CPU consumido por este proceso**. Una muestra ancha por preempción o suspensión conserva esa incertidumbre en `clockSampleSpanMs`, no se disfraza de instante exacto.

## Lectura futura de evidencia

Comparar solo muestras ordenadas con identidad de sesión/run/proceso coherente y sin cambio de boot; no restar UTC del PC y del teléfono. Como aproximación en milisegundos redondeados, el desfase acumulado elapsed−uptime de cada muestra queda entre `max(0, elapsedAntes−uptime)` y `elapsedDespués−uptime`. La amplitud de lecturas se debe considerar al comparar dos muestras, no solo un valor puntual.

Si elapsed avanza mucho más que uptime, sería compatible con reposo/deep sleep durante el intervalo, sujeto a las cotas de muestreo. Si ambos avanzan de forma parecida, eso no demuestra que el proceso estuviera ejecutando: siguen posibles espera, suspensión del proceso, scheduling, bloqueo o pérdida de logs. Ningún caso prueba por sí solo una barrera, una causa Android/OEM/plugin o entrega de avisos.

Las lecturas se añaden a **todos** los eventos nativos, incluidos inicio/parada de la sonda y callbacks del plugin. Los tiempos sent/received existentes no cambian y usan elapsedRealtime; los nuevos campos describen la muestra tomada al registrar el evento, no sustituyen el instante previo del intento de post. No se modifica la semántica de la sonda para aparentar progreso.

## Archivos y comprobaciones

- `mobile/android/app/src/f2Probe/kotlin/com/example/alertafood/f2probe/NativeProbeLog.kt`: reloj adicional inyectado, schema2 y muestra acotada.
- `.../F2ProbeApplication.kt`: conexión de uptime Android; ninguna acción nueva sobre Activity/WorkManager.
- `mobile/android/app/src/f2ProbeTest/kotlin/com/example/alertafood/f2probe/{F2ProbeChecks,MainLoopChecks}.kt`: actualizan constructores/campos esperados sin relajar pruebas anteriores.
- Nuevo `.../NativeClockChecks.kt`:9 casos JVM con relojes sintéticos. Orden/campos cerrados, avance legítimo entre lecturas, valores inválidos, fallo de uptime/segunda lectura, reposo simulado, demora despierta simulada, muestra ancha y cap con sink fallido. No ejecutan APIs Android ni acreditan reposo real.
- Sin cambios Dart, Gradle, manifest, MainActivity, paquetes ni scripts de recogida: estos conservan por nombre exacto archivos JSON y no dependen del schema interno nativo.39+16 casos PowerShell repetidos, todos aprobados.

## Artefactos comprobados

Carpeta `mobile/build/f2-09/20261203-143710-clock-probe/`, run `f2_09_probe_1796326629951001` **ya instalado/armado/limpiado: no reutilizar**. Se conservan `run.txt`, ambos APK e informe `apk-isolation-inspection.json`. Opt-in debug manual y defines coincidentes siguen obligatorios. Gradle checks `--offline`, Flutter builds `--no-pub`; no instalación de herramientas ni cambios de versiones.

| APK | SHA256 |
| --- | --- |
| `notification-clock-probe.apk` | `E2BC77E790E159A0FBD3AA5D2506EEA0B8FB31BEDE472446651ADBF05E8B42C9` |
| `alertafood-normal.apk` | `6C20E8761A58A3849034F613971D0BD1F1B9B974E73621EE8C892D7584AA89A5` |

El informe verifica Application, clases, campos nuevos de relojes y bootstrap solo en el diagnóstico; checks JVM ausentes de ambos APK. Ambos conservan compile37/min26/target36, backup desactivado y ausencia de permisos VIBRATE/foreground. El normal generado es idéntico por hash al restaurado anteriormente y se reinstaló conservando datos al finalizar este ensayo. La evidencia del ensayo anterior y su recuperación permanecen separadas e intactas.

## Resultado del ensayo Android autorizado

- Primer preflight sin dispositivo: detenido sin instalar. Tras «LISTO», una conexión autorizada y hash del normal instalado6C20... verificados; diagnóstico instalado con `-r -t`, sin desinstalar ni borrar datos. Armado manual confirmado a29543ms del runner; HOME y observación iniciada a29659ms, ventana150s completada. No se reinició ADB ni el teléfono.
- `device-evidence/outcome.json`: armed/observationCompleted/cleanupConfirmed/normalRestored true, backgroundVerified false, failureStage `collect_before_reopen`, error acotado `InvalidOperationException`. No prueba fallo del worker ni causa Android/plugin. La interpretación inicial como recogida técnica fallida/parcial se corrige abajo: el controlador también produce ese estado al completar la recogida sin ambos JSON esperados.
- `collection-01` y `collection-02` conservaron marcador, evento controller armed y9 eventos nativos cada una; no first/second JSON ni bootstrap en lo recogido. Solo pareja1 sync8ms/async8ms, anterior al controller armed (UTC teléfono19:53:03.166 frente19:53:03.283753), por tanto anterior a HOME; ninguna pareja2–12 conservada. Sin contraste de lanes en segundo plano.
-15 snapshots externos: primer job12 con asociación **solo package**, waiting/TIMING_DELAY; desde la muestra11s no aparece job en los snapshots. Su desaparición no acredita callback, aviso ni éxito. UTC host/teléfono no se usa para ordenar evidencia cruzada; no se midió un nuevo desfase.
- `collection-03`, recogida tras reabrir y limpiar, conserva13 eventos schema2 del mismo PID22718/sesión y amplitud de muestra0ms (resolución milisegundo, no simultaneidad física garantizada). Inicio→parada looper: elapsed158260ms, uptime158259ms; first native_scheduled→native_started: **158431ms en ambos relojes**. La parada es deadline, solo recogida después de reabrir. No hay desfase grande entre relojes que apoye deep sleep prolongado durante esos intervalos; **no implica que este proceso ejecutara durante la espera**, ni demuestra congelación, barrera u otra causa. Diferencias de1ms admiten redondeo de las APIs.
- Tras reabrir se conservan dispatcher/taskReceived, worker firstposted y sucesor encolado; first JSON started19:55:42.792410/completed19:55:43.410500 UTC teléfono. No second JSON. Son resultados recogidos después de reabrir, no entrega en segundo plano. Before/after cancel: firstsucceeded, secondscheduled→cancelled; marcador cleaned, limpieza propia/ausencia de NotificationRecord confirmadas por el controlador.
- `normal-confirmation.json`: SHA256 instalado6C20... completo coincidente con la tabla, Activity propia RESUMED/PID23852, UTC host19:56:43.3122041. Ese archivo conserva el estado técnico anterior a la confirmación visual: posteriormente el usuario respondió «SI» al preguntar si ve correctamente su inventario. No se consultó inventario personal por código. `clock-analysis.json` conserva cálculos agregados, sin inventario; outcome original permanece intacto.

No repetir ni rearmar este run. No se modificó código de aplicación durante el ensayo ni se repitieron pruebas locales ya aprobadas. Otro ensayo/cambio requiere autorización independiente. No activar recordatorios reales, F2-10 ni dar T-02 por aprobada; no hubo publicación.

## Aclaración del criterio y nueva repetición autorizada

El usuario autorizó posteriormente preparar y ejecutar **otro ensayo aislado**, conservando datos y restaurando la app normal. No se reutiliza el run anterior. Antes de repetir se revisó `MinimalProbeControl.psm1`: líneas85–89 asignan el bool de Collect y lanzan deliberadamente `InvalidOperationException` si faltan ambos resultados; `failureStage=collect_before_reopen` no distingue por sí solo ese criterio incumplido de una excepción técnica. El outcome anterior no contiene un segundo error `collect_after_failure`, y las dos carpetas conservaron los mismos9 eventos nativos. **No hay fallo técnico de captura demostrado**: se retira la afirmación previa de que necesariamente quedaron parciales. Esto tampoco prueba ausencia física absoluta de callbacks ni entrega en segundo plano. Outcome y evidencia originales permanecen intactos.

Se repitieron39 casos del controlador y16 JobSnapshot offline, todos aprobados; incluyen el escenario Collect=false sin fallo de IO. Un primer wrapper local interpretó erróneamente `$LASTEXITCODE` residual como fallo después de imprimir39 aprobados; se corrigió la invocación usando procesos `powershell.exe -File` independientes con exit code verificado. Sin cambio de scripts de producción ni actividad Android durante esas pruebas.

Nuevo run `f2_09_probe_1796330370883001`, carpeta `mobile/build/f2-09/20261203-153930-clock-repeat/`. Build diagnóstico aprobado94,1s con `--no-pub`/opt-in/defines coincidentes, SHA256 `CEFC3C4163EAE6194140734181E833A43C3AE82086793D41FDF7C19E34BBA71B`; normal6C20... conservado copiado y hash revalidado, no recompilado. Informe `apk-isolation-inspection.json` confirma aislamiento de clases/bootstrap/campos, checks ausentes y SDK/permisos conservados; run nuevo presente en DEX y kernel diagnósticos. Sin cambios del worker, Handler, dependencias, permisos o inventario. Resultado: **no aprobado**, limpieza/restauración confirmadas; detalles siguientes. No rearmado automático.

## Resultado de la repetición autorizada

- Preflight confirma normal6C20... instalado y conexión única; instalación `-r -t` sin borrar datos. `outcome.json`: armed/observationCompleted/cleanupConfirmed/normalRestored true, backgroundVerified false, failureStage collect_before_reopen. Armado confirmado75164ms, observación iniciada75327ms del reloj host; ventana configurada150s. No eventos adicionales de error de recogida/recuperación: **criterio de resultados incumplido, no captura técnica rota demostrada**.
-15 snapshots conservados: hostUTC20:44:16.2734825→20:46:41.0598985, elapsed0→145s; primer job14 package-only waiting/TIMING_DELAY, ninguno desde11s. No inferir entrega por desaparición del job. Existe un hueco sin muestras continuas entre último snapshot y primer archivo de collection-01, escrito a20:54:56.4658106 UTC host (unos8m15s después). Las fechas de escritura no delimitan cada comando ni permiten atribuir esa demora a Android, al worker o al PC. **No presentar todo el intervalo hasta la reapertura como observación continua150s** ni mezclar UTC host/teléfono sin medir desfase.
- `collection-01` y `collection-02`:11 archivos cada una, marcador/controller y9 nativos, sin first/second JSON ni bootstrap recogidos. Pareja inicial sync6ms/async5ms, UTC teléfono20:44:25.370 anterior a controller armed20:44:25.445593, por tanto anterior a HOME. No nuevas parejas conservadas antes de reabrir.
- `collection-03`:24 archivos,12 eventos nativos schema2 mismo PID30998/sesión, amplitud0ms. Looper inicio→stopdeadline: **645880ms en ambos relojes**. Firstscheduled→started: **646081ms en ambos**. No desfase que apoye deep sleep prolongado durante esos intervalos; no demuestra ejecución del proceso, congelación, barrera ni causa. Son eventos solo recogidos después de reabrir; no entrega validada en segundo plano.
- Bootstrap dispatcher/taskReceived y worker entered/pathsResolved/fixtureReady **expired** recogidos después. Expiry teléfono20:52:24.736805, fixtureReadyexpired20:55:13.269413. Sin first/second JSON ni sucesor; firstsucceeded/secondmissing al limpiar no significan aviso entregado. Marcador cleaned, cleanupFinishedok y ausencia de NotificationRecord propio confirmados por el controlador; XML temporal propio retirado.
- `normal-confirmation.json`: APK realmente instalado SHA2566C20... completo coincidente con la tabla, Activity propia RESUMED/PID32118, hostUTC20:56:32.6926209. Inventario no consultado por código; posteriormente el usuario respondió «SI» al preguntar si ve correctamente su inventario tras esta repetición. La captura técnica anterior a esa respuesta, `clock-analysis.json`, outcome y archivos originales permanecen intactos. La confirmación visual no valida la entrega en segundo plano.

No reinicios del teléfono/ADB, permisos nuevos, instalación de dependencias, cambios de código, desinstalación, limpieza de datos ni publicación. No se repitió Flutter/JVM porque no cambió código de aplicación;55 casos PowerShell offline y build/aislamiento sí se verificaron para esta preparación. Run ya armado/limpiado: no reutilizar. T-02, entrega en segundo plano y causa concreta pendientes. Antes de otra prueba conviene investigar localmente el hueco del controlador host; no iniciar otra automáticamente.

## Revisión local posterior del controlador host

Tras confirmar el inventario de la repetición, el usuario respondió «AUTORIZO». Se revisó primero el hueco host **sin ADB ni actividad en el teléfono**, para evitar otra repetición idéntica. No se cambiaron scripts ni código de aplicación durante esta revisión.

Hallazgo verificable en `Invoke-MinimalProbe.ps1`, función `Invoke-ControlProcess`: `WaitForExit($TimeoutMs)` acota la espera del proceso directo, pero la lectura posterior `$stdoutTask.Result` no tiene plazo propio. El task de stderr se inicia y no se espera ni acota explícitamente. Un descendiente que herede el pipe puede mantener stdout abierto después de terminar el proceso directo; por tanto el timeout actual **no acota toda la operación**. También existen llamadas ADB directas sin plazo individual dentro de `Capture-JobSnapshot.ps1`; la protección externa del padre no sustituye un límite de lectura de sus streams.

Reproducción sintética local, sin archivos ni ADB: un powershell padre lanza otro helper que mantiene su stdout heredado durante3000ms. `WaitForExit(2000)` devuelve true al terminar el padre a432ms, pero stdoutTask sigue incompleto; termina a3725ms al cerrar el helper. El test esperó ambos tasks con límites explícitos y finalizó correctamente. **Demuestra el punto débil del timeout, no demuestra que ese mecanismo causara el hueco de8m15s del ensayo real**, ni identifica un descendiente concreto allí. Los originales no tienen marcas de inicio/fin de cada llamada que permitan atribuirlo retrospectivamente.

Propuesta presentada entonces: plazo total compartido para salida del proceso y lectura de ambos streams, fallo cerrado, marcas por etapa y clasificación de falta de resultados frente a error técnico/timeout. Riesgos: cortar evidencia lenta o comprometer restauración si se propaga mal el error; mantener recogida antes de reabrir, finally conservador y originales intactos. **Autorización posterior «AUTORIZO»: corrección local implementada y73 casos aprobados**, sin ADB/teléfono, paquetes ni worker: [informe del controlador host](F2-09-control-host.md). Los defectos del arnés y la corrección no identifican retrospectivamente la causa del hueco histórico ni aprueban entrega real.
