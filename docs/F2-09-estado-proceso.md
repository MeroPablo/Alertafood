# F2-09 — Análisis y preparación local del estado del proceso

**Alcance inicial:** «cintinua» para análisis sin celular; «autorizo» para preparar el analizador offline; posteriormente **«sigue» para integrar localmente el observador en capturador/runner y probar sus límites/recuperación**. Última integración local completada con126 casos PowerShell aprobados; sin ADB, instalación, nuevo ensayo, dependencias, cambios del worker ni congelación real observada. El último ensayo Android sigue no aprobado para entrega en segundo plano; inventario confirmado con «si lo veo» tras restaurar el normal.

## Qué se comprobó localmente

Sobre la evidencia conservada del run `f2_09_probe_1796350447610001`, sin modificarla:

-13 eventos nativos consecutivos1–13 del mismo PID4244/sesión; límite128 del logger no alcanzado. Solo2 intentos de envío, correspondientes a la primera pareja sync/async. Inicio→stopdeadline160018ms tanto en elapsedRealtime como uptime. Outcome schema2/results_missing, no timeout host registrado.
- Los snapshots externos actuales registran JobScheduler, **no estado/freezer del proceso**: no tienen campos isFrozen, isPendingFreeze, processState o identidad de inicio del proceso. No se puede reconstruir retrospectivamente esa información ni deducirla de un job desaparecido.
- `AndroidMainLoopProbe.kt` no depende exclusivamente del looper para generar intentos: usa un hilo propio `f2-looper-timer` y `scheduleWithFixedDelay` cada10s, con envío a Handler sync/async. `MainLoopProbe.tick()` emite SENT antes de intentar postear y valida el plazo antes de emitir otra pareja. No encontrar nuevas parejas también deja abierta la demora/suspensión del temporizador, además de pérdida de registro u otros bloqueos; **no identifica una barrera del looper**.
- `NativeProbeLog.kt` incrementa secuencia antes de intentar persistir y `F2ProbeApplication.kt` escribe mediante una cola separada best effort. La secuencia continua observada y el cap no agotado hacen que un simple agotamiento del límite128 no explique la ausencia de parejas intermedias. No demuestran ausencia absoluta de pérdida de logs ni ejecución continua del proceso.

La comprobación reproducible de lectura de JSON devolvió: nativeEvents13, sequenceContinuoustrue, sameProcessAndSessiontrue, loggerCap128NotReachedtrue, sentAttempts2, distinctPairs1, elapsedDeltaMs/uptimeDeltaMs160018, freezerOrProcessStateFieldsInSnapshots0. No es una suite Flutter/JVM nueva ni prueba Android nueva.

## Hipótesis nueva y límite de versión

El freezer de procesos cached existe desde Android11 y puede mantener un proceso en RAM suspendiendo **todos sus hilos**, aunque los relojes del dispositivo sigan avanzando. Es compatible con la forma general de la evidencia, pero no se ha observado directamente en este equipo ni se atribuye la causa a Android/OEM/plugin.

**Dato que impide saltar a una conclusión:** el teléfono documentado en la POC es TECNO BG6/API33. En AOSP tag `android-13.0.0_r1`, `CachedAppOptimizer.DEFAULT_FREEZER_DEBOUNCE_TIMEOUT` vale600000ms (10min), configurable mediante `freeze_debounce_timeout`. La documentación actual describe10s y comportamientos reforzados específicamente para Android14+, no automáticamente para API33. Por tanto no es correcto afirmar que el freezer estándar por defecto congele este proceso a los10s de HOME o explique sin más una ventana150s. Configuración y modificaciones OEM **no medidas**; sigue siendo una hipótesis a contrastar, no un workaround aprobado.

Fuentes públicas revisadas, sin enviar inventario ni información del dispositivo:

1. [Cached apps freezer — AOSP](https://source.android.com/docs/core/perf/cached-apps-freezer): suspensión de todos los hilos, diferencias por versión y diagnósticos. No se ejecutaron sus comandos de cambios de configuración, root, freeze/unfreeze o reboot.
2. [CachedAppOptimizer.java — Android13 r1](https://github.com/aosp-mirror/platform_frameworks_base/blob/android-13.0.0_r1/services/core/java/com/android/server/am/CachedAppOptimizer.java): default600000/configuración y sección Apps frozen del dump.
3. [ProcessCachedOptimizerRecord.java — mismo tag](https://github.com/aosp-mirror/platform_frameworks_base/blob/android-13.0.0_r1/services/core/java/com/android/server/am/ProcessCachedOptimizerRecord.java): dump con isFreezeExempt, isPendingFreeze e isFrozen explícitos.
4. [ProcessList.java — mismo tag](https://github.com/aosp-mirror/platform_frameworks_base/blob/android-13.0.0_r1/services/core/java/com/android/server/am/ProcessList.java): dumpProcessesLSP delimita registros APP/PERS con UID, filtra por paquete si se proporciona y llama ProcessRecord.dump.
5. [ProcessRecord.java](https://github.com/aosp-mirror/platform_frameworks_base/blob/android-13.0.0_r1/services/core/java/com/android/server/am/ProcessRecord.java) y [ProcessStateRecord.java](https://github.com/aosp-mirror/platform_frameworks_base/blob/android-13.0.0_r1/services/core/java/com/android/server/am/ProcessStateRecord.java): conexión al dump del optimizador y campos cached/curProcState/setProcState. El código AOSP no garantiza formato idéntico en firmware OEM.

La búsqueda web integrada no estuvo disponible (HTTP402); una URL inicial singular devolvió404. Se pudieron consultar directamente la documentación correcta y las fuentes del tag indicado. No se presentan esas consultas fallidas como pruebas del teléfono.

## Próxima tarea propuesta: observador externo, primero offline

**Propuesta presentada antes de la autorización local:** preparar un analizador/capturador de solo lectura fuera del proceso de AlertaFood, antes de pedir otro ensayo idéntico. La parte local implementada se describe al final; no se ha integrado ni ejecutado el capturador en el celular:

- Consultar `dumpsys activity processes` con filtro del paquete cuando sea soportado; no solicitar dump de componentes de la app ni enviar Binder al proceso para pedirle un diagnóstico. Analizar la respuesta en memoria y descartar texto bruto.
- Asociar estrictamente paquete/proceso esperado, UID de usuario0 y PID del armado. Rechazar prefijos/substrings, otro usuario, procesos secundarios no previstos, registros duplicados o identidad ambigua. Un PID distinto debe registrarse como cambio de identidad, nunca continuar restando relojes como si fuera el original; un PID coincidente por sí solo no prueba que no se haya reutilizado. Identidad de inicio necesitaría fuente disponible y permiso revisados; si no se obtiene, declarar esa limitación.
- Exportar solo identidad propia, isFrozen/isPendingFreeze/isFreezeExempt/cached y estados de proceso numéricos reconocidos, con tiempos host antes/después de consulta y códigos cerrados. Campo ausente/formato desconocido/permiso denegado se representa como **unknown/unsupported**, nunca como false ni como proceso ausente.
- `isPendingFreeze=true` no es isFrozen=true; cached tampoco equivale a frozen. Un true explícito describe una muestra del estado observado, no prueba automáticamente causa del fallo del worker. Varias muestras false no excluyen una transición entre ellas ni un mecanismo OEM distinto.
- Capturas limitadas (por ejemplo15 muestras/150s, sin recuperar retrasos con ráfagas), helper de proceso/streams ya acotado y presupuesto global; conservar recogida antes de reabrir y restauración normal. El observador puede alterar carga/tiempos y no garantiza observar cada transición. Sin root, nuevos permisos, cambios de freezer, ahorro de batería, WorkManager ni reinicio.
- La lectura de flags globales del freezer, si después se autoriza, sería contextual y no sustituiría el estado del proceso: ausencia de override no implica que esté desactivado. No modificar DeviceConfig/Settings ni desactivar protecciones para dar una prueba por aprobada.

**Archivos previstos para la preparación local, sujetos a aprobación:** nuevo `ProcessSnapshot.psm1` y tests sintéticos en `mobile/tool/f2_09_native/`; después adaptar el capturador/runner solo con contrato revisado y tests. No tocar Flutter/Android ni crear APK para comprobar el parser.

**Comprobación offline prevista:** fuentes sintéticas con proceso propio/ajeno, otro UID/usuario/PID, PID cambiado, procesos con sufijo, booleans explícitos/ausentes/duplicados, pending versus frozen, formatos OEM desconocidos, límites y privacidad; adaptador con puerto ficticio, sin ejecutar ADB. Repetir regresión73 casos PowerShell al integrar. No contar fuentes sintéticas como congelación real observada.

**Cierre del análisis inicial:** entonces estaba pendiente aprobar la preparación local; esa revisión solo comprobó evidencia/código/referencias sin repetir suites ni builds. La autorización y los resultados de la preparación posterior se registran a continuación. Un ensayo Android con observador sigue requiriendo integración revisada, autorización independiente y run nuevo; no hubo publicación.

## Preparación offline autorizada y comprobada

Nuevos archivos, sin modificar el runner, capturador ni módulos existentes:

- `mobile/tool/f2_09_native/ProcessSnapshot.psm1`: exporta `ConvertFrom-ProbeProcessDump` y `Get-ProbeProcessSnapshot`. No ejecuta procesos, ADB ni IO de archivos. El primer método analiza texto; el segundo solo invoca puertos suministrados por el llamador para consulta y relojes. **No es un capturador ejecutable ni está conectado al runner actual.**
- `mobile/tool/f2_09_native/ProcessSnapshot.Tests.ps1`:32 casos sintéticos y de puertos ficticios, sin Pester/paquetes/ADB. No se reutilizan datos personales como fixtures.

### Contrato del analizador

Salida propia schema1 con paquete constante, UID esperado de usuario0 (10000–99999), PID esperado, observedPid nullable, identityStatus, processStartIdentity=`not_collected`, status/reason cerrados, `fields` y `fieldStatus`. **Este schema1 nuevo no cambia schemas de JobSnapshot, outcome o eventos nativos.**

Solo acepta la cabecera y sección All known processes con registros APP/PERS reconocidos. Verifica a la vez nombre principal exacto `com.example.alertafood`, UID numérico del encabezado, token UID equivalente, user #0/UID del cuerpo, PID redundante y packageList exclusivo. Rechaza procesos secundarios/sufijos, otros UID/usuarios y listas compartidas ambiguas; no exporta nombres/UID/PID ajenos, bloques brutos ni errores arbitrarios. Si el registro propio único tiene otro PID, devuelve pid_changed y valores de campos desconocidos. Coincidencia PID/UID **no acredita inicio ni continuidad**: no se recoge boot/starttime ni se garantiza descartar reutilización del PID.

Campos permitidos: isFrozen, isPendingFreeze, isFreezeExempt, cached (bool real nullable), curProcState/setProcState (int0–20 nullable del formato API33). Cada uno tiene fieldStatus observed/unknown; status global parsed/partial/unknown. Se leen solo líneas superiores con forma reconocida del dump AOSP, nunca campos incrustados en extras/subbloques. Booleans duplicados/incorrectos o formas desconocidas invalidan su grupo; no se convierte true de cached/pending en frozen. Falta de sección, ausencia de registro, fallo de consulta o formato OEM no reconocido producen unknown, **no proceso físicamente ausente ni false por defecto**.

Límites de entrada:2097152 caracteres UTF16,20000 líneas,4096 caracteres por línea,512 registros y512 líneas del registro propio. Sobrepasarlos devuelve input_limit sin reflejar texto. El límite de longitud se comprueba antes de dividir; el de cantidad de líneas después. No se interpreta la sección Apps frozen ni LRU/historial como prueba alternativa.

### Adaptador solo con puerto inyectado

Solicita al QueryPort exactamente `shell dumpsys activity processes com.example.alertafood` y TimeoutMs (por defecto5000, hasta30000). Valida respuesta única con code int/text string; ignora metadata libre. Requiere reloj monotónico no negativo y DateTime UTC tipados antes/después; valores inválidos, retroceso o fallo de reloj dejan datos desconocidos. Añade queryTiming con tiempos host/budget. Respuesta posterior al presupuesto devuelve query_timeout y descarta campos incluso si el texto parece válido.

**Límite importante:** un scriptblock inyectado no puede ser interrumpido por esta función. La futura integración debe proporcionar un puerto realmente acotado con BoundedProcess y un presupuesto global/muestreo revisado; aquí solo se comprueba el plazo después de retornar el puerto. No hay bucle de15 muestras, salida de archivos, comando ADB real, cambios de configuración, lectura de identidad de inicio ni inferencia de causa/entrega.

### Resultados ejecutados

**105 casos PowerShell aprobados**, separados de los totales Flutter/JVM:

| Suite | Casos | Evidencia |
| --- | --- | --- |
| `ProcessSnapshot.Tests.ps1` |32 nuevos| Cabeceras/identidad redundante, campos tipados, false explícito frente a unknown, pending/cached independientes, duplicados, extras, estados/duraciones, identidades ajenas/PID cambiado, límites, privacidad y adaptador/relojes/timeout ficticios. |
| `MinimalProbeControl.Tests.ps1` |47 regresión| Orden/recuperación/guard/errores/tiempos previos conservados. |
| `JobSnapshot.Tests.ps1` |16 regresión| Parser actual, sintaxis de todos los scripts y guard sin Execute. |
| `BoundedProcess.Tests.ps1` |10 regresión| Helpers PC finitos y pipes/plazos; no ADB. |

Cada suite ejecutada mediante `powershell.exe -NoProfile -NonInteractive -File`, exit code0. Se revisaron enlaces locales/whitespace de documentación y sintaxis de los nuevos scripts. No se ejecutaron Flutter/JVM/analyze/builds porque no cambió la app; no nuevo APK/run, pruebas en teléfono ni publicación. El resultado acredita solo el contrato offline, **no compatibilidad con el dump real OEM, freezer observado, causa raíz ni T-02**.

Ese cierre dejó pendiente integrar el puerto acotado y muestreo en el capturador. La autorización posterior y sus resultados se registran a continuación; no implica un ensayo automático en el teléfono.

## Integración local posterior autorizada y comprobada

### Archivos y conexión

- Nuevos `mobile/tool/f2_09_native/ProbeCapture.psm1` y `ProbeCapture.Tests.ps1`: orquestación por puertos de consulta/guardado/relojes/espera, y19 casos nuevos sin dispositivo.
- `Capture-JobSnapshot.ps1`: delega su ventana al módulo, conecta Query con BoundedProcess por Read-ProbeAdb y guarda solo DTO sanitizados con CreateNew. Preflight de conexión/UID propio antes de la ventana, ahora con5s por consulta en vez de30s. Conserva guard sin Execute y rechaza salida existente.
- `Invoke-MinimalProbe.ps1`: lee y valida el marcador **antes de HOME**, exige statearmed y originProcessId int/long positivo dentro de int32, fija expectedPid y lo pasa al capturador. Mantiene el filtro run/fase existente; si falta identidad válida, no envía HOME ni lanza observación. La muestra UID procede de la consulta del paquete propio/user0 del capturador, no de texto arbitrario del marcador.
- `MinimalProbeControl.Tests.ps1`:49 casos (47 anteriores +2 de identidad/HOME); prueba también el nuevo argumento y límite de consulta. No se cambia MinimalProbeControl.psm1, ProcessSnapshot.psm1, JobSnapshot.psm1, BoundedProcess.psm1 ni código Flutter/Android en esta integración.

### Presupuesto y muestras

Invoke-ProbeCaptureWindow comparte un deadline host monotónico entre conexión, proceso, JobScheduler y consultas de estado de jobs. Cada Query recibe el menor de5s, presupuesto solicitado y tiempo restante; respuesta tardía se descarta, no se lanzan nuevas consultas tras el deadline. El puerto real delega esa espera al helper que acota proceso **y ambos streams**. Se validan relojes no negativos/no regresivos, respuesta única int/string y UTC tipado.

Máximo15 muestras, intervalo real después de cada muestra (10s desde el runner), sin ráfagas de recuperación de ticks. Si se alcanza el cap temprano, solo se espera el resto de la ventana sin nuevas consultas. Máximo32 jobs propios por muestra. Timeout, cambio explícito de PID, fallo de conexión/guardado/reloj o formato de jobs desconocido cierran la captura como incompleta con código cerrado. Un proceso con formato OEM/campos inaccesibles continúa como unknown; **completed solo acredita que terminó la ventana, no observación completa de freezer ni entrega**.

Se guarda evidencia ya sanitizada aunque falle una consulta posterior: puede haber `process-NNNN.json` sin su archivo de jobs o un job snapshot parcial. No rellenar archivos ausentes ni tratar el recuento como pares completos. Cambio de PID devuelve pid_changed/campos desconocidos y detiene la observación; no adopta el PID nuevo ni afirma continuidad por mismo PID. Inicio/boot siguen sin recogerse.

Archivos futuros de evidencia, solo al ejecutar con autorización:

- `snapshot-NNNN.json`: conserva schema1 JobSnapshot y asociación package_only; sin inventario ni dumps crudos.
- `process-NNNN.json`: schema1 ProcessSnapshot independiente, identidad/fields/unknown y queryTiming; no altera el schema de jobs.
- `capture-summary.json`: schema1 nuevo, run/identidad esperada, tiempos/count/cap/completed y reason cerrado. No contiene excepciones, texto bruto ni causa inferida. Se escribe incluso si la ventana devuelve fallo, antes de terminar el proceso con error.

El capturador conserva modo antiguo ExpectedPid0 de solo jobs cuando se invoca sin ese argumento. El runner mínimo ya fija un PID y habilita las muestras de proceso para **futuras ejecuciones autorizadas**. Su timeout externo sigue ventana+60s; no se modifica la recuperación finally, recogida antes de reabrir ni restauración normal ante fallo de la observación.

**Límites del presupuesto:** no puede interrumpir una función arbitraria inyectada, parsing CPU, creación/disposición de recursos o IO de archivos mientras el SO esté detenido. El puerto real acota las esperas de sus procesos/streams; cada nueva consulta comprueba lo que queda. La ventana empieza después del preflight, y la escritura de resumen/recuperación no forma parte de su deadline. No garantizar duración física exacta de150s ni cobertura entre muestras.

En una preparación futura que conserve copia del arnés se deben incluir **siete** archivos: Invoke-MinimalProbe.ps1, MinimalProbeControl.psm1, BoundedProcess.psm1, Capture-JobSnapshot.ps1, JobSnapshot.psm1, ProcessSnapshot.psm1 y ProbeCapture.psm1. Las copias/evidencias de ensayos anteriores no se modificaron; no reutilizar sus runs.

### Comprobaciones finales

**126 casos PowerShell aprobados:**19 ProbeCapture nuevos +32 ProcessSnapshot +49 controlador/adaptadores +16 JobSnapshot +10 BoundedProcess. Todas las suites ejecutadas con powershell.exe -NoProfile -NonInteractive -File y exit code0. Sintaxis/guards, enlaces y whitespace revisados.

Casos nuevos: muestras pareadas/parciales sin texto privado, cap15/ventana completa, presupuesto decreciente/5s por consulta, respuesta tardía, no ráfagas, cambio de PID, unknown OEM/permiso, modo job-only, desconexión/errores, fallo posterior de jobs preservando proceso, jobs propios, guardado/espera/reloj/UTC inválidos, argumentos y adaptadores reales extraídos por AST con IO sustituido. Los dos casos del runner verifican PID tipado fijado antes de HOME y rechazo sin HOME/observación. La regresión conserva pruebas de recogida previa/limpieza/restauración ante fallos.

Un primer caso de fixture con jobs pretendía comprobar el filtro de IDs, pero su ventana ficticia30ms vencía en la tercera muestra y cerró correctamente por presupuesto; se acotó esa prueba a una muestra/10ms, sin relajar el deadline de producción. El pase final completo aprobó. No se ejecutó ADB, teléfono, instalación, nuevo APK/run, paquetes ni Flutter/JVM/analyze/builds; no cambió la app. **Próximo paso pendiente: autorización separada para un ensayo real nuevo**, si el usuario lo decide; todavía no hay formato OEM validado, freezer confirmado, causa raíz ni T-02 aprobada. No hubo publicación.

## Preparación posterior de ensayo real autorizado

El usuario respondió después «AUTORIZO». Se prepara run nuevo `f2_09_probe_1796353191054001` en `mobile/build/f2-09/20261203-215951-process-state-probe/`: run.txt, normal6C20... copiado/hash revalidado y siete archivos del arnés en host-controller, con hashes comprobados y guardados en host-controller-hashes.json. Build diagnóstico en curso con --no-pub/opt-in/defines coincidentes, sin cambiar aplicación ni dependencias.

Primer preflight ADB por helper acotado: **cero dispositivos autorizados**. No instalación, apertura, armado ni observación Android. Pendiente conexión única autorizada, resultado de build e inspección de aislamiento/hashes antes de ejecutar la copia conservada del runner. No se reinició ADB ni teléfono, ni se reutilizó un run anterior. Esta preparación no es evidencia de freezer ni T-02 aprobada.

Build diagnóstico después completado118,3s, SHA256 `C711246A3245DA77AE6C5CC9AF8F27C02856C4A74EAF79A96DCF86561ACF9E96`. Inspección manifest/DEX/kernel aprobada: diagnóstico y run coincidente solo en APK diagnóstico, checks JVM ausentes de ambos, compile37/min26/target36/backupfalse y ausencia de VIBRATE/foreground conservados. Normal6C20... revalidado; siete scripts/copia/originales coincidentes con host-controller-hashes.json. Informe apk-isolation-inspection.json conservado, sin sobrescribir archivos. Persiste aviso previo KGP de compatibilidad futura, build correcto. **APK listo, run sin instalar/armar; esperando que el usuario conecte y confirme «LISTO»**, sin nuevas consultas ADB de sondeo mientras espera.

Posteriormente el usuario respondió «STO» y «LISTO»: conexión única autorizada y hash6C20... del APK normal realmente instalado verificados. Tras revalidar controlador conservado y conexión/normal se lanzó el runner **de host-controller/**, espera manual240s/observación150s y salida nueva device-evidence. Resultado pendiente de finalización: lanzar el comando no confirma por sí mismo instalación, armado ni limpieza. No repetir ni rearmar automáticamente.

El primer wrapper de lanzamiento se detuvo en Import-Module antes de consultar ADB o invocar el runner: una ruta relativa sin prefijo explícito se interpretó como nombre de módulo. Los siete archivos existen; se corrigió solo el wrapper usando Resolve-Path/Join-Path absolutos y se volvió a lanzar con el mismo run aún sin instalar/armar. No cambió código fuente ni copia del arnés; el guard del runner sigue impidiendo reutilizar runs o sobrescribir salida. Este error local de ruta no se considera fallo Android ni del observador. Resultado del lanzamiento corregido pendiente.

## Resultado Android del observador integrado

**Run ya instalado/armado/limpiado: no reutilizar.** `f2_09_probe_1796353191054001`, misma carpeta y APK inspeccionado anteriores. Sin cambios nuevos de código, permisos, paquetes, worker o inventario personal. No reinicio del teléfono/ADB ni publicación.

- `device-evidence/outcome.json`, schema2: armed/observationCompleted/cleanupConfirmed/normalRestored true, backgroundVerified false, failureStage collect_before_reopen/**results_missing**. Sin timeout de proceso/streams ni error técnico de recogida registrados. Ventana host observe48107→198845ms (**150738ms**); primera recogida198849→200484ms (**1635ms**, iniciada4ms después); segunda200527→201907ms (**1380ms**); open_cleanup201908→204061ms (**2153ms**); restauración212827→233109ms (**20282ms**).
- `native-observation/capture-summary.json`: completedtrue/window_complete,15 muestras de un máximo15, UID10208/PID esperado19043. Ventana capturador startedAt61/finishedAt150073ms, duración150012ms frente a150000ms solicitados.15 archivos process y15 de jobs, más resumen. No sumar estas muestras a las126 pruebas offline.
- **Los15 archivos de proceso resultaron parsed**, UID10208/expectedPid19043/observedPid19043/matched_pid_uid, los seis campos con statusobserved. Todos: isFrozen=false, isPendingFreeze=false, isFreezeExempt=false, cached=false, curProcState=15 y setProcState=15. Consultas desde194 hasta147382ms del reloj del capturador; campos explícitos, **no false de relleno ni unknown**. El formato consumido resultó interpretable en este ensayo OEM.
- Resultado nuevo: **no hay evidencia del freezer/cached de AOSP en esos instantes muestreados**, lo que debilita esa explicación para este ensayo. No excluye transiciones entre muestras, mecanismos OEM distintos, suspensión de hilos o pérdidas de instrumentación; tampoco prueba ejecución continua del proceso. processStartIdentity sigue not_collected: coincidencia de PID/UID no acredita boot/starttime ni impide reutilización del PID. No atribuir todavía causa raíz ni desactivar protecciones.
- Jobs: primera muestra con un jobwaiting/package-only; ninguno desde11s. No inferir entrega por desaparición. `collection-01` y `collection-02` conservaron11 archivos cada una: marcador/controller y9 nativos, sin first/second JSON ni bootstrap. Solo pareja inicial sync6ms/async5ms, sin parejas2–12 conservadas.
- `collection-03`:33 archivos/13 nativos PID19043. Looper inicio→stopdeadline154773ms en ambos relojes; firstscheduled→started155139ms en ambos. Firstposted/dispatcher/worker solo recogidos **después de reabrir**; first JSON started2026-12-04T03:12:14.611201Z/completed03:12:15.303009Z, UTC del teléfono. Sin second JSON; sucesor encolado y secondscheduled→cancelled al limpiar, firstsucceeded. No entrega en segundo plano validada. No comparar UTC del teléfono con host sin desfase medido.
- Limpieza propia confirmada por controlador: marcador cleaned/cleanupFinishedok, ausencia de NotificationRecord propio, cancelación del sucesor y retirada del XML propio. `normal-confirmation.json` posterior verifica independientemente APK realmente instalado SHA256 `6C20E8761A58A3849034F613971D0BD1F1B9B974E73621EE8C892D7584AA89A5`, Activity propia RESUMED/PID20607, hostUTC2026-12-04T03:13:42.1240495. Inventario no consultado por código; posteriormente el usuario respondió **«SI»** confirmando que ve correctamente su inventario tras este ensayo. El JSON conserva la captura técnica anterior a esa respuesta y permanece intacto. La confirmación visual no valida entrega en segundo plano.
- `process-analysis.json` guarda cálculos agregados y conteos sanitizados; originales/outcome/muestras intactos. No se repitieron suites Flutter/JVM/PowerShell al ejecutar el ensayo porque no cambió código. La integración y el formato de estas15 muestras se ejercitaron en Android, **no quedó aprobada T-02 ni entrega funcional**. No repetir ni rearmar automáticamente; nueva hipótesis/cambio necesitaría alcance y permiso separados.
