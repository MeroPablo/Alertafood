# F2-09 — Comparación síncrona/asíncrona del looper

**Alcance:** preparación local inicial y ensayo Android posterior autorizados, seguido de recuperación tras pérdida USB. El usuario autorizó reiniciar solo el servidor ADB del PC: conexión recuperada, evidencia preservada antes de reabrir, limpieza propia confirmada y **APK normal6C20... restaurado/abierto, PID19532 y hash instalado verificados**. El usuario confirmó con «SI» que ve correctamente su inventario. Sin paquetes/permisos nuevos, cambios de caché, inventario como fixture ni publicación; no se cambia el Handler del plugin ni WorkManager.

**Preparación local comprobada:** análisis Flutter limpio10,7s y190 pruebas aprobadas65s;55 casos PowerShell y **32 checks JVM aprobados** (15 anteriores +17 de looper). Ambos APK inspeccionados y sonda excluida del normal. Ensayo interrumpido por USB, recuperación completada: solo primera pareja registrada, sin diferencia sync/async demostrada durante segundo plano. No barrera, causa ni entrega validadas.

## Ensayo Android interrumpido y recuperación completada

Hashes final2C142... y normal6C20... revalidados, dispositivo inicialmente conectado. Medición previa `clock-offset-before-trial.json`: teléfono adelantado entre11,05 y12,16s, sin ajustar relojes. Runner iniciado con run `f2_09_probe_1796323028118001`, espera manual240s y observación150s tras armado/HOME.

`device-evidence/outcome.json` conserva el fallo original: probeInstalledtrue, armedtrue, observationStartedtrue, **observationCompletedfalse**, cleanupConfirmedfalse, normalRestoredfalse y failureStageobserve. Eventos fallidos observe/collect_after_failure/open_cleanup/restore_normal, todos InvalidOperationException acotada; no se conserva el detalle nativo para atribuir una causa interna. Armado confirmado26774ms y observación26911ms en reloj monotónico host. Captura parcial conserva solo2 snapshots; no rondas de recogida ni logs de la sonda recuperados todavía. **No es ensayo aprobado ni evidencia de un fallo del worker**.

Al comprobar tras el fallo, `adb devices` estaba vacío. El usuario indicó después «COMIENZA YA ESTA CONECTADO EL CELULAR»; se intentó comprobar de nuevo, pero seguía sin dispositivo y get-state devolvió device not found. Se detuvo antes de leer marcador, abrir o instalar. No se reinició ADB ni el teléfono. APK instalado real/estado final de un intento de restauración no se han podido revalidar tras la desconexión: última instalación confirmada sigue siendo la diagnóstica.

### Recuperación autorizada y evidencia preservada

El usuario autorizó expresamente reiniciar solo ADB del PC. kill-server/start-server correctos y teléfono detectado; no se reinició el teléfono. Se recogieron archivos propios **antes de reabrir** en `recovery-before-reopen-20261203-141816/`: marcador armado, expiry del teléfono19:17:36.042814/PID16523 y10 eventos (controller armado +9 nativos). No first/second JSON ni bootstrap/worker. SHA256 del APK realmente instalado confirmó el diagnóstico2C142...; no fue necesario reinstalarlo ni rearmar.

- Primera pareja: SENT/POSTED/RECEIVED en ambas lanes; sync8ms y async7ms. Reloj del teléfono alrededor19:09:36.6, anterior al evento controller armed19:09:36.678936 y por tanto a HOME del runner: **línea base al armar, no prueba de segundo plano**. Ninguna pareja2–12 recuperada antes de reabrir; no patrón async avanza/sync bloqueado acreditado.
- Tras reabrir para limpieza se preservó `recovery-after-reopen/`: looper_stopped reasondeadline, native_startedfirst, dispatcherEntered/taskReceived y worker entered/pathsResolved/fixtureReady **expired**. Sigue sin first/second JSON y no hay sucesor. La caducidad ya había vencido; el retorno true del worker y firstsucceeded no equivalen a aviso entregado.
- El stop por deadline se registró en elapsedRealtime281452665ms, frente al inicio280863212ms:589453ms después, no a150s. Native_started siguió en281452887ms. No hubo nuevas parejas registradas en ese intervalo; no se sabe si hubo suspensión del dispositivo/proceso, demora del temporizador u otra causa. No atribuirlo automáticamente a una barrera del looper ni garantizar cancelación puntual mientras el proceso no corre. Los contadores/tiempos recuperados no sustituyen muestras externas continuas, perdidas con USB.
- Limpieza mediante botón propio exacto inspeccionado nativamente (sin framework Dart): marcador cleaned, cleanupFinishedok, firstsucceeded antes/después de cancelar y secondmissing. Sin NotificationRecord propio. XML temporal eliminado. No se modificó inventario, desinstaló ni limpió almacenamiento; fixtures y registros se conservaron.
- Se revalidó APK normal6C20..., instaló -r -t y abrió. `recovery-outcome.json` nuevo: cleanupConfirmedtrue/ownNotificationAbsenttrue/normalRestoredtrue/backgroundVerifiedfalse/failureStagenull, UTC host19:19:44.3608539. **El outcome original fallido permanece intacto**.
- `normal-confirmation.json`: actividad propia RESUMED/PID19532 y SHA256 del APK instalado `6C20E8761A58A3849034F613971D0BD1F1B9B974E73621EE8C892D7584AA89A5`, UTC host19:20:46.9030597. El usuario confirmó con «SI» que ve correctamente su inventario. Clock posterior en la misma carpeta: teléfono adelantado11,04–12,12s, sin ajustar relojes ni asumir desfase constante.

Resultado: **comparación en segundo plano inconclusa por observación/recogida interrumpidas**; ninguna causa ni workaround confirmados. Recuperación técnica completada, no repetir automáticamente. No nuevos permisos, cierre forzado, root, reinicio del teléfono, recordatorios reales, F2-10 ni publicación. No se repitieron pruebas Flutter/JVM al recuperar ni se modificó código de aplicación.

## Diseño acotado

Preparación local posterior autorizada: [relojes elapsedRealtime/uptime](F2-09-relojes.md) para investigar reposo frente a otras demoras. Los datos del ensayo descrito arriba son anteriores a ese contrato: no contienen uptime y no se reinterpretan como prueba de suspensión.

- `MainLoopProbe.kt`: controlador puro con reloj, colas y sink inyectados. Un único arranque, hasta12 parejas separadas al menos10s, ventana máxima150s desde arranque. No recupera ticks perdidos con ráfagas. Cada pareja intenta enviar un mensaje propio ordinario y otro asíncrono al mismo looper principal. Registra intento (`sent`), aceptación de `post` (`posted`), ejecución (`received`) o rechazo; no confundir intento con aceptación. Un `received` puede anteceder a `posted` si el callback se ejecuta muy rápido; el intento siempre se registra antes de llamar al puerto.
- `AndroidMainLoopProbe.kt`: usa `Handler(mainLooper)` y, en API28+, `Handler.createAsync(mainLooper)`. API26/27 informa `unsupported` y no envía sondas, sin reflexión ni dependencias nuevas. Un temporizador propio de un hilo daemon toma muestras; no se inicia hasta el evento SCHEDULED de **first validado del run propio**, nunca al abrir la pantalla o antes del armado. Así la espera manual no consume la ventana.
- Cancelación al vencer el plazo, reanudarse una Activity después del armado o fallar reloj/post/temporizador. Solo retira mensajes con su token privado y termina su temporizador; no toca callbacks del plugin ni cancela trabajos. El primer resumed, antes del armado, no consume ni cancela la sonda. Eventos tardíos y duplicados se descartan incluso si falla el puerto de retirada.
- Si el proceso duerme o se suspende, no se garantiza ejecutar cancelación exactamente al cumplirse150s. Al volver a ejecutar un tick/callback, el plazo se comprueba antes de emitir nuevos resultados; nunca se añaden parejas fuera de ventana. No se usan wake locks nuevos ni trabajos Android para mantenerlo despierto.
- `NativeProbeLog.kt`: contrato cerrado adicional `looper_*`, todos con **scope build/unassigned**, no de tarea. Añade pareja, lane, envío/recepción por elapsedRealtime y demora no negativa cuando corresponde; razones de parada de enum. Conserva el cap previo128 eventos por proceso/logger.12 parejas completas aportan como máximo72 eventos de mensajes, más inicio/parada y los eventos nativos anteriores; la persistencia sigue siendo best effort y puede perder eventos.
- `F2ProbeApplication.kt`: conecta la sonda solo tras filtrar taskName/run/fase/uniqueName en el logger. Un segundo SCHEDULED de first no rearma y second no inicia la medición. La observación es del looper del proceso, no del estado de WorkManager ni de una instrucción del worker.

No se fuerzan frames, workers, ejecuciones de jobs ni retirada de barreras; tampoco se inspeccionan/persisten mensajes ajenos de la cola. El temporizador y las sondas pueden alterar tiempos: un futuro contraste requeriría reconocer ese efecto. Un async recibido mientras sync se retrasa sería una pista, **no prueba automática de una barrera concreta**, causa raíz ni entrega de avisos. Falta un evento también puede ser pérdida del logger, rechazo del post, suspensión o fin de proceso.

El origen de ventana es native_scheduled, no la confirmación posterior del controlador ni HOME: sus duraciones no deben tratarse como idénticas. El post usa uptime inmediato de Android y las demoras registradas usan elapsedRealtime, que incluye suspensión; no son tiempo exclusivo de CPU o prueba del tiempo de una barrera. Si Android reinicia el proceso para un worker ya encolado, no se rearma automáticamente esta medición: requiere el evento SCHEDULED validado en ese proceso. Es una sonda del proceso que armó la prueba, no validación headless.

## Archivos y pruebas

Fuentes exclusivas `mobile/android/app/src/f2Probe/kotlin/com/example/alertafood/f2probe/`:

- Nuevos `MainLoopProbe.kt` y `AndroidMainLoopProbe.kt`.
- Modificados `NativeProbeLog.kt` y `F2ProbeApplication.kt`.

Tests exclusivos `mobile/android/app/src/f2ProbeTest/kotlin/com/example/alertafood/f2probe/`:

- Nuevo `MainLoopChecks.kt`:17 escenarios con relojes/colas falsos, sin Android. Cubre arranque único, API no soportada, identidad y scope, tiempos por lane, diferencia de lanes, ausencia de ráfagas, límites, callback retrasado/duplicado, expiración sin tick/entre envíos, cancelación fallida, post rechazado/con excepción, sink/reloj fallidos y fallo de temporizador. La revisión añadió un reloj de envío por lane y nueva comprobación de plazo antes del segundo envío, en lugar de compartir el instante de la pareja.
- `F2ProbeChecks.kt` llama a los nuevos checks además de los15 anteriores. Se retiró una expresión Unit redundante del harness previo.

No cambian fuentes Dart, Gradle, manifest, MainActivity ni scripts de recogida. Los nombres finales conservan la forma `<run>_native_<pid>_<session>_<sequence>_<event>.json`: el filtro existente ya admite nombres `looper_*`; se repitieron39+16 casos PowerShell aprobados. No se amplía el seguimiento de jobs desaparecidos.

## Artefactos y verificación

Run **ya instalado/armado, no reutilizar** `f2_09_probe_1796323028118001`, carpeta `mobile/build/f2-09/20261203-133708-looper-probe/`. APK diagnóstico y normal separados, con hashes y comprobación manifest/DEX/kernel, sin sobrescribir artefactos del ensayo anterior. El opt-in Gradle sigue exigiendo target manual, defines coincidentes y tarea debug explícita; build estándar Flutter con `--android-project-arg=f2ProbeRun=<run>`. Checks JVM vía Gradle `--offline :app:checkF2Probe`, no empaquetado directo Gradle que en este entorno pedía CMake.

Primer build diagnóstico60,7s y normal57,3s aprobados; KGP/DSL mantienen advertencias de compatibilidad futura, sin instalar herramientas. Primer pase31 checks JVM aprobados; después de precisar el instante de envío por lane y el plazo entre envíos, regresión final **32 aprobados en34s**, sin fallos. El diagnóstico inicial `notification-looper-probe.apk` se conserva **provisional**, no usarlo para un ensayo.

- **Diagnóstico final seleccionado:** `notification-looper-verified.apk`, build correcto288,3s, SHA256 `2C14227C422A6C789AA91BF0FA242C598E9B1B8A8FFD1725BA51DE4585345783`. Conserva las clases y contratos finales compilados tras los32 checks.
- **Normal restaurado tras la recuperación:** `alertafood-normal.apk`, SHA256 `6C20E8761A58A3849034F613971D0BD1F1B9B974E73621EE8C892D7584AA89A5`. Hash del APK instalado verificado; actividad RESUMED/PID19532.
- `apk-isolation-inspection.json`: AAPT2 confirma compile37/min26/target36, backupfalse y ausencia de VIBRATE/foreground en ambos. Manifest y DEX seleccionan F2ProbeApplication/AndroidMainLoopProbe/MainLoopProbe/LoopEvent/LoopLane/LoopStep/LoopStop solo en diagnóstico; ningún paquete f2probe en DEX normal. Bootstrap Dart en kernel solo diagnóstico; F2ProbeChecksKt/MainLoopChecksKt/LoopFixture ausentes de ambos APK.

No presentar dobles como ejecución real de Handler/ActivityLifecycleCallbacks: se instaló/armó el diagnóstico, pero todavía no se recogieron sus registros. Otro ensayo necesitaría autorización separada; este run solo se recupera/limpia, sin rearmar. Para el target manual no usar flutter drive. No habilitar recordatorios reales ni F2-10, ni declarar T-02 aprobada. No hubo publicación.
