# F2-09 — Ensayo preparado sin proceso UI

Ensayo nativo posterior: [24 muestras recogidas y recuperación completada](F2-09-captura-nativa.md),16 casos offline del parser aprobados. Verificación fallida y callback tardío expired; app normal restaurada/abierta e inventario confirmado visualmente con «si». No modifica la conclusión de headless no acreditado.

**Último ensayo instrumentado:** autorizado e instalado, armado aprobado; no se obtuvieron resultados del worker en la ventana observada en segundo plano. Registros recuperados de `code_cache`, no de la ruta `cache` inicialmente consultada. Verificación falló por ausencia del primer resultado, limpieza acotada comprobada y **APK normal restaurado y abierto**; el usuario confirmó con «si» que ve su inventario correctamente. Headless y entrega en segundo plano no acreditados. No se forzó cierre ni se borró inventario.

## Resultado del diagnóstico instrumentado y recuperación

El usuario autorizó instalar/ejecutar el APK instrumentado con datos ficticios, sin forzar cierre y restaurar después la app normal. Tras reconectar con «listo», fixture/marcador nuevos ausentes; instalación manual -r -t y apertura correctas del run `f2_09_probe_1796274566626001`. Armado mediante driver a app existente: All tests passed, **solo armado**, no entrega.

- Armado UTC `2026-12-03T05:15:18.110535Z`; expiry `05:23:15.584969Z`. Evento controller `armed`: `workState=scheduled`.
- HOME sin am kill, force-stop, reinicio ni cambios de batería. Seis muestras durante unos150s: mismo PID26137, actividad propia no resumed; UID inicialmente `2 (TOP)`, después `15 (LAST_ACTIVITY)`. No afirmar proceso muerto ni causalidad de esos estados respecto de `am kill` del intento anterior.
- Primer y segundo JSON de resultado ausentes al recogerlos. El script buscó eventos en `cache/f2_09_diagnostics` y falló. Se activó Plan antes de completar limpieza/restauración; se informó al usuario y se retomó tras cambiar a Build y pedir «comienza».
- **Fallo de recogida localizado:** en este dispositivo `Directory.systemTemp` escribió en `code_cache`, no en `cache`. Se descubrió `code_cache/f2_09_diagnostics` sin leer inventario, recuperando los dos eventos controller del PID26137 (entered/armed); ninguno worker encontrado de ese PID/run en esa recogida. Esto corrige la ruta de extracción, **no prueba que la ejecución en segundo plano funcione ni explica su demora**. La canalización sin coincidencias no creó un archivo de señales previo; no presentar ese archivo como evidencia existente.
- Para limpieza, reinstalación conservadora del mismo APK, sin rearmar; nuevo PID26743. Se observó dispatcher y eventos worker entered/pathsResolved/fixtureReady al reabrir. Esa ejecución con UI abierta no acredita ejecución anterior en segundo plano ni headless.
- Segunda conexión del driver: **exit1**, «No hay evidencia del primer worker». Antes de cancelar: first `running`, second `missing`; después: first `cancelled`, second `missing`; evento `cleanupFinished=ok`. Cancelación interrumpió la ejecución propia; no inferir fallo de zona/SQLite de la última etapa registrada. No se alcanzó la comparación del snapshot ni se acredita publicación.
- Sin `NotificationRecord` del run al comprobar antes de restaurar. Hash normal `FD1AE4FBC2B9516512BB61587E715EC013C599CE0288B2575B28B70E1157713E` revalidado, instalación -r -t SUCCESS y `am start -W` Status ok. PID27770/actividad RESUMED. Puertos propios retirados si seguían registrados. **App normal restaurada sin desinstalar ni limpiar datos**; el usuario confirmó con «si» que ve su inventario correctamente.
- Evidencias técnicas locales: `mobile/build/f2-09/20261203-001100-diagnostic/device-evidence/armed.json`, `process-samples.json` y eventos JSON por run/fase/origen/PID/secuencia/etapa. No se extrajo BD personal ni capturó inventario.

No repetir automáticamente. Próximo diagnóstico, si se autoriza: resolver ruta real de cache y recoger estado del trabajo/señales nativas **antes de reabrir UI o reinstalar**, preservando la distinción entre encolado, ejecución y cancelación. El ensayo está cerrado con resultado de ejecución no validada y recuperación completada; T-02 permanece pendiente.

### Revisión adicional de solo lectura tras «sigue»

Preparación posterior aprobada: [capturador nativo y15 pruebas offline](F2-09-captura-nativa.md). Identifica jobs realmente registrados por UID/paquete/servicio, guarda solo restricciones/flags y no asume job0 ni asociación al run. No ejecutado en el celular; sin nueva instalación, trabajo ni cambios en app/datos.

Sin instalar, abrir, cerrar ni encolar nada nuevo, se consultó el estado actual del paquete. Standby bucket10 (ACTIVE), AppOps RUN_ANY_IN_BACKGROUND y RUN_IN_BACKGROUND sin entradas explícitas y modo predeterminado allow; paquete instalado, no suspendido y `stopped=false`. UID20 (NONEXISTENT) en esa muestra: el proceso ya no estaba vivo, **después** del ensayo/restauración; no demuestra que los trabajos anteriores se ejecutaran sin él. Estas muestras actuales no reconstruyen políticas durante la ventana observada ni descartan restricciones OEM.

Consulta inicial de job0 no encontró registro. El historial filtrado por paquete mostró job3, inicios y cancelación alrededor de la recuperación; no asociar el número0 al ensayo ni confundir registros históricos con trabajo actualmente activo. No aparecieron señales retenidas del PID26137 en la consulta de logcat: evidencia insuficiente para localizar cuándo entró en ejecución nativa durante el intervalo anterior.

Inspección AAPT2 del APK instrumentado: `enable_system_job_service_default=true`, `enable_system_alarm_service_default=false` y `workmanager_test_configuration=false`. La ruta normal de JobScheduler no está deshabilitada por ese recurso ni se compiló en modo de prueba AndroidX. El constructor one-off de la fuente resuelta usa la demora recibida y `Constraints.NONE` si no se suministran restricciones; el fixture no exige red/carga/batería. Esto no demuestra que Android deba entregarlo puntualmente.

No hay causa raíz confirmada ni un permiso explícitamente denegado que justifique pedir más permisos. Antes de repetir, se propone **preparar** una recogida nativa dirigida al job real de esta app: estado/restricciones de JobScheduler y señales del worker durante la espera, más eventos de la ruta code_cache descubierta. No reinstalar/reabrir hasta preservar esa evidencia; no usar `jobscheduler run -f`, alarmas exactas, cambios de batería ni force-stop para obtener un aparente éxito. Un run nuevo y cualquier instalación/ejecución requieren autorización separada. Esta revisión no cambió código ni ejecutó nuevas pruebas Flutter; las166 pruebas host son evidencia de la preparación anterior.

**Estado:** preparación local comprobada: **150 pruebas host aprobadas, análisis limpio y APK compilado/inspeccionado**. Ensayo Android autorizado, **headless no acreditado**: HOME/am kill no terminó el proceso original; verificación posterior falló por ausencia de resultado del primer worker. Tras reconectar se completó limpieza acotada y **APK normal restaurado y abierto**; el usuario confirmó «si lo veo» al comprobar su inventario. Sin reinicio, force-stop, datos personales, trabajos periódicos ni F2-10.

## Intento autorizado y bloqueo

Primero ADB no detectaba dispositivo; tras «listo» reapareció. Hashes POC/normal confirmados y marcador de este run ausente. Instalación manual -r -t y apertura correctas. Driver conectado a app existente: armado **All tests passed**; esto no certifica ejecución del worker.

Marcador leído: origen PID19675, armado `2026-12-03T04:48:46.596424Z`, caducidad `2026-12-03T04:56:44.238442Z` (UTC; fecha civil local2 de diciembre). Tras HOME y `am kill`, PID19675 seguía presente, launcher en primer plano y todavía sin archivos first/second en la comprobación. No se usó force-stop, root ni métodos más agresivos. La comprobación impidió dar por aprobado el requisito de proceso ausente.

Durante la espera acotada de resultados antes de limpieza se desconectó USB (`device not found`). No se recogieron resultados de workers ni se inició la reinstalación para verificación. **La POC sigue como última instalación confirmada; app normal no restaurada todavía.** Armado y diagnóstico conservados en `mobile/build/f2-09/20261202-234325-headless/device-evidence/armed.json` y `process-not-terminated.json`. No atribuir la persistencia del proceso a una causa no diagnosticada.

Al reconectar: recoger first/second si existen y estado del marcador, no rearmar este run. Abrir una nueva ejecución del mismo target para verificación/limpieza (reinstalación conservadora -r -t si se necesita reiniciar el target); puede fallar correctamente por PID igual al original o falta de resultados, pero finally debe limpiar artefactos propios. Comprobar limpieza/finalización y restaurar APK normal verificado, sin borrar datos. Si la caducidad pasó, no declarar entrega tardía por ausencia de JSON ni forzar nuevos avisos. No se autoriza un nuevo intento headless distinto por esta incidencia.

## Recuperación completada tras «ya conectado»

- ADB reconectado, marcador aún `armed`; first/second ausentes, sin inventar entrega. No se rearmó el run.
- Reinstalación conservadora del mismo APK de ensayo -r -t, apertura y driver a app existente. **Verificación fallida**: «No hay evidencia del primer worker» (unos5s); exit real del driver1. El comando envolvente informó el exit explícitamente; su finalización por sí sola no representa aprobación.
- Al reabrir se observó arranque nativo de un worker, no una prueba de ejecución con UI muerta. Finally canceló el tag: logs nativos confirman `Work ... was cancelled`, `WorkerStoppedException` y `executed; reschedule=false` para el trabajo propio. No se deduce una causa raíz de por qué no hubo JSON antes; requiere diagnóstico separado.
- No había `NotificationRecord` del run al comprobar dumpsys antes de restaurar. No se afirma entrega de aviso en este ensayo ni snapshot ficticio comparado: la aserción falló antes de esa comparación. BD/marker y evidencia host conservados.
- Hash normal revalidado `FD1AE4FBC2B9516512BB61587E715EC013C599CE0288B2575B28B70E1157713E`; instalación -r -t SUCCESS, apertura `am start -W` Status ok, proceso activo y actividad RESUMED. **App normal restaurada sin desinstalar ni borrar datos**; inventario confirmado visualmente por el usuario con «si lo veo».
- Retirada de forwards: el puerto inicial ya no existía (mensaje listener not found); el de verificación se retiró. No se modificó configuración global ADB ni permisos del usuario.

Resultado global: **no aprobado/no concluyente para headless**, no repetir automáticamente ni avanzar a F2-10. La aprobación del primer ensayo con UI viva se conserva; esta recuperación no convierte el segundo en éxito.

## Diagnóstico de fuentes y evidencia — 3 de diciembre

Revisión local de solo lectura del código de prueba, evidencia conservada y paquetes resueltos; no nuevos comandos al teléfono ni ejecuciones Android. La causa específica de la permanencia del proceso y de la ausencia de resultados **sigue sin demostrarse**. Hallazgos verificables:

1. La [documentación oficial de ADB](https://developer.android.com/tools/adb#am) indica que `am kill` solo termina procesos que Android considera seguros para terminar. HOME y salida0 de ese comando no garantizan PID ausente. La comprobación que detuvo el ensayo fue correcta. Faltan muestras del estado/importancia del proceso, servicios y depuración en ese momento: no atribuir el bloqueo al fabricante, Flutter o WorkManager sin evidencia. Tampoco sustituir el comando por force-stop ni ampliar sus permisos.
2. En **Android resuelto**, `workmanager_android-0.10.9/.../BackgroundWorker.kt:110–223` crea `FlutterEngine(applicationContext)` y ejecuta el callback persistido, con watchdog de30s para el handshake Dart. Esto explica que pueda observarse otro isolate dentro del mismo PID con UI viva. Los comentarios genéricos de `workmanager-0.10.10/lib/src/workmanager_impl.dart:184–195` sobre ejecución in-process no demuestran reutilización del engine UI en esta ruta Android; no confundir engine, isolate y proceso. Sigue siendo imprescindible demostrar ausencia del proceso original antes del callback.
3. La POC escribe el JSON de resultado **solo al finalizar**. `probeResult/getDatabasesPath`, comprobación de archivo y apertura lógica anteriores al try, o `database.close` y escritura final, pueden fallar sin generar ese JSON. También hay salidas deliberadas sin JSON por entrada inválida, plazo vencido o fixture ausente. Por tanto, «sin first.json» no distingue entre trabajo aún encolado, arranque de engine, callback no invocado, rechazo temprano o fallo de plugin/almacenamiento. Ninguna de esas causas queda confirmada en este intento.
4. `isScheduledByUniqueName` acepta ENQUEUED **o RUNNING** (`WorkmanagerPlugin.kt:210–219`); el armado aprobado no certifica arranque ni éxito. Existe API pública `Workmanager().getWorkInfo(uniqueName)` para observar estado y metadatos disponibles sin actualizar el paquete. El mapeo Android agrupa BLOCKED/ENQUEUED como SCHEDULED, no expone intentos y devuelve `lastFinishedAtMillis=null` (`WorkManagerUtils.kt:90–116`): no inventar estos datos. Su consulta desde UI reabierta no reemplaza la observación externa sin UI ni debe borrar la evidencia anterior.
5. `cancelByTag` nativo responde tras solicitar la cancelación, sin esperar la Operation de AndroidX (`WorkmanagerPlugin.kt:189–198`). Await del wrapper no prueba por sí solo que un worker se haya detenido. En esta recuperación sí hubo logs propios de cancelación y `reschedule=false`; para futuros ensayos conservar estado terminal y evidencia de ausencia de aviso, no fiarse solo del retorno del método.

### Mejora propuesta en el diagnóstico

Instrumentar **solo el ensayo** antes de repetirlo: etapas técnicas de entrada/callback/plugins/lectura/aviso/sucesor, registro acotado de errores sin datos personales y consulta de WorkInfo antes de cancelar, más evidencia externa de estado del proceso. Validar nombres/etapas/serialización en host y compilar/inspeccionar el APK. Archivos previstos: soportes `notification_probe_worker.dart`, un contrato de diagnóstico testeable, `notification_headless_probe_test.dart`, sus pruebas host y documentación; sin cambios en `lib/`, esquema, dependencias, manifest ni caché de paquetes.

Riesgos: la instrumentación puede fallar por sí misma o alterar tiempos; diferenciar evidencia incompleta de fallo funcional y no introducir reintentos que vuelvan a publicar. Comprobar que la limpieza sigue acotada y que los diagnósticos no incorporan inventario, mensajes completos de excepciones ni dumps globales. Requiere aprobar esta preparación; **no incluye nueva instalación/ejecución ni un método más agresivo para terminar procesos**. No repetir el mismo run. La app normal permanece restaurada y confirmada.

### Instrumentación local autorizada posteriormente

El usuario respondió «autorizo» a mejorar **solo la prueba y comprobarla localmente**, sin tocar el celular ni su inventario. Cambios exclusivos de pruebas:

- `support/probe_diagnostic.dart`: contrato puro con fases/nombres validados, PID, secuencia, UTC, origen worker/controller, lista cerrada de etapas/códigos y estado WorkInfo opcional. No campos libres para mensajes, nombres de alimentos, cantidades, rutas o tags. Recorder con sink inyectable; error de registro/fallback no se propaga ni provoca reintento.
- `support/probe_diagnostic_io.dart`: eventos separados y renombrado atómico en `Directory.systemTemp/f2_09_diagnostics` (cache privada Android). No depende de SQLite para registrar la entrada al callback. Nombres por run/fase/origen/PID/secuencia/etapa. Cada intento de evento deja su propia evidencia; `.pending` no equivale a evento completo. Consulta de estado WorkInfo con espera Dart máxima de3s, exclusivamente por nombre propio; no registra tags, outputData, intentos ni fechas finales inexistentes.
- `notification_probe_worker.dart`: señal genérica de dispatcher y registro previo a resolver rutas, luego fixture, zona, lectura, adaptador/aviso, sucesor, cierre y resultado. Los errores se acotan por etapa y código, sin mensaje del plugin. Las salidas por caducidad, fixture ausente o resultado previo quedan diferenciadas; no sobrescriben el resultado anterior. La resolución de rutas y el cierre/escritura ahora tienen manejo de fallo, con evidencia best effort. Permiso denegado/aviso ausente/caducidad no se codifican como entrega válida. No se añaden reintentos ni publicaciones.
- `notification_headless_probe_test.dart`: captura WorkInfo tras armado y de ambas fases antes/después de solicitar cancelación. La captura posterior es una muestra, **no una aserción de estado terminal**; puede seguir running si la cancelación aún se procesa. Conserva finally de limpieza propia y no inicializa dispatcher en verificación.
- `mobile/test/probe_diagnostic_test.dart`: serialización de lista cerrada, separación de identidades/etapas, UTC/PID/secuencia, estados permitidos, códigos de aviso, sink/fallback fallidos y consulta inyectada sin plugins de dispositivo.

La falta de eventos puede deberse a cache perdida, escritura fallida o callback no alcanzado: no es prueba de éxito ni causa raíz por sí sola. Cache puede ser depurada por Android; recoger eventos técnicos y logs antes de reemplazar/abrir UI en un futuro ensayo autorizado, sin leer otros archivos. La instrumentación añade IO y puede alterar tiempos. No es un historial de entrega exactamente-una-vez: reiniciar un recorder con el mismo run/fase/PID puede reemplazar etapas con la misma secuencia; no reutilizar runs ni deducir número de publicaciones de estos archivos. La primera comprobación encontró un lint de llaves en un test, corregido. No se ejecutó ADB, no se instaló APK ni se cerraron procesos en el teléfono durante esta preparación. No cambian `lib/`, esquema, dependencias, manifest ni caché de paquetes.

#### Comprobación final de la instrumentación

- Formato acotado, **análisis limpio en4,2s y166 pruebas host aprobadas en52s** (16 nuevas). Sink/consulta simulados en host; no se afirma acceso real a cache/plugins Android por esos tests.
- Build debug instrumentado correcto en86,3s; persiste advertencia KGP para futuras versiones de Flutter.
- APK: `mobile/build/f2-09/20261203-001100-diagnostic/notification-diagnostic-probe.apk`.
- SHA256: `F5AB7D09507B0C9B8D3258639969C8F4D7AE2A7E878C3666160CE98E183087B8`.
- Run nuevo en `run.txt`: `f2_09_probe_1796274566626001`.
- AAPT2 confirmó compile37/min26/target36, `allowBackup=false`, XML9/18 exclusiones y ausencia de VIBRATE, permisos foreground y SystemForegroundService.
- Referencias Markdown locales revisadas; no imports de POC/Workmanager desde `lib/`. Sin commit/push/PR. App normal continúa restaurada y confirmada; **APK instrumentado no instalado ni ejecutado**.

La siguiente acción posible es un **ensayo diagnóstico aislado autorizado por separado**, recogiendo etapas y estado/importancia del proceso antes de cualquier cancelación. Si no se demuestra ausencia del proceso original, solo acredita comportamiento con app en segundo plano, nunca headless. No prometer que esta instrumentación resuelva la permanencia del proceso; no usar métodos más agresivos para forzar un resultado.

## Evidencia local

- Formato de cuatro archivos revisado (tres ajustados); análisis sin incidencias en11,3s y **150 pruebas host aprobadas en47s** (nueve nuevas de evidencia).
- Build debug del target headless correcto en66,6s; persiste advertencia de KGP para futuras versiones de Flutter.
- APK: `mobile/build/f2-09/20261202-234325-headless/notification-headless-probe.apk`.
- SHA256: `61583BE5A44F43FA48B000CD29200023494616BC0D89CFA35D69BC12B475E927`.
- Define/run conservado en `run.txt`: `f2_09_probe_1796272931936001`.
- AAPT2: compile37/min26/target36, `allowBackup=false`, XML con9/18 exclusiones, sin VIBRATE, permisos foreground ni SystemForegroundService.
- Preparación sin cambios en `lib/`, dependencias ni esquema. APK normal identificado para restauración tras el ensayo autorizado: `mobile/build/f2-09/20261202-233047-normal/alertafood-normal.apk`, hash en [F2-09](F2-09.md); inventario confirmado visualmente antes del ensayo.

## Objetivo y alcance

Comprobar si un trabajo normal puede iniciar el dispatcher y plugins sin el proceso original de AlertaFood, leer un fixture SQLite y publicar un aviso genérico silencioso, seguido de un sucesor que observa sin repostear. No demuestra puntualidad diaria, Doze, reinicio, otros OEM/API ni recuperación de todos los fallos. La POC anterior aprobó con UI viva; no se reutiliza esa evidencia como prueba de proceso muerto.

Archivos exclusivos de prueba, nunca importados desde `lib/main.dart`:

- `mobile/integration_test/notification_headless_probe_test.dart`: dos aperturas del mismo APK, primero armado y después verificación/limpieza. No deja un test UI esperando mientras se termina su proceso.
- `mobile/integration_test/support/headless_probe_evidence.dart`: validación pura de fases, resultados, PID distinto, secuencia y fechas UTC dentro del plazo.
- `mobile/test/headless_probe_evidence_test.dart`: casos válidos y rechazos conservadores.
- El worker existente incorpora `processId`, `startedAtUtc` y `completedAtUtc` a sus JSON técnicos; no se cambia la lógica de alimentos ni el esquema.

Cada APK de este ensayo necesita `--dart-define=F2_09_HEADLESS_RUN=f2_09_probe_<timestamp>`. Define ausente/inválido falla antes de acceder al almacenamiento; usar solo el run de su `run.txt`. El nombre no debe coincidir con ejecuciones anteriores. No reinstalar un mismo run para repetir pruebas: sus artefactos se conservan deliberadamente.

## Fases y datos

1. **Armado:** exige permiso ya concedido, sin solicitarlo de nuevo; rechaza BD previa. Crea un único alimento ficticio, conserva su snapshot y escribe `<run>_armed.json` con entrada, PID original y fecha UTC. Encola un one-off normal con demora mínima de90s y caducidad de8min, inicializando el mismo dispatcher. Cierra conexión y termina el driver sin cancelar el trabajo únicamente si el armado fue correcto. Un driver aprobado aquí significa **armado**, no entrega ni headless. Error de armado intenta cancelar solo su tag.
2. **Intervalo externo sin UI:** tras terminar driver y antes de90s se requiere llevar app a segundo plano y terminar su proceso mediante `am kill` (no force-stop). Debe acreditarse `pidof` sin proceso ANTES de cualquier callback, y ausencia de actividad resumed de AlertaFood. Si el SO no termina el proceso, el callback empieza antes de demostrar su ausencia o la conexión se pierde, resultado no concluyente: no llamarlo headless. No usar `kill -9`, root, cambios de batería ni reiniciar el teléfono para forzar un éxito.
3. **Recogida externa:** sin abrir actividad ni tocar el aviso, esperar de forma acotada los dos JSON y leerlos con `run-as`; conservar también evidencia temporal de ausencia del PID y logs técnicos pertinentes. Registrar PID nuevo del worker y ausencia de actividad propia en primer plano. No leer `alertafood.db`, volcar notificaciones personales ni capturar el inventario. Zona resuelta se registra como booleano, no coordenadas ni datos del inventario.
4. **Verificación/limpieza:** solo después de recoger ambos resultados, o de declarar timeout/expiración, abrir de nuevo el mismo target para verificar y limpiar. Si queda proceso de workers, llevar a segundo plano y usar `am kill` después de su finalización antes de reabrir: se necesita una nueva ejecución del target, no volver a mostrar una actividad ya existente. No force-stop. El marcador hace que esta apertura sea verificación, nunca otro armado. Se exigen `posted`/`observed`, PID distinto del original, tiempos UTC coherentes dentro del plazo, un aviso propio y snapshot de fila intacto. `verified_internal` acredita solo aserciones internas, no reemplaza la evidencia externa del punto2. En finally cancela tag, aviso y canal propios, conservando BD y JSON.
5. **Restauración:** comprobar limpieza acotada y reinstalar con `adb install -r -t` el APK normal identificado en [F2-09](F2-09.md), verificar hash antes, abrirlo y pedir confirmación visual. No usar el APK genérico de outputs, no desinstalar ni limpiar datos. Aunque falle la POC, intentar restaurar mientras la conexión permita comprobarlo; si no, informar estado pendiente.

## Precauciones de ejecución futura

- Preparar todos los artefactos y comandos antes de instalar; la ventana de90s comienza al encolar, no al conectar el driver. Si la ventana no basta, se necesita nueva preparación con run nuevo; no falsear el cierre del proceso.
- Cada apertura usa instalación manual inicial y `flutter drive --use-existing-app` con el driver existente. No usar la instalación ni cleanup Android automáticos de Flutter. Tras `am kill`, no intentar reutilizar la URI/puerto VM del proceso anterior.
- Validar `pidof` vacío y log temporal; un PID distinto o un isolate distinto por sí solos NO acreditan que no hubiese UI viva. Conservar el orden temporal de los eventos. El reloj de pared puede cambiar: si ocurre, considerar evidencia temporal no concluyente, no ajustar el reloj del teléfono.
- El sucesor usa un nombre distinto y no publica. El plazo evita iniciar un callback tardío; no garantiza limpieza si el dispositivo se desconecta ni atomicidad entre comprobar el plazo y mostrar. No hay promesa de exactamente una entrega ante muerte en cualquier instrucción.
- No tocar el aviso durante el ensayo: debe permanecer para comprobarlo y retirarse al verificar. Si el usuario lo descarta, se informa fallo/no concluyente sin volver a mostrarlo automáticamente.
- Ante timeout, guardar evidencia antes de abrir UI; no confundir la ejecución tardía disparada al reabrir con headless. La fase de verificación no inicializa el dispatcher ni registra nuevos trabajos. Una cancelación no garantiza que un callback ya activo se haya detenido: esperar finalización/expiración y comprobar antes de restaurar.
- No utilizar `cancelAll`, borrar bases/archivos o cambiar el permiso del usuario para limpiar. La eliminación de canales puede dejar tombstones internos de Android.

## Criterio de aprobación

Solo aprobar este ensayo si se acreditan **ambas** cosas: (a) ausencia real del proceso original y actividad UI antes de la ejecución, con resultados recogidos sin reabrir, y (b) segundo recorrido de aserciones/limpieza aprobado y APK normal restaurado. El ensayo parcial no cierra T-02 completa. Reinicio/Doze/periódico, denegaciones y demás casos mantienen autorización separada.
