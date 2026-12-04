# F2-09 — Captura dirigida de JobScheduler, preparada

**Estado:** captura real completada con **24 muestras**, parser corregido y **16 casos offline aprobados**. No se validó entrega en segundo plano/headless. Verificación posterior falló por primer resultado ausente; worker tardío registró caducidad y se limpió el ensayo. **APK normal restaurado y abierto**; el usuario confirmó con «si» que ve su inventario correctamente. No T-02 aprobada; no recordatorios reales ni cambios del inventario.

## Resultados y cierre del ensayo

- `native-observation/`:24 muestras supported=true, UTC05:54:18–05:58:15 del3 de diciembre. Job propio observado ID4 en muestras0003–0006, flags `waiting` y restricción no satisfecha `TIMING_DELAY [0x80000000]`; las siguientes muestras no listaron jobs propios. Asociación solo por paquete: no declarar correlación exclusiva first/second ni éxito/cancelación por desaparecer de una muestra.
- Tras completar la captura se activó Plan y se pidió volver a Build para analizar/limpiar/restaurar. La recuperación se retomó horas después con «comienza». Antes de abrir se recogieron marcador y eventos propios: solo controller entered/armed del PID393, estado armado scheduled; first/second de resultado ausentes. No se forzó un nuevo trabajo ni se rearmó el run.
- Armado UTC05:54:52.097658, expiry06:02:49.830023. Antes de reinstalar para limpiar, consulta directa del **ID4 realmente observado** devolvió `ready`, paquete `stopped=false` y sin proceso de la app. Esto no reconstruye el intervalo anterior ni acredita callback/entrega. La ausencia en snapshots no puede usarse como prueba de cancelación definitiva. No hay causa raíz confirmada del retraso.
- Mismo APK de prueba reinstalado conservando datos para nueva apertura de verificación, PID3428. Driver a app existente falló con exit1: «No hay evidencia del primer worker». Eventos worker de esa apertura: entered→pathsResolved→fixtureReady con **code=expired**, UTC13:10:49; transcurrieron horas desde el armado. El plazo impidió usar el fixture para una publicación tardía. No afirmar éxito de aviso ni comparación de snapshot: la verificación falló antes.
- WorkInfo beforeCancel first `running` / second `missing`; afterCancel first `cancelled` / second `missing`; `cleanupFinished=ok`. Sin `NotificationRecord` del run antes de restaurar. Evidencia en `device-evidence/` junto al APK, sin BD personal ni datos de inventario reales.
- Hash normal revalidado `FD1AE4FBC2B9516512BB61587E715EC013C599CE0288B2575B28B70E1157713E`, instalación -r -t SUCCESS, `am start -W` Status ok, PID3923/actividad RESUMED. Forwards propios retirados si existían. **App normal restaurada sin desinstalar ni borrar datos**; inventario confirmado visualmente por el usuario con «si».

La captura nativa sí se ejecutó; el requisito funcional de entrega en segundo plano sigue **no validado**. No repetir automáticamente, no cambiar permisos/batería ni iniciar F2-10. Cualquier diagnóstico nuevo debe contemplar estado nativo antes de reabrir y no atribuir causa a fabricante/plugin sin evidencia.

### Revisión local posterior del cierre del driver

Tras «dale» se revisó código/evidencia en modo de solo lectura, sin ADB, instalación ni nuevas pruebas. En el SDK instalado, `flutter_tools/lib/src/commands/drive.dart:430–464` conserva la app por defecto con `--use-existing-app`, salvo opción explícita contraria. El mensaje observado «Leaving the application running» corresponde a esa rama; no a `driverService.stop`, que en otros flujos sí puede parar/desinstalar. `integration_test_driver.dart:65–87` cierra la conexión y termina el proceso **del driver en el PC**, no demuestra por sí mismo cierre de la app Android. `_callback_io.dart:54–59` tiene cleanup no-op; `IntegrationTestPlugin.java:73–77` solo completa resultados al recibir allTestsFinished. El target propio solo cancela el tag al fallar el armado, no cuando handedOff=true.

No se encontró cancelación explícita del trabajo en ese cierre normal; esto **no descarta efectos indirectos del binding, depuración o ciclo de vida**, ni identifica la causa del retraso. La muestra background-entry conserva PID393 y propiaActivityResumed=false al acabar el armado. No atribuir la desaparición posterior de job4 a un stop del driver sin más evidencia.

Para una comparación controlada se propone **preparar localmente**, con aprobación separada, un target mínimo de prueba sin `integration_test` ni `flutter drive`: botón de armado, fixture nuevo, mismo worker/paquetes y resultados técnicos, con limpieza propia y sin importar el target desde `lib/main.dart`. Antes de volver a probar en teléfono, compilar/inspeccionar y probar contratos en host. No cambiar tecnologías, permisos ni inventario; no ejecutar ni instalar por esta propuesta. El capturador también debería seguir consultando los IDs propios ya observados aunque un snapshot deje de listarlos, identificando esa procedencia sin inferir estado terminal. Ninguna de estas mejoras está implementada aún.

El usuario autorizó después la preparación local del [target manual mínimo](F2-09-prueba-minima.md):184 pruebas host aprobadas, análisis limpio y APK compilado/inspeccionado. Sin nueva instalación/ejecución. El plugin nativo integration_test sigue autoregistrado por las dependencias existentes; se elimina del nuevo flujo el binding/runner/driver Dart, no se afirma eliminar ese plugin del APK. El seguimiento de IDs desaparecidos no se modificó en esta tarea.

## Compatibilidad real y comienzo del ensayo

La conexión USB fue intermitente: tras autorización explícita se reinició el servidor ADB del PC sin cambiar app/datos; hubo estados offline y nuevas desconexiones. Al recuperar conexión se comprobó ausencia del fixture/marcador del run nuevo y ambos hashes. No se instalaron drivers ni se cambiaron permisos/batería.

Primera captura basal detuvo correctamente el parser como `partial_or_unrecognized_format`: se contaron280 registrados y271 cabeceras reconocidas. Revisión estructural en memoria localizó **9 IDs negativos** de otros trabajos; no se extrajeron sus datos. El parser solo admitía números positivos. Se amplió la cabecera a entero con signo, sin relajar UID/paquete/servicio ni filtros de contenido, y se añadió regresión con int32 mínimo propio e ID negativo ajeno. **16 casos offline aprobados**. No es una causa del retraso del worker: es una corrección de recogida.

Evidencia conservada: `mobile/build/f2-09/20261203-004151-native-capture/native-baseline/snapshot-0000.json` (formato parcial) y `native-baseline-signed-ids/snapshot-0000.json` (supported=true, cero jobs propios registrados observados). Esta segunda consulta real validó transporte/formato basal, no ejecución del worker.

Después se inició `native-observation/` con ventana240s e intervalo10s **antes de instalar/armar**. Instalación -r -t y apertura correctas; driver a app existente All tests passed, solo armado, seguido de HOME y muestra de actividad propia no resumed. No am kill, force-stop ni ejecución forzada del job. Recoger resultados/eventos propios de code_cache y terminar captura antes de reabrir/reinstalar para limpiar. No inferir entrega de que el armado aprobase.

## APK nuevo para el ensayo autorizado

- Sin cambios de código ni paquetes; nuevo define/run `f2_09_probe_1796276417173001` para no reutilizar fixtures previos.
- Build debug correcto en89,1s; persiste advertencia KGP de compatibilidad futura.
- APK `mobile/build/f2-09/20261203-004151-native-capture/notification-native-probe.apk`, SHA256 `A424163A52E1CF6C6950F85473D1A587E70AA028CFB1AED77FB763EB1C0C33FF`; run conservado en `run.txt`.
- AAPT2 confirmó compile37/min26/target36, `allowBackup=false`, XML9/18 exclusiones y ausencia de VIBRATE/permisos foreground/SystemForegroundService.
- APK normal restaurado: `mobile/build/f2-09/20261202-233047-normal/alertafood-normal.apk`, SHA256 `FD1AE4FBC2B9516512BB61587E715EC013C599CE0288B2575B28B70E1157713E` revalidado antes de reinstalar; sin limpieza de datos.

## Archivos y alcance

- `mobile/tool/f2_09_native/JobSnapshot.psm1`: parser puro de la sección **Registered N jobs** de dumpsys Android13. Exige UID de usuario0, source package y servicio WorkManager exactos de AlertaFood. Devuelve solo ID, UID, servicio y restricciones de lista cerrada; nunca Extras, datos de trabajos ajenos ni el dump original.
- `mobile/tool/f2_09_native/Capture-JobSnapshot.ps1`: capturador de solo lectura. Sin `-Execute`, no llama ADB ni crea archivos. Con ejecución específicamente autorizada, descubre UID del paquete del usuario0, identifica IDs realmente registrados y consulta esos IDs, no job0 por defecto. Conserva JSON propios en una carpeta local nueva; no sobrescribe evidencia.
- `mobile/tool/f2_09_native/JobSnapshot.Tests.ps1`:16 casos con fixtures en memoria, sin Pester, paquetes, ADB ni dispositivos. Cubre filtrado, IDs con signo, restricciones, historial, formatos desconocidos, identidad, estados, sintaxis y guardia sin Execute.

El parámetro Run es una **etiqueta de recogida**, no prueba de correspondencia de cada job al fixture. JobScheduler puede contener más de un trabajo propio y su dump no garantiza exponer el nombre único de WorkManager. Se registra explícitamente `association=package_only`; no asignar a first/second ni deducir WorkSpecId sin correlación adicional. Cada job detectado se consulta con su ID real.

## Consultas permitidas por el capturador

1. `adb -s <dispositivo> get-state`.
2. `shell cmd package list packages --user 0 -U com.example.alertafood`.
3. `shell dumpsys jobscheduler`, procesado **en memoria**, sin guardar/sacar el dump global.
4. `shell cmd jobscheduler get-job-state -u 0 com.example.alertafood <id_real_detectado>`.

No instala, lanza ni cancela trabajos; no abre/cierra actividades ni procesos, no pulsa HOME, no usa `run -f`, force-stop, reinicios, cambios de batería/permisos, desinstalación ni limpieza de datos. No lee bases ni inventario. No guarda serial del dispositivo ni salida arbitraria de errores. Solo crea evidencia local cuando se pide Execute y la conexión/UID son válidos.

## Interpretación conservadora

- Solo se analizan trabajos registrados. Historial, cola pendiente y slots no se convierten en nuevas entradas. Flags de `get-job-state` pueden añadir pending/active/ready/waiting; **ready no significa ejecutado ni entregado**.
- Cero trabajos propios en un dump soportado significa cero registrados observados, no éxito ni cancelación demostrada. Un job puede desaparecer entre snapshot y consulta: se marca query_failed_or_job_disappeared, sin inventar estado terminal.
- Cabecera ausente, conteo no reconocido, namespace no soportado, campo ausente o token nuevo producen formato parcial/no soportado; se conserva esa muestra y se detiene, no se presentan como ausencia de trabajo.
- Whitelist API33 de restricciones: CHARGING, BATTERY_NOT_LOW, STORAGE_NOT_LOW, TIMING_DELAY, DEADLINE, IDLE, CONNECTIVITY, CONTENT_TRIGGER, DEVICE_NOT_DOZING, BACKGROUND_NOT_RESTRICTED, PREFETCH, TARE_WEALTH y WITHIN_QUOTA, con máscara hexadecimal opcional. Un formato OEM/futuro distinto requiere revisión, no relajar el filtro a texto libre.
- En desconexión se detiene y conserva muestras anteriores. La duración de observación es acotada (hasta240s configurables), pero llamadas ADB bloqueadas o un intervalo en curso pueden retrasar el final: no prometer deadline exacto ni recuperación automática del dispositivo.
- El script no recoge automáticamente eventos de cache ni logs. En el próximo ensayo autorizado deben preservarse por separado los eventos del run en la ruta descubierta `code_cache/f2_09_diagnostics`, y correlacionarse sin reabrir/reinstalar antes. No volver a asumir `cache` como ruta universal de Directory.systemTemp.

## Comprobaciones locales reproducibles

Desde la raíz, en PowerShell:

```powershell
$ErrorActionPreference = 'Stop'
& './mobile/tool/f2_09_native/JobSnapshot.Tests.ps1'
& './mobile/tool/f2_09_native/Capture-JobSnapshot.ps1'
```

Resultado: **OFFLINE_TESTS_PASSED=15** y guardia PREPARADO. Sintaxis revisada mediante Parser.ParseFile; los tres scripts tienen UTF8/BOM para Windows PowerShell. Primera versión falló el caso de texto privado en constraints; se sustituyó el filtro genérico por tokens cerrados y se añadió rechazo de palabras arbitrarias en mayúsculas. No se filtraron datos reales: eran fixtures en memoria. Una invocación envolvente consultó un LASTEXITCODE nativo antiguo tras ejecutar un .ps1 y reportó fallo espurio; la repetición correcta usó excepciones/ErrorActionPreference Stop y finalizó exit0. No confundir éxito de script PowerShell con un LASTEXITCODE heredado.

No se repitieron Flutter tests/analyze/build: no cambió Dart, dependencias, esquema ni APK. Las166 pruebas Flutter y el APK instrumentado anterior conservan su evidencia histórica; **no sumar las15 de PowerShell como si fueran181 pruebas Flutter**. Parser/guardia probados con fixtures; transporte ADB y formato TECNO reales aún no probados con este capturador.

## Próxima ejecución, solo tras autorización específica

Antes de ejecutarlo, preparar un run nuevo y su APK de prueba si se necesita encolar otro ensayo, conservar APK normal y organizar captura **antes** de abrir/armar para no perder los primeros eventos. El capturador es independiente del armado/driver; no reemplaza la limpieza/restauración manual. Ejemplo de plantilla, no ejecutada:

```powershell
& './mobile/tool/f2_09_native/Capture-JobSnapshot.ps1' -Execute `
  -Device '<dispositivo autorizado>' -Run 'f2_09_probe_<timestamp válido>' `
  -DurationSeconds 150 -IntervalSeconds 10 `
  -OutputDirectory '<carpeta local nueva de evidencia>'
```

La plantilla contiene marcadores no válidos deliberadamente: no es una orden para ejecutar ahora. No iniciar otro ensayo ni tocar la app normal por esta preparación. Ver [historial y límites](F2-09-headless.md).

## Fuentes de formato consultadas

- [AOSP Android13 JobSchedulerService](https://github.com/aosp-mirror/platform_frameworks_base/blob/android-13.0.0_r1/apex/jobscheduler/service/java/com/android/server/job/JobSchedulerService.java): sección Registered y flags getJobState.
- [AOSP Android13 JobStatus](https://github.com/aosp-mirror/platform_frameworks_base/blob/android-13.0.0_r1/apex/jobscheduler/service/java/com/android/server/job/controllers/JobStatus.java): Source/Service y dumpConstraints.
