# F2-09 — Esperas acotadas del controlador del PC

**Estado: corrección y comprobación local completadas.** El usuario autorizó corregir el controlador y probarlo localmente antes de otro ensayo. No se utilizó ADB, no se conectó/modificó el teléfono ni se preparó/instaló un nuevo APK. No paquetes, permisos, worker, inventario, publicación ni cambios Android/Dart.

## Problema y alcance

La [revisión anterior](F2-09-relojes.md#revisión-local-posterior-del-controlador-host) reprodujo que terminar el proceso directo no garantiza EOF de stdout/stderr si un descendiente conserva los pipes. La lectura de `stdoutTask.Result` quedaba fuera del límite de `WaitForExit`. Esto era un defecto verificable del arnés, **no una causa demostrada del hueco histórico ni del retraso Android**.

## Corrección

- Nuevo `mobile/tool/f2_09_native/BoundedProcess.psm1`: presupuesto Stopwatch compartido para esperar al proceso y a **ambos** tasks de lectura. Cada espera recibe solo el tiempo restante, sin renovar el presupuesto; solo se accede a Result después de completarse ambos y dentro del plazo.
- Códigos cerrados: `none`, `process_timeout`, `stream_timeout`, `process_start_failed`, `process_io_failed`, `process_exit_nonzero`. Timeout devuelve code124/text vacío; fallo de inicio/IO code125/text vacío. stderr no se exporta. stdout de un proceso terminado sigue disponible en memoria para los adaptadores; no se persiste automáticamente.
- Ante timeout/fallo se intenta terminar **solo el hijo directo del PC creado por esa llamada**, cerrar los handles propios y disponer del objeto. No espera indefinidamente descendientes ni mata árboles, servidor ADB o procesos Android. Esto no promete terminar descendientes ajenos ni ejecución puntual mientras el PC/OS esté suspendido; los tiempos de creación/disposición de recursos también dependen del SO. Las pruebas verifican la ruta concreta de pipes retenidos en este entorno.
- `Invoke-MinimalProbe.ps1` delega todas sus llamadas externas al helper. `Assert-ControlReply` conserva el código cerrado en Exception.Data, sin propagar mensajes arbitrarios; los fallos de consultas de recogida pasan por esa clasificación en vez de mensajes libres.
- `Capture-JobSnapshot.ps1` utiliza el mismo helper para cada consulta ADB, con30s por llamada y sin mezclar stderr en el texto que analiza. Se mantiene el timeout externo del proceso de captura; estos límites no significan que una fase completa o el conjunto de consultas duren exactamente150s.
- `MinimalProbeControl.psm1` emite **outcome schema2 para ejecuciones futuras**: agrega `failureCode` y eventos de tiempo por fase. `results_missing` distingue el criterio de falta de JSON de un error técnico o timeout; `operation_timeout`/`technical_error` son fallbacks y `recovery_failed` indica fallo solo durante recuperación. Solo códigos permitidos de Exception.Data sobreviven, nunca su contenido arbitrario.
- Marcas de observe, collect_before_reopen/after_failure/after_cleanup, open_cleanup, read_cleanup_ui y restore_normal: inicio/fin por reloj host y UTC host. No se mezclan con UTC del teléfono. El registro es best effort y no debe impedir la acción de restauración. Los eventos se guardan en el outcome al finalizar, no son un journal persistente en tiempo real ni un detalle por comando.
- Se mantiene la recogida antes de reabrir, cancelación/limpieza propia, verificación normal y finally conservador. Sin `-Execute`, runner y capturador continúan sin archivos ni ADB. No cambian schemas de eventos Android/bootstrap/JobSnapshot, SQLite ni evidencia/outcomes antiguos.

## Archivos de implementación y pruebas

Dentro de `mobile/tool/f2_09_native/`:

| Archivo | Cambio |
| --- | --- |
| `BoundedProcess.psm1` | Nuevo helper de proceso y streams con plazo compartido. |
| `BoundedProcess.Tests.ps1` |10 casos nuevos con helpers PC finitos, nunca ADB. |
| `Invoke-MinimalProbe.ps1` | Usa helper y clasifica errores cerrados. |
| `Capture-JobSnapshot.ps1` | Consultas individuales acotadas, guard conservado. |
| `MinimalProbeControl.psm1` | Outcome schema2, distinción de fallos y marcas de fase. |
| `MinimalProbeControl.Tests.ps1` | Regresión y8 casos nuevos:47 en total. |

## Comprobaciones ejecutadas

**73 casos aprobados**, contados aparte de Flutter/JVM:47 controlador/adaptadores +16 JobSnapshot +10 procesos locales. Cada suite se ejecutó con `powershell.exe -NoProfile -NonInteractive -File` y exit code0.

- Helpers: salida correcta, stderr privado no exportado, exit no cero, ejecutable inexistente, proceso vivo que vence, pipes heredados de ambos streams y de cada uno por separado, presión simultánea de salida, presupuesto no renovado y argumentos/plazos inválidos. Los descendientes de prueba son finitos y se esperó localmente su terminación; fixtures temporales propios retirados.
- Controlador: falta de JSON frente a error técnico/timeout, códigos allowlist sin mensajes, tiempo simulado de recogida500ms observable, errores solo de recuperación y fallo de logging que no impide restauración; se conservan pruebas previas de orden, guard, bool estricto, UI exacta, preflight y recuperación.
- Capturador: sintaxis de todos los scripts y guard sin Execute; nuevo test del adaptador real extraído por AST sustituye el helper antes de llamarlo y verifica presupuesto/argumentos, **sin ejecutar ADB**.
- No se repitieron analyze/Flutter/JVM ni builds: no cambió la aplicación ni sus paquetes. Estas pruebas locales no acreditan el adaptador en un teléfono, entrega headless ni T-02.

La última app normal sigue siendo6C20.../PID32118, verificada al restaurar el ensayo anterior; el usuario confirmó con «SI» que ve su inventario. Esta tarea no volvió a consultar ni alterar ese estado. Otro ensayo Android necesita autorización independiente y run nuevo; no reutilizar los runs ya armados. No hubo commit, push ni PR.

## Preparación de ensayo posterior autorizado

> Resultados locales históricos de73 casos arriba. La regresión local posterior llega a128; ver el apartado final. No invalida ni reescribe ensayos Android históricos.

El usuario respondió después «AUTORIZO» al próximo ensayo real. Se prepara run nuevo `f2_09_probe_1796350447610001` en `mobile/build/f2-09/20261203-211407-bounded-host-probe/`, con build diagnóstico `--no-pub`, opt-in y defines coincidentes. Se conservan `run.txt`, normal6C20... copiado/hash revalidado (no recompilado) y copia de los cinco scripts/módulos del controlador en `host-controller/`. No cambios nuevos de worker, permisos, dependencias o scripts.

Primer preflight mediante helper acotado: **cero dispositivos autorizados detectados**. No se instaló ni abrió la app ni se armó el run; APK diagnóstico todavía en compilación. La instalación/observación quedan pendientes de conexión única autorizada y de comprobar build/aislamiento/hashes. No se reinició ADB ni el teléfono; no reutilizar ningún run anterior. Este apartado documenta preparación, no resultado Android ni aprobación de T-02.

Tras «LISTO», segundo preflight mediante helper acotado: una conexión autorizada y SHA256 del APK normal realmente instalado6C20... verificados. Sin instalación/apertura/armado todavía; pendiente recibir resultado de compilación e inspeccionar el nuevo APK antes de ejecutar el runner.

Build diagnóstico posterior aprobado237,3s, SHA256 `E40727FAFA77A361908F0C6DDEE98ACF43BF519198D7AEBEEBEA6B4CB368B969`. `apk-isolation-inspection.json` verifica manifest/DEX/kernel, clases/campos/bootstrap solo diagnóstico, tests ausentes, compile37/min26/target36/backupfalse y sin VIBRATE/foreground; run coincidente en DEX/kernel. Normal6C20... revalidado; persiste advertencia previa KGP de compatibilidad futura.

Las cinco copias de scripts/módulos coinciden por hash con los originales comprobados localmente; `host-controller-hashes.json` conserva los hashes. Tras revalidar otra vez conexión y normal instalado, se ejecutó el runner **de la copia conservada**, con espera manual240s/observación150s. Resultado posterior: criterio de entrega no aprobado; limpieza/restauración confirmadas por el controlador e inventario visible confirmado por el usuario. No repetir automáticamente ni sobrescribir evidencia.

## Resultado del ensayo con controlador corregido

- Run `f2_09_probe_1796350447610001` **ya armado/limpiado: no reutilizar**. `device-evidence/outcome.json`, schema2: armed/observationCompleted/cleanupConfirmed/normalRestored true; backgroundVerified false; failureStage collect_before_reopen, **failureCode results_missing**. No timeout de proceso/streams ni error técnico de recogida registrados.
- Marcas host: observe61759→217634ms (**155875ms**); primera recogida217642→219478ms (**1836ms**), iniciada8ms después de terminar observe; segunda recogida219560→221186ms (**1626ms**); open_cleanup221187→223625ms (**2438ms**); UI223629→227596ms (**3967ms**); recogida final229671→233170ms (**3499ms**); restauración233266→253338ms (**20072ms**). En estas fases no se reproduce el hueco host de varios minutos anterior. No demuestra retrospectivamente su causa ni corrige por sí mismo la entrega Android.
-15 snapshots package-only entre1 y145s: job inicialmente waiting y ninguno desde11s; su desaparición no prueba entrega. `collection-01` y `collection-02`:11 archivos cada una, marcador/controller y9 nativos; no resultados first/second ni bootstrap conservados antes de reabrir. Solo pareja inicial sync6ms/async5ms, no nuevas parejas2–12.
- `collection-03`:33 archivos/13 eventos nativos PID4244. Firstscheduled→started: elapsed160442ms/uptime160443ms; looper inicio→stopdeadline160018ms en ambos. Diferencia de1ms compatible con redondeo; no indica deep sleep prolongado ni prueba ejecución del proceso, barrera o causa. Firstposted/dispatcher y worker se recogieron **después de reabrir**, no como entrega en segundo plano. First JSON start2026-12-04T02:23:25.990892Z/completed02:23:26.622499Z, reloj del teléfono; sin second JSON. Sucesor encolado y cancelado al limpiar; firstsucceeded/secondscheduled→cancelled no equivalen a entrega real.
- Controlador confirmó marcador cleaned, cleanupFinishedok, ausencia de NotificationRecord propio, instalación del normal conservado6C20... y Activity propia resumed. Después el usuario respondió **«si lo veo»** al preguntar por su inventario. No se hizo verificación independiente posterior del hash instalado/PID ni se consultó inventario personal por código; no reutilizar el PID32118 de la prueba anterior como estado nuevo.
- La revisión inicial del resultado se limitó a lectura de evidencia local mientras estaba activo Plan mode; al salir de ese modo se registra esta confirmación y se completa documentación, sin nuevas acciones Android. No se repitieron pruebas Flutter/JVM/PowerShell tras este ensayo porque no cambió código. No paquetes, nuevos permisos, limpieza de datos, reinicios, publicación ni otro ensayo automático. Evidencia/outcome originales intactos. **Entrega en segundo plano y T-02 pendientes**.

## Revisión posterior del ciclo de vida de fixtures (solo PC)

Tras el bloqueo local descrito en [inicio del worker](F2-09-inicio-worker.md), el usuario autorizó revisar handles/limpieza sin celular. Los fallos previos quedan conservados: process_timeout3603ms con presupuesto1500ms durante compilación y posterior IOException al retirar un archivo temporal tras siete PASS en la repetición aislada. No se ha establecido la causa exacta de esos eventos ni deben atribuirse automáticamente a carga o a Android.

Diagnóstico instrumentado anterior al cambio: ambos casos de redirección devolvieron stream_timeout (1528/1500ms); los descendientes escribieron inicio/fin propios y los archivos se retiraron. Esto verifica esa ejecución, no reproduce ni explica retrospectivamente el bloqueo anterior. Evidencia `lifecycle-before-change.json`.

Se modificó **solo `BoundedProcess.Tests.ps1`**:

- Antes, el finally lanzaba otro PowerShell para dormir3500/4500ms y suponía que el descendiente había terminado. No observaba su ciclo de vida real; el primer caso de herencia además no tenía finally si fallaba una aserción.
- Ahora `Child-Fixture` conserva PID/hora de creación del descendiente finito mediante sidecar propio y dispone del objeto devuelto por Start-Process. `Complete-Fixture` verifica identidad antes de esperar al proceso concreto; PID reutilizado se rechaza. No mata procesos ni árboles. Si ya no existe el PID, no espera otro proceso.
- La limpieza recibe **los mismos máximos5000/6000ms** que antes, con Stopwatch/tiempo restante, fuera de la llamada medida. Ya no presupone terminación por una espera fija. Un handle retenido sigue haciendo fallar Remove-Item; no hay reintentos silenciosos. El PASS solo ocurre después del finally.
- Se mantienen presupuestos medidos1200/1500/2200ms, márgenes3000/2800/2900ms, clasificación stream_timeout y salida vacía. El helper de producción no se cambió: SHA256 `32DD7EBDEFB5AF42D99D1F5CD81DA37D72DF0E41A9110F460D06E5C417E54C10`, idéntico a la copia archivada del ensayo211407.
- Dos casos nuevos comprueban rechazo de identidad incorrecta y timeout de limpieza: conservan archivos como evidencia y el hijo sigue vivo; después se espera/limpia con su identidad real. El total de esta suite pasa de10 a12.
- Al capturar la primera ejecución ampliada, fragmentos CLIXML de progreso de los nuevos hijos de prueba corrompieron la lectura stderr del PowerShell envolvente. La ejecución directa terminó12/12; se suprime únicamente ProgressPreference en esos dos hijos para no contaminar la salida. No se ocultan errores ni exit codes. La regresión capturada posterior y su repetición terminaron correctamente.

**Resultado final local:**128 casos (12 procesos+19 captura+32 parser proceso+49 controlador+16 jobs), cinco suites exit0; segunda ejecución aislada12/12 también exit0. La preparación local queda comprobada para estas ejecuciones, sin prometer puntualidad absoluta bajo suspensión/carga del SO ni identificar la causa del timeout histórico.

Evidencia no sobrescrita en `mobile/build/f2-09/20261203-225132-host-fixture-lifecycle/`: logs de cinco suites, repetición, diagnóstico previo y `local-regression-summary.json`. El primer `local-regression.json` incluye también las líneas emitidas dentro de su array tests; el resumen separado normaliza solo las cinco suites, sin repetirlas para cambiar resultados. No se repitieron Flutter/JVM/builds porque no cambió código de aplicación/producción; sus resultados190/51 y aislamiento de APK de la preparación anterior siguen siendo los últimos. No ADB, teléfono, paquetes, cachés, nuevo ensayo ni publicación. **Entrega Android y T-02 siguen pendientes**.
