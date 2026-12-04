# F2-09 — Target manual mínimo, preparación local

**Estado:** preparación local comprobada con **184 pruebas host y53 casos PowerShell offline aprobados**. Primer ensayo interrumpido por HOME readonly; segundo ensayo con control corregido **completó la ventana de150s, sin resultados antes de reabrir**. Primer worker solo recogido después de reabrir, sucesor cancelado durante limpieza: entrega en segundo plano no validada. Limpieza propia y APK normal restaurado/RESUMED confirmados en el segundo ensayo; el usuario confirmó que ve correctamente su inventario. No T-02 aprobada ni nuevos permisos, dependencias, esquema, código `lib/`, publicación o F2-10.

## Ejecución manual autorizada y recuperación

ADB inicialmente no detectaba teléfono; tras «listo» se conectó TECNO BG6. Ambos hashes coincidieron y fixture/marcador del run estaban ausentes. Instalación -r -t SUCCESS y apertura Status ok. El usuario recibió instrucción de pulsar Armar prueba aislada. No se usó flutter drive, integración Android automática ni desinstalación.

Captura nativa separada240s/10s en `mobile/build/f2-09/20261203-083620-minimal/native-observation/`:24 muestras. El usuario pulsó Armar; marcador de PID7665 armado UTC13:46:49.168096 y expiry13:54:49.168096. Controller confirmó scheduled, sin driver Dart.

**Fallo del control externo, no del worker demostrado:** el flujo PowerShell intentó asignar el resultado del envío HOME a `$home`; PowerShell no distingue mayúsculas y `$HOME` es ReadOnly/AllScope (comprobado con Get-Variable). El comando HOME pudo haberse enviado antes del fallo de asignación, pero el control no completó su comprobación ni la espera de150s. Su finally intentó limpieza y restauró la app normal, pero dejó `cleanupMarker=false`, `verificationUi=not_observed`, `normalRestored=true` en `device-evidence/outcome.json`. No ocultar el fallo ni contar esa salida como recorrido aprobado.

La captura empezó mucho antes de la pulsación y solo las últimas3 muestras vieron job5 waiting/TIMING_DELAY. No cubrió los90s completos posteriores al armado: no permite concluir fallo de ejecución en segundo plano. El control debe iniciar/reiniciar su ventana tras **confirmar** armado, sin cambiar la demora del worker para aparentar éxito.

### Recuperación y evidencia recogida

- Se informó al usuario y se reabrió conservadoramente el mismo APK, sin rearmar el fixture, para completar limpieza. El nuevo PID9285 tuvo la actividad abierta; no se acreditó UI ausente ni proceso muerto durante esa recuperación.
- Worker first empezó UTC13:48:25.109517, resultado `posted` y `successorEnqueued=true`, fin13:48:26.065228. Segundo empezó13:48:37.224972 y terminó13:48:37.626869 con `observed`. Ambos: PID9285, recordCount1, thousandths125, zoneResolvedtrue, differentIsolatetrue. Los archivos se copiaron como `result-after-recovery-first.json` y `result-after-recovery-second.json`: **son posteriores a reabrir**, no evidencia de segundo plano.
- Limpieza se pulsó mediante inspección nativa dirigida exclusivamente al botón propio «Verificar y limpiar prueba», aceptando etiqueta text o content-desc y bounds válidos. No se usó framework de integración ni se pulsaron otras vistas. El XML UI temporal del run se eliminó del dispositivo y no se guardó en PC.
- Marcador posterior `state=cleaned` en `marker-after-cleanup.json`, WorkInfo first/second **succeeded** antes/después de solicitar cancelación y evento cleanupFinishedok. La limpieza no transforma succeeded en cancelled. Sin NotificationRecord del run al comprobar. No se preservó el mensaje de veredicto de la vista; no afirmar aprobación de todas sus aserciones internas a partir del marcador, que acredita limpieza.
- APK normal de hash `FD1AE4FBC2B9516512BB61587E715EC013C599CE0288B2575B28B70E1157713E` revalidado y reinstalado -r -t SUCCESS. `am start -W` Status ok, PID9795/actividad RESUMED: **restauración final comprobada**, sin desinstalar ni borrar datos. El usuario confirmó que ve correctamente su inventario.

Resultado: aviso/sucesor observados con app reabierta y recuperación completada; comparación manual-versus-runner en segundo plano **inconclusa por automatización externa**. No atribuir esa interrupción a Android/WorkManager ni repetir automáticamente. La corrección local del control se describe a continuación; no hace falta cambiar permisos ni el inventario.

## Corrección local del control PowerShell (sin teléfono)

**Segundo ensayo autorizado, finalizado:** el usuario escribió «autorizo» después de conocer los53 casos offline aprobados. Build nuevo correcto en83,3s (`--no-pub`), advertencia KGP anterior sin cambios. APK `mobile/build/f2-09/20261203-092356-minimal-corrected/notification-minimal-probe.apk`, SHA256 `A529ADA31313D4BCA1842805432CAD18B7D649003C36F76E22313E3C8783B82F`, run `f2_09_probe_1796307836348001`. AAPT2 confirmó paquete, compile37/min26/target36, allowBackupfalse y ausencia de VIBRATE/foreground. Hash normal revalidado. Se repitieron53 casos PowerShell offline: todos aprobados. Runner real con espera manual240s y observación150s posterior al armado/HOME. Tras «ya», marcador armado UTC del teléfono14:29:29.167603, expiry14:37:29.167603, PID11698. No autoriza publicación ni recordatorios reales.

### Resultado del segundo ensayo

- `device-evidence/outcome.json`: armedtrue, observationCompletedtrue, resultsPresentBeforeReopenfalse, cleanupConfirmedtrue, normalRestoredtrue, backgroundVerifiedfalse y failureStagecollect_before_reopen. Salida de error esperada por ausencia de resultados: **no fue otra interrupción de la ventana del control**. Armado confirmado en reloj monotónico host210942ms; observación empezó211087ms, después de HOME.
- `collection-01` y `collection-02`, ambas anteriores a reabrir: solo marcador armado y evento controller armed/scheduled. **No first/second JSON ni eventos worker**. La segunda recogida conservadora confirmó la ausencia sin reemplazar la primera.
- Captura nativa:15 snapshots propios, parserSupportedtrue. Primero job7 waiting/TIMING_DELAY, siguientes14 sin jobs registrados propios. Es asociación por paquete, no prueba de ejecución/cancelación ni identidad inequívoca run→job. El capturador no consultó continuamente el ID desaparecido.
- Tras reabrir para verificar/limpiar, `collection-03` conservó firstposted, PID11698, differentIsolatetrue, una fila ficticia/thousandths125/zona resuelta y successorEnqueuedtrue. Inicio/fin según reloj del teléfono14:32:11.200357–14:32:11.863241. No second JSON. WorkInfo firstsucceeded antes/después de cancelación solicitada; secondscheduled→cancelled. No se esperó un sucesor durante la limpieza ni se declara recorrido posted/observed completo.
- Marcador cleaned, cleanupFinishedok y ausencia de NotificationRecord propio comprobados por el runner. No se conserva el veredicto textual de las aserciones UI: cleaned acredita limpieza, no recorrido funcional aprobado.
- APK normal restaurado y abierto por runner; consulta externa posterior confirmó actividad propia RESUMED/PID13425. **El usuario confirmó con «si» que ve correctamente su inventario**. Sin desinstalar, borrar datos ni utilizar inventario como fixture.
- `clock-offset-after-trial.json`: medición posterior acotó el reloj del teléfono adelantado entre11,61 y12,72s respecto al PC. No se ajustó ningún reloj. No comparar directamente UTC host de snapshots y UTC teléfono de eventos para afirmar orden; las rondas de recogida y el reloj monotónico del controlador sustentan el orden. No se midió ese desfase antes del ensayo ni se supone constante.

Conclusión: automatización completó observación/recogida/limpieza/restauración, pero **no se validó entrega en segundo plano**. First solo quedó recogido después de reabrir; no demuestra que reabrir fuese la causa ni identifica una causa Android/plugin. No repetir automáticamente, habilitar recordatorios reales ni iniciar F2-10. Ambos procesos PC de observación finalizaron.

Autorización posterior «dale»: corregir y probar solo la automatización local. Se añadieron:

El muestreo externo adicional del segundo ensayo terminó:9 consultas correctas entre UTC host14:29:59.9343236 y14:31:21.2381075, todas con actividad propia no resumed y PID11698 vivo. Evidencia `activity-observation.json` junto al APK nuevo. Esto acredita el estado observado en esos instantes, no proceso muerto ni entrega de un aviso.

- `mobile/tool/f2_09_native/MinimalProbeControl.psm1`: controlador con puertos y reloj inyectables; confirma armado, envía HOME y después inicia una ventana completa de observación. Recoge evidencia antes de reabrir para limpiar y conserva errores acotados por etapa/tipo, nunca mensajes de excepción, XML ni salida ADB en `outcome`.
- `mobile/tool/f2_09_native/Invoke-MinimalProbe.ps1`: adaptadores reales preparados, **no ejecutados con `-Execute`**. Sin ese interruptor no escribe ni llama ADB. Comprueba hashes/run nuevo/salida nueva, acota procesos PC, captura tras armado/HOME y conserva rondas de recogida separadas. Solicita limpieza propia incluso tras una instalación de resultado incierto; intenta restaurar el APK normal aunque fallen observación o limpieza. Cualquier fallo de recuperación queda en eventos y provoca salida de error; faltan resultados antes de reabrir también es fallo, no éxito.
- `mobile/tool/f2_09_native/MinimalProbeControl.Tests.ps1`: **37 casos offline aprobados**, con reloj/puertos falsos y adaptadores extraídos por AST con llamadas externas sustituidas. Incluyen armado tardío/timeout, orden y duración completos, capturador fallido/prematuro, resultados ausentes, instalación incierta, limpieza/restauración fallidas, booleanos estrictos, botón propio exacto text/content-desc, duplicados, bounds inválidos y DTD prohibido. Verifican también sintaxis, UTF-8/BOM donde corresponde y asignaciones sin colisiones con variables automáticas de solo lectura.

Se corrigieron además el reintento de recogida antes de reabrir tras fallos, la propagación de ADB personalizado al capturador, la limpieza del XML temporal tras un dump interrumpido y la coincidencia exacta del archivo `armed`. Los primeros pases encontraron tres defectos del propio harness (selección de evento, paréntesis de `-replace` y propiedad AST incompatible); corregidos antes de la repetición completa. La extracción AST necesitó fijar `PSScriptRoot` para simular el adaptador.

Comprobaciones reproducibles desde la raíz:

```powershell
& './mobile/tool/f2_09_native/MinimalProbeControl.Tests.ps1'
& './mobile/tool/f2_09_native/JobSnapshot.Tests.ps1'
```

Resultado final: **37 + 16 = 53 casos PowerShell offline aprobados**. No se suman a las184 pruebas Flutter anteriores. Sin cambios Dart, no se repitieron análisis/build/pruebas Flutter; tampoco se llamó ADB, instaló APK ni tocó inventario. No se publicó nada.

**Límites:** estas pruebas no acreditan transporte USB, tiempos reales de plugins, entrega en segundo plano ni restauración en un dispositivo. `normalRestored` combina instalación/apertura sin error y actividad propia RESUMED; sigue siendo necesaria la confirmación visual del inventario. `backgroundVerified` permanece siempre false. El capturador conserva su limitación de no seguir IDs omitidos en snapshots posteriores. Otro ensayo exige autorización nueva y APK/run nuevo: el artefacto anterior ya se utilizó. No se habilitan recordatorios reales ni F2-10.

## Resultado local y artefacto conservado

- Formato acotado aplicado a cinco archivos; análisis final sin incidencias en7,5s y **184 pruebas host aprobadas en60s**, incluidas18 nuevas del target manual.
- Build debug correcto en90,3s; advertencia KGP de Workmanager para futuras versiones de Flutter persiste.
- APK: `mobile/build/f2-09/20261203-083620-minimal/notification-minimal-probe.apk`.
- SHA256: `AA29593826DE594F0B9EF01A212BCB1152A12242D5D996D34A03A1092986404C`.
- Define `F2_09_MINIMAL_RUN` / `run.txt`: `f2_09_probe_1796304883750001`. La caducidad real se calcula al pulsar Armar, no con esta fecha del nombre.
- AAPT2 confirmó compile37/min26/target36, `allowBackup=false`, XML9/18 exclusiones y ausencia de VIBRATE, permisos foreground y SystemForegroundService.
- No se ejecutaron ADB, instalación ni pruebas Android en esta preparación. Las16 pruebas PowerShell previas no se suman a184 Flutter. Los dobles host no acreditan plugins/SQLite reales del nuevo target.
- APK normal restaurado al finalizar: `mobile/build/f2-09/20261202-233047-normal/alertafood-normal.apk`, SHA256 `FD1AE4FBC2B9516512BB61587E715EC013C599CE0288B2575B28B70E1157713E`, revalidado antes de instalar.

## Comparación que se prepara

Los ensayos previos terminaron su test/driver antes de esperar al worker. La revisión del SDK no encontró cancelación explícita en el cierre normal con `--use-existing-app`, pero no demostró por qué el worker no dejó resultados en la ventana observada. Este target usa arranque Flutter ordinario y botones manuales, sin `IntegrationTestWidgetsFlutterBinding`, `testWidgets`, driver ni finalización del runner en el teléfono. No promete corregir el problema: permite comparar el flujo conservando el mismo worker, paquetes y reglas del fixture.

**Límite importante:** `integration_test` sigue declarado como dev_dependency; la inspección de `GeneratedPluginRegistrant.java` muestra `IntegrationTestPlugin` nativo registrado automáticamente. No se cambia pubspec ni la generación. Por tanto, esta comparación quita binding/runner/driver **Dart**, no demuestra un APK completamente libre de ese plugin nativo. Los imports de proyecto alcanzables desde el target se revisaron:18 archivos sin imports `package:integration_test`, `package:flutter_test` o `package:flutter_driver`, ni sus bindings/driver.

## Archivos exclusivos del ensayo

- `mobile/tool/f2_09_minimal_probe.dart`: entrada manual normal y pantalla española; nombre validado antes de acceder a almacenamiento. Define inválido muestra error sin acceder a inventario/plugins de datos.
- `mobile/tool/minimal_probe/minimal_probe_controller.dart`: estado puro, bloqueo de doble pulsación y armado único, mensajes acotados, verificación y limpieza aunque falle el recorrido. Nunca expone mensajes internos de plugins.
- `mobile/tool/minimal_probe/minimal_probe_evidence.dart`: ciclo interno posted/observed, cantidad/filas ficticias, zona resuelta, PID válido, UTC/orden/plazo y comparación de snapshot por campos sin depender del orden JSON. Permite mismo PID: **no acredita headless**.
- `mobile/tool/minimal_probe/minimal_probe_store.dart`: adaptador de fixture, marcador `<run>_minimal.json`, registro one-off normal y operaciones de verificación/limpieza por su propio run. No consulta `alertafood.db`. Reutiliza el worker/contrato/diagnóstico ya preparados; sus archivos están bajo integration_test/support pero no importan el framework Dart.
- `mobile/test/minimal_probe_test.dart`: dobles host del puerto, contrato de evidencia y vistas manuales sin plugins reales.

Ninguno se importa desde `lib/main.dart`. No se modifica el target anterior ni se debilita su requisito de PID distinto para la prueba headless. No se llama a `cancelAll`, se elimina una BD ni se reutilizan artefactos de una ejecución anterior.

## Ciclo manual futuro, no ejecutado

1. Build directo con `--target=tool/f2_09_minimal_probe.dart` y `--dart-define=F2_09_MINIMAL_RUN=f2_09_probe_<timestamp nuevo>`. Conservar APK/run/hash y APK normal antes de cualquier instalación autorizada. **No usar flutter drive ni flutter test Android para este target.**
2. Instalación manual conservadora -r -t y apertura, únicamente con autorización específica posterior. Arranque solo revisa marcador/BD propios; no inicializa el dispatcher ni encola nada.
3. El usuario pulsa **Armar prueba aislada**. Se exige permiso de avisos previamente concedido, sin pedirlo de nuevo. Fixture nuevo con una fila ficticia, snapshot, PID/fecha UTC y entrada persistidos; demora90s y caducidad8min. La fecha límite se calcula al pulsar, no al compilar o abrir la pantalla. Estado armado no equivale a entrega. Reabrir con marcador previo no rearma ni crea otra fila.
4. Salir a Inicio, sin forzar cierre; preservar captura nativa y JSON/eventos propios **antes** de reabrir. No descartar el aviso. El worker first publica genérico/silencioso; successor observa sin repostear. Si no hay evidencia o vence el plazo, no presentar éxito ni forzar nuevo aviso. La observación con PID vivo solo acredita segundo plano, nunca proceso muerto.
5. Después de preservar resultados o declarar timeout/expiración, abrir y pulsar **Verificar y limpiar prueba**. Tanto éxito como fallo de inspección intentan limpieza por tag/aviso/canal propios; error de limpieza queda explícito. El marcador cleaned impide nuevo armado y la BD/JSON se conservan.
6. Confirmar externamente finalización/estado nativo y ausencia del aviso, restaurar el APK normal verificado con -r -t, abrirlo y pedir confirmación visual de inventario. La limpieza solicita cancelación; ni WorkInfo cancelled ni el retorno del método garantizan detener una instrucción ya activa. No cambiar permisos/batería, reiniciar ni borrar datos para facilitar el ensayo.

## Riesgos y comprobaciones

### Diagnóstico local posterior al segundo ensayo

Tras «sigue», revisión de código resuelto y evidencia local, **sin ADB, instalación, cambios de paquetes ni nuevo ensayo**. No se modificaron fuentes Dart/Kotlin ni la caché de paquetes. Hallazgos comprobados:

| Punto | Fuente local revisada | Conclusión limitada |
| --- | --- | --- |
| Demora | `minimal_probe_store.dart:110–126`, `workmanager_android-0.10.9/lib/workmanager_android.dart`, `WorkManagerUtils.kt:200–235` | El target pide90 segundos; el adaptador usa `Duration.inSeconds` y Android `TimeUnit.SECONDS`. No se encontró confusión segundos/milisegundos en esta ruta. No significa ejecución puntual garantizada. |
| Worker nativo | `workmanager_android-0.10.9/.../BackgroundWorker.kt:110–223` | `startWork` pasa por loader, construcción de FlutterEngine, resolución del callback y arranque Dart antes de recibir la señal de disponibilidad. La evidencia propia actual no observa por separado estas etapas. |
| Handshake | `workmanager-0.10.10/lib/src/workmanager_impl.dart:218–249`, `BackgroundWorker.kt:412–450` | Dart registra manejadores y envía `notifyBackgroundChannelInitialized`; el worker envía la tarea después de esa señal. La existencia de este protocolo no demuestra que ocurrió en el ensayo. |
| Watchdog | `BackgroundWorker.kt:196–210`, `DartInitializationWatchdog.kt` | El timeout de30s se arma **después** de `executeDartCallback`; no limita toda la espera desde `startWork` ni cada plugin dentro del callback. Utiliza Handler del looper principal: no es evidencia externa de que el timeout se ejecutase. |
| Primer diagnóstico propio | `notification_probe_worker.dart:42–55`, `probe_diagnostic_io.dart:20–29`, `probe_diagnostic.dart:118–143` | `dispatcher_entered` solo va a debugPrint, no al artefacto recogido. `entered` se intenta después de recibir/validar tarea y depende de IO asíncrono best effort. Su ausencia no distingue scheduler, arranque de motor, handshake, entrada rechazada o fallo de escritura. |
| Plugin de integración nativo | SDK `integration_test/android/.../IntegrationTestPlugin.java:35–42` | Al adjuntarse registra un MethodChannel; no se encontró ahí una espera bloqueante de resultados. No justifica retirar dependencia ni atribuirle el retraso; tampoco descarta todas las interacciones del plugin. |
| Observabilidad nativa disponible | `workmanager_android-0.10.9/.../WorkmanagerDebugHandler.kt:31–89` | Existe API pública `WorkmanagerDebug.setCurrent` con callbacks de estado/excepción. Por defecto son no-op. Permite añadir evidencia sin editar el paquete; no informa por sí sola cada etapa del arranque. |

El SDK de Flutter se leyó bajo `LOCALAPPDATA/AlertaFoodToolchain/flutter`; paquetes resueltos bajo `LOCALAPPDATA/Pub/Cache/hosted/pub.dev`. Las rutas `...` de la tabla abrevían `android/src/main/kotlin/dev/fluttercommunity/workmanager/` o `src/main/java/dev/flutter/plugins/integration_test/`, según el archivo. La versión Dart incluye soporte comentado de ejecución in-process; no se infiere por esos comentarios que el worker Android observado utilizara el motor UI: la ruta Android revisada construye un motor propio.

**Conclusión:** no hay corrección causal demostrada para aplicar. Repetir el mismo ensayo solo ampliaría un registro que no observa el intervalo nativo→Dart. La propuesta siguiente recibió después «autorizo» para **preparación y pruebas locales, sin teléfono**; véase [instrumentación de arranque](F2-09-instrumentacion-arranque.md) para su estado y comprobaciones:

1. Preparar instrumentación exclusiva de un build diagnóstico, mediante la API pública `WorkmanagerDebug`, instalada al iniciar el proceso para no depender de tener una Activity abierta. Mantener la app normal sin esa instrumentación y no editar paquetes de caché. Requiere revisar el encaje en `mobile/android/app/build.gradle.kts` y manifest/source set diagnóstico, además de nuevas fuentes Kotlin exclusivas del ensayo.
2. Registrar solo run/phase validados, estado de lista cerrada, PID, reloj monotónico/UTC y tipo de error acotado; nunca `TaskDebugInfo` completo, inputData, mensajes/stack de excepción ni inventario. Los callbacks sin run identificable no se atribuirían al ensayo. Persistencia best effort acotada, sin notificaciones/IO de red y sin dejar que errores del logger interrumpan el worker.
3. Complementar con evidencia de entrada al dispatcher que no dependa de SQLite ni de otros plugins, sin encolar ni publicar nada desde ese registro. Distinguir entrada del dispatcher de entrada a la función de tarea. Probar sus contratos localmente antes de compilar y no prometer observar etapas internas no expuestas por la API pública.
4. Si se amplía el capturador, seguir IDs previamente vistos y conservar por separado `missing/query_failed`, nunca convertir desaparición en éxito. Medir desfase PC/teléfono antes/después de cualquier futuro ensayo, sin ajustar relojes.

Riesgos a revisar: instrumentación altera tiempos, exclusión real del APK normal, callbacks concurrentes y reinicios de proceso, eventos sin asociación al run y pérdida de registros. Comprobación prevista: pruebas host/offline de filtrado y fallo de persistencia, análisis/build y verificación de que el APK normal no contiene la instrumentación. **Prepararla no autorizaría instalar ni repetir el ensayo en el teléfono**. No se requieren permisos, cambios de batería, dependencias nuevas, recordatorios reales ni F2-10. En esta revisión solo se comprobó contenido/referencias documentales; no se ejecutaron nuevas pruebas Flutter ni Android.

- Esta preparación no instala ni utiliza ADB. Los tests host usan puertos falsos: no acreditan SQLite/WorkManager/notificaciones reales en este target.
- La UI no se arma automáticamente, evita dobles llamadas mientras hay una operación pendiente y prohíbe rearmar tras artefactos existentes/error. Verificación fallida no se transforma en éxito; limpieza fallida no se anuncia completada.
- El permiso debe seguir concedido; denegación/bloqueo se informa como armado fallido, sin repetir solicitudes. Diagnósticos en cache privada best effort pueden desaparecer o alterar tiempos; no prueban exactamente una entrega.
- El capturador nativo actual consulta IDs encontrados en cada snapshot; aún no implementa seguimiento de IDs previamente vistos que desaparezcan de la enumeración. No interpretar ese hueco como cancelación.
- Primera comprobación local encontró un import redundante de widgets, retirado. Análisis posterior limpio3,5s; regresión completa encontró un fallo del harness de texto200%: ensureVisible no encontraba el botón aún no construido por ListView. Se cambió el test a scrollUntilVisible, sin modificar la UI por ese fallo. **18 casos focalizados aprobados** (aprox1s) y repetición completa184 aprobada antes del build. No hay resultado Android ni T-02 aprobada.
