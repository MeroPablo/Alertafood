# AlertaFood — Base Android

Aplicación Flutter exclusivamente Android. Arranca en Inventario y ofrece alta
de alimentos con SQLite. El código F2-06 agrega detalle, edición y eliminación
confirmada, instalada y abierta en el teléfono con autorización y confirmación
visual. F2-07 incorpora gestión de categorías, instalada y confirmada visualmente.
F2-08 añade búsqueda, filtros, resumen y fecha observable, instalada y confirmada
visualmente. POC inicial F2-09 aprobada en Android; app normal restaurada y abierta,
con inventario confirmado visualmente por el usuario. T-02 completa aún no aprobada.
No se muestran datos ficticios en producción.

[R-01](../docs/R-01-recetas-locales.md) añade «Qué cocinar» desde Inventario/Inicio:
ingredientes escritos o elegidos, ocho recetas locales y faltantes/pasos, sin foto,
red ni escritura de existencias. Caducados del inventario excluidos; cantidades,
conservación y alergias deben revisarse por la persona usuaria.212 pruebas Flutter
aprobadas, análisis limpio y build offline/inspección de APK verificados; aún sin
instalación de recetas en Android. APK local2E012F..., no incluido en Git.

## Alcance

- `lib/main.dart`: ProviderScope y arranque de `AlertaFoodApp`.
- `lib/app/app.dart` y `router.dart`: composición, español y navegación GoRouter.
- `lib/core/theme/app_theme.dart`: tema compartido con semilla verde `#2E7D32`.
- `lib/features/dashboard/presentation/welcome_screen.dart`: bienvenida histórica
  conservada, ya no utilizada por el arranque nuevo.
- Android: etiqueta `AlertaFood` y mínimo API 26.
- `lib/core/time/civil_date.dart`: calendario gregoriano estricto y aritmética civil.
- `lib/features/foods/domain/`: reglas de caducidad y cantidades exactas.
- `lib/features/foods/application/` y `presentation/`: inventario, alta, detalle,
  edición y eliminación confirmada, providers,
   puertos/adaptadores y validación reutilizable sin SQL en widgets.
- `lib/features/recipes/`: recetario/motor puro, adaptación de inventario en memoria
  y pantalla `/recetas`; sin nuevas dependencias ni migraciones.

No incluye notificaciones. Inicio se abre desde el icono de casa del Inventario;
el arranque permanece en Inventario durante este incremento.
SQLite de F2-04 ahora se usa por los adaptadores
de F2-05, con apertura diferida y fakes inyectables para pruebas. Backup/transfer
se excluyen mediante manifest y XML compilados; sin garantía universal OEM.

## Dependencias y configuración provisional

El coordinador creó la plantilla con Flutter 3.50.1 / Dart 3.14 y
`flutter create --platforms=android --project-name=alertafood --org=com.example --empty --no-pub mobile`.
Se mantienen `material_ui: ^1.1.0`, `flutter_test` del SDK y
`flutter_lints: ^6.0.0` de la plantilla, además de `flutter_localizations` del SDK.
F2-02 autorizó y resolvió las dependencias: `material_ui`1.12.0 y
`flutter_lints`6.0.0, con sus transitivas. No se agregaron paquetes de negocio.

`pubspec.lock` ya corresponde a `flutter pub get` de F2-02, no al archivo inicial
de la plantilla `--no-pub`. La resolución y los tests no sustituyen la compilación
Android ni validan anticipadamente dependencias futuras.

`com.example.alertafood` es un identificador provisional, no el identificador
definitivo de distribución. Se conserva la firma de depuración de la plantilla:
**no publicar un release** con esta configuración. No se cambiaron versiones
de AGP, Gradle, JDK ni firmas. Se redujeron límites de memoria y concurrencia
en `android/gradle.properties` para diagnosticar el fallo de AAPT2 con poca RAM.

## Comprobaciones

`test/app_test.dart` define pruebas de título, mensaje, locale español y ausencia
de excepciones con texto al 200 % en horizontal, restaurando el tamaño de prueba.
Las dos pruebas widget **pasaron** en F2-02. Se comprobó también la traducción
Material «Cerrar». `flutter analyze --no-pub` terminó sin incidencias después de
retirar un import de localización ambiguo. El primer build debug falló porque
faltaba NDK28.2.13676358 y la descarga automática no reconoció el paquete.
El NDK ya quedó instalado y verificado con la CLI Android actual. El segundo
build falló al arrancar AAPT2 dentro de Gradle. AAPT2 arrancó directamente y
el runtime estaba presente; con límites locales de memoria/concurrencia
reducidos, el tercer build **terminó correctamente** y generó
`build/app/outputs/flutter-apk/app-debug.apk`. Se verificó el archivo con AAPT2
y SHA256 y se repitieron análisis y las dos pruebas, correctos. Con permiso
expreso posterior se instaló por ADB y se abrió en TECNO BG6/API33; Android
confirmó proceso activo y actividad en primer plano. El usuario confirmó
«SI LA VEO»; el APK es debug, no una entrega release.

El coordinador ejecutó formato sobre `lib/` y `test/`, sin cambios pendientes.
Los avisos de lints sin resolver de F2-01 quedaron superados al resolver paquetes.
La prueba de texto ampliado usa la escala de accesibilidad de la plataforma de
prueba, no un `MediaQuery` externo que `MaterialApp` pueda sustituir.

En F2-03 se añadieron 14 pruebas unitarias de fecha/caducidad/cantidad. El formato
acotado, `flutter analyze --no-pub` sin incidencias y `flutter test --no-pub`
con las 16 pruebas aprobadas verifican este incremento, sin nuevo build ni
instalación. No se descargaron paquetes ni se modificaron pantallas.

F2-04 agregó `sqflite`2.4.6, `path`1.9.1 e `integration_test` del SDK con permiso
expreso. Resultado final: formato, análisis limpio, **29 pruebas host y 22 casos
SQLite Android aprobados** en TECNO BG6/API33. Se corrigieron metadatos internos
Android y coordinación de escrituras antes de aprobar la suite. La bienvenida
se restauró mediante instalación manual -r y se confirmó abierta en primer plano.
No hay integración de datos con la interfaz ni pruebas de reinicio del proceso,
otras API o workers. Backup/transfer sigue pendiente antes de datos reales.
Usar `test_driver/database_driver.dart` con `flutter drive --use-existing-app`
y APK construido directamente desde `integration_test/database_test.dart`;
no usar el bootstrap de `flutter test` ni su cleanup con desinstalación.

F2-05 agregó Riverpod3.5.0 y GoRouter18.1.5. Análisis limpio y 51 pruebas host
aprobadas; build normal correcto en150,1s. Manifest fusionado y XML empaquetados
confirmados mediante AAPT2. Suite `integration_test/inventory_test.dart` de dos
casos con fixtures `f2_05_test_*` **aprobada en Android** tras autorización.
La reapertura de conexión y reconstrucción UI no equivale a reinicio de proceso.
APK normal identificado: `build/f2-05/20261201-140339/inventory.apk`, instalado
manualmente con -r y abierto en primer plano, sin desinstalar ni borrar datos.
El APK genérico de outputs puede ser la suite de la última compilación: usar
la copia identificada al instalar el inventario, no asumir su entrada.

F2-06 implementa detalle/edición/eliminación confirmada y formulario compartido.
Se corrigieron dos riesgos de identidad reproducidos en tests de cambio de ID.
Resultado local: 82 pruebas aprobadas, análisis limpio y build193,2s correcto;
privacidad conservada en el APK. La suite `integration_test/food_actions_suite.dart`
agrupa tres recorridos aislados, **aprobados en TECNO BG6/API33**. Se corrigió la
sincronización con SnackBar, teclado y transiciones sin modificar producción.
APK normal: `build/f2-06/20261201-154341/food-actions.apk`, instalado manualmente
con -r y abierto en primer plano, sin desinstalar ni limpiar datos.
No se modificaron esquema, repositorios SQLite ni dependencias.

El usuario confirmó visualmente F2-06. F2-07 añade `/categorias`, acceso desde
Inventario y diálogos de crear/renombrar/eliminar con confirmación y conservación
de alimentos. Reutiliza el repositorio y la FK existentes sin nuevos paquetes.
Validación local: 111 pruebas host aprobadas y análisis limpio; APK normal
`build/f2-07/20261201-185408/categories.apk` compilado/verificado en 146,4 segundos.
`integration_test/categories_test.dart` aprobada en TECNO BG6/API33 con permiso
expreso: un recorrido compuesto de aproximadamente 79 segundos. Se verificaron
persistencia y conservación de dos alimentos asociados y otro intacto. El helper
requiere reenfocar antes de escribir tras un error; no se modificó producción.
APK normal instalado con -r y abierto en primer plano, sin desinstalar ni limpiar
datos. El usuario confirmó visualmente Categorías y Crear categoría con «SI».

F2-08 deriva búsqueda/filtros y resumen de la lectura local existente sin modificar
repositorios, esquema ni dependencias. La fecha observable se revisa al retomar y
en primer plano como máximo cada minuto, sin receptor Android ni escrituras.
Validación local: 132 pruebas host aprobadas y análisis limpio. Se corrigió una
pérdida de desplazamiento al volver durante recarga, manteniendo su regresión.
Build normal correcto en 114,5 segundos, hash y privacidad compilada verificados:
`build/f2-08/20261201-220734/inventory-overview.apk`, instalado y abierto en primer plano.
`integration_test/inventory_overview_test.dart`
aprobada con permiso en TECNO BG6/API33: un recorrido compuesto de 55 segundos,
fixture aislado, búsqueda/filtros/resumen y reapertura sin alterar datos salvo la
asociación de una categoría eliminada ficticia. Ajuste del harness para revelar
filas construidas bajo demanda. Sin desinstalar ni limpiar datos. Reloj inyectado:
no equivale a probar eventos reales del SO ni reinicio del proceso.

F2-09 incorpora cuatro paquetes fijados: flutter_local_notifications23.0.4,
workmanager0.10.10, flutter_timezone5.1.1 y timezone0.11.2; compileSdk37,
min26/target36 y desugaring2.1.4. SDK35 se instaló automáticamente por Gradle,
además de37.0 autorizado. Sin cambios globales de Java/PATH.
POC exclusiva de `integration_test/notification_probe_test.dart` y sus soportes,
nunca importada por `lib/main.dart`: fixture propio, aviso genérico silencioso
y sucesor observador. **141 pruebas host aprobadas**, análisis limpio5,6s y build
POC107,7s. AAPT2 confirmó exclusiones de vibración/foreground, backup deshabilitado
y XML con9/18 exclusiones. APK y hash en [F2-09](../docs/F2-09.md).
Con autorización «dale», POC Android aprobada: un recorrido compuesto33s con
permiso concedido, aviso genérico, sucesor observador, lectura SQLite ficticia y
fila conservada. JSON `posted`/`observed`, ambos `differentIsolate=true`: aun así,
UI viva no prueba proceso cerrado. Canal eliminado y aviso propio retirado;
Android conserva historial. APK normal restaurado con -r -t y actividad RESUMED:
`build/f2-09/20261202-233047-normal/alertafood-normal.apk`. T-02 sigue pendiente.
Un one-off con UI viva puede reutilizar engine/isolate en otras ejecuciones. Persisten pruebas
de proceso cerrado, periódico, reinicio/Doze, elegibilidad, concurrencia y fallos.
Flutter advierte sobre KGP del plugin para futuras versiones; build actual correcto.
El siguiente ensayo `integration_test/notification_headless_probe_test.dart` está
preparado: **150 pruebas host aprobadas**, análisis limpio11,3s, build66,6s y APK
inspeccionado; dos aperturas, fixture propio y evidencia externa de proceso ausente.
Intento Android autorizado: armado aprobado, proceso no terminado con HOME/am kill,
sin acreditación headless. Tras reconexión, verificación falló por falta de primer
JSON; finally canceló trabajo propio y no había aviso del run. **App normal
restaurada y RESUMED**, inventario confirmado por el usuario con «si lo veo». Ver [informe](../docs/F2-09-headless.md).
Instrumentación diagnóstica nueva solo en pruebas: contrato/recorder acotados,
eventos por etapa en cache privada y WorkInfo antes/después de cancelar; sin
mensajes libres ni inventario. **166 pruebas host aprobadas**, análisis limpio4,2s
y build86,3s con APK inspeccionado. Ensayo Android autorizado: armado correcto,
sin resultados del worker en la ventana de segundo plano; registros en code_cache,
no cache. Verificación fallida; WorkInfo first running→cancelled y limpieza propia
completada. App normal restaurada/RESUMED, inventario confirmado visualmente con «si».
Prueba local no demuestra resuelto el bloqueo ni ejecución con proceso muerto.
`tool/f2_09_native/` captura restricciones/estados JobScheduler solo del paquete
propio: **16 casos PowerShell offline y24 muestras Android recogidas**. No se
validó entrega; verificación posterior falló por resultado ausente y callback
tardío registró expired. Limpieza completada y app normal restaurada/RESUMED,
inventario confirmado visualmente con «si». No cambia el total histórico166 Flutter; ver
[informe](../docs/F2-09-captura-nativa.md).
Target `tool/f2_09_minimal_probe.dart` sin binding/runner/driver Dart de integración:
184 pruebas host aprobadas, análisis limpio7,5s y build90,3s con APK inspeccionado.
Ensayo Android autorizado: control externo falló por variable HOME de solo lectura;
comparación en segundo plano inconclusa. Recuperación con app reabierta obtuvo
posted/observed y ambos succeeded; limpieza confirmada, app normal restaurada y
RESUMED, inventario confirmado visualmente por el usuario.

Segundo ensayo autorizado tras corregir el control (53 casos PowerShell offline
aprobados):150s completos sin resultados antes de reabrir; firstposted solo
recogido después y sucesor cancelado al limpiar. Limpieza y restauración normal
RESUMED confirmadas, inventario confirmado visualmente por el usuario. No entrega en segundo
plano validada ni T-02 aprobada; [evidencia](../docs/F2-09-prueba-minima.md#resultado-del-segundo-ensayo).

[Instrumentación nativa/Dart de arranque](../docs/F2-09-instrumentacion-arranque.md)
preparada con opt-in exclusivo del build manual debug.190 pruebas Flutter,
15 checks JVM,55 casos PowerShell y2 guardas Gradle aprobados. APK diagnóstico
y normal inspeccionados: instrumentación excluida del normal en manifest/DEX/kernel.
Ensayo Android posterior autorizado: sin native_started/dispatcher/resultados antes
de reabrir tras150s; firstposted solo recogido después, sucesor cancelado al limpiar.
Limpieza y APK normal nuevo restaurado/RESUMED confirmados; inventario confirmado
visualmente por el usuario. No acredita entrega en segundo plano.
El plugin nativo integration_test sigue
autoregistrado por dependencias existentes: ver [límites](../docs/F2-09-prueba-minima.md).
No instalar automáticamente con Flutter ni desinstalar: autorización específica,
instalación manual conservando datos y driver `--use-existing-app` son obligatorios.

[Comparación del looper](../docs/F2-09-sonda-looper.md):190 pruebas Flutter,
32 checks JVM y55 casos PowerShell aprobados. Ensayo interrumpido por USB,
comparación inconclusa; recuperación completada: limpieza confirmada y normal6C20...
restaurado/RESUMED/PID19532 con hash instalado verificado. Inventario confirmado
visualmente por el usuario. No rearmar. Target manual sin flutter drive; entrega sin validar.

[Dos relojes](../docs/F2-09-relojes.md): preparación local aprobada (190 Flutter,
41 JVM,55 PowerShell, análisis/builds/aislamiento). Repetición Android autorizada:
sin resultados esperados antes de reapertura, criterio incumplido, no fallo técnico
de captura demostrado.15 snapshots/ventana150s y hueco posterior del host sin cobertura
continua; workerexpired solo recogido después. Demora646081ms en ambos relojes,
sin indicar deep sleep prolongado ni probar causa. Limpieza y normal6C20...
restaurado/RESUMED/PID32118/hash verificados; inventario confirmado visualmente por el usuario.
Entrega en segundo plano y T-02 sin validar. Runs ya usados; no rearmar.

[Controlador host corregido](../docs/F2-09-control-host.md):73 casos PowerShell
aprobados (47+16+10), plazo compartido proceso/streams y outcome futuro schema2
con fallos cerrados/tiempos por fase. Sin ADB, teléfono, cambios de app ni builds.
No valida la entrega real ni autoriza otro ensayo automáticamente.

Ensayo posterior autorizado del controlador corregido: outcome schema2/results_missing,
observación155,875s/recogida inmediata1,836s, sin timeout registrado. Firstposted solo
recogido después de reabrir; sucesor cancelado. Limpieza/restauración normal confirmadas
por el controlador e inventario confirmado por el usuario con «si lo veo»; hash instalado/PID
posteriores no revalidados independientemente. Entrega/T-02 pendientes; no rearmar.

[Observador de estado del proceso](../docs/F2-09-estado-proceso.md):126 casos PowerShell
locales aprobados; ensayo Android posterior con15 muestras de proceso parsed, identidad
propia coincidente y frozen/pending/cached=false en todas. Sin evidencia de freezer en esos
instantes ni causa confirmada. Outcome results_missing; firstposted solo recogido después
de reabrir, sucesor cancelado. Limpieza/normal6C20.../RESUMED/PID20607/hash instalado
revalidados; inventario confirmado visualmente por el usuario con «SI». Entrega/T-02 sin validar; no rearmar.

[Hora reportada del worker](../docs/F2-09-inicio-worker.md): campo opcional solo en
native_started propio/schema3;190 Flutter y51 JVM aprobados, análisis limpio,
ambos APK compilados/aislamiento verificado. Normal idéntico6C20..., no instalado.
Preparación local comprobada tras mejorar solo la limpieza de fixtures del test:
128 PowerShell aprobados y repetición12/12 de procesos. Helper de producción intacto,
sin relajar límites medidos; fallos históricos preservados, causa exacta no probada.
Sin tocar celular ni nuevo ensayo; entrega/T-02 pendientes.

Ensayo Android posterior autorizado del campo: run1796354872028001 usado/limpiado,
results_missing antes de reabrir. Native_started/firstposted solo recogidos después;
hora reportada próxima al UTC del callback, sin causa confirmada ni entrega validada.
Sucesor cancelado, normal6C20.../RESUMED/PID28734/hash instalado verificados
independientemente; inventario confirmado visualmente con «SI LO VEO». No rearmar.

[Marca en la fábrica](../docs/F2-09-fabrica-worker.md):190 Flutter,128 PowerShell y65 JVM
aprobados, análisis limpio; ambos builds offline/aislamiento comprobados. Referencia
debugCompileOnly2.11.2 autorizada, exclusiva del opt-in; invocación corregida con NDK
ya instalado, sin descargas. Normal nuevoBC285... difiere solo en kernel: conservar
el6C20... probado para restauración futura. Sin ADB ni ensayo nuevo ni inicialización
real Android validada; entrega/T-02 pendientes.

Informes: [F2-01](../docs/F2-01.md), [F2-02](../docs/F2-02.md), [F2-03](../docs/F2-03.md), [F2-04](../docs/F2-04.md), [F2-05](../docs/F2-05.md), [F2-06](../docs/F2-06.md), [F2-07](../docs/F2-07.md), [F2-08](../docs/F2-08.md) y [F2-09](../docs/F2-09.md).
