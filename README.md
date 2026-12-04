# AlertaFood

Aplicación móvil para **Android**, orientada a gestionar el inventario doméstico de alimentos, controlar sus fechas de caducidad y reducir el desperdicio mediante notificaciones locales.

## Estado del proyecto

**Último incremento: [R-01, qué cocinar](docs/R-01-recetas-locales.md).** Ocho recetas locales a partir de ingredientes escritos o seleccionados del inventario, sin foto ni IA externa y sin modificar existencias. Formato comprobado, análisis limpio, **212 pruebas Flutter aprobadas y build offline/inspección de APK verificados**. Esta versión de recetas todavía no se instaló en un teléfono. Recordatorios reales/T-02 siguen pendientes.

Código publicado en [feature/importacion-inicial](https://github.com/MeroPablo/Alertafood/tree/feature/importacion-inicial), con [PR #1](https://github.com/MeroPablo/Alertafood/pull/1) abierto contra main. [Resultado y límites](docs/publicacion-github.md): no fusionado; GitHub exige habilitar a `luis149` como colaborador antes de asignarle revisión. No es una publicación en Play Store.

**Fase 2: POC inicial F2-09 aprobada en Android.** Análisis limpio, **141 pruebas host y un recorrido aislado de notificaciones/SQLite aprobados**. APK normal restaurado y abierto; el usuario confirmó que ve correctamente su inventario. T-02 completa sigue pendiente: no acredita proceso cerrado, periódico, reinicio/Doze ni recordatorios funcionales sobre inventario real. Pruebas adicionales y publicación requieren autorización independiente.

Siguiente [ensayo sin proceso UI](docs/F2-09-headless.md): **150 pruebas host aprobadas**, análisis limpio y APK inspeccionado. Armado Android correcto, pero proceso no terminó y verificación falló por ausencia de resultado: **headless no acreditado**. Tras reconectar se limpió el ensayo y restauró/abrió la app normal; el usuario confirmó «si lo veo» al comprobar su inventario.

Instrumentación diagnóstica posterior: **166 pruebas host aprobadas**, análisis limpio y APK inspeccionado. Ensayo Android autorizado, sin ejecución en segundo plano validada; registros recuperados de `code_cache`, ensayo limpiado y app normal restaurada/abierta; el usuario confirmó con «si» que ve su inventario correctamente. T-02 y la causa concreta del bloqueo siguen pendientes.

[Captura nativa dirigida](docs/F2-09-captura-nativa.md): **16 casos PowerShell offline aprobados y24 muestras Android recogidas**; job4 observado en espera de demora, sin entrega validada. Ensayo limpiado y app normal restaurada/abierta; inventario confirmado visualmente por el usuario con «si». No son pruebas Flutter adicionales ni aprobación T-02.

[Prueba mínima manual](docs/F2-09-prueba-minima.md): **184 pruebas host y53 casos PowerShell offline aprobados**. Segundo ensayo con automatización corregida completó150s sin resultados antes de reabrir; firstposted solo recogido después, sucesor cancelado al limpiar. Limpieza confirmada y app normal restaurada/RESUMED; inventario confirmado visualmente por el usuario. Entrega en segundo plano y T-02 siguen sin validar.

[Instrumentación de arranque](docs/F2-09-instrumentacion-arranque.md):190 pruebas Flutter,15 checks JVM,55 casos PowerShell y2 guardas Gradle aprobados. Ensayo Android posterior:150s sin native_started/dispatcher/resultados antes de reabrir; firstposted solo recogido después. Limpieza confirmada, APK normal nuevo restaurado/RESUMED e inventario confirmado visualmente por el usuario. Entrega en segundo plano no validada.

[Sonda del looper](docs/F2-09-sonda-looper.md):190 pruebas Flutter,32 checks JVM y55 casos PowerShell aprobados. Ensayo Android interrumpido por USB, comparación inconclusa; solo primera pareja sync/async registrada al armar. Recuperación completada: limpieza, APK normal6C20... restaurado/RESUMED/PID19532 y hash instalado verificado; inventario confirmado visualmente por el usuario. Sin entrega validada.

F2-08 añade búsqueda literal y filtros AND en Inventario y resumen global en Inicio. No hay recordatorios reales. Último APK normal restaurado: `mobile/build/f2-09/20261203-222752-reported-worker-start/alertafood-normal.apk` (hash instalado6C20... y RESUMED/PID28734 revalidados independientemente; inventario confirmado visualmente por el usuario con «SI LO VEO»). Las pruebas utilizan archivos ficticios separados del inventario normal, sin desinstalar ni limpiar datos.

Estado diagnóstico adicional: [dos relojes](docs/F2-09-relojes.md); preparación local aprobada (190 Flutter,41 JVM,55 PowerShell, análisis/builds/aislamiento). Repetición Android autorizada: resultados esperados ausentes de ambas recogidas previas a reapertura, criterio incumplido, no fallo técnico de captura demostrado. Ventana150s y15 snapshots, luego hueco host sin cobertura continua; workerexpired solo recogido después. Demora646081ms en ambos relojes, sin indicar deep sleep prolongado ni probar causa. Limpieza y normal6C20... restaurado/RESUMED/PID32118/hash verificados; inventario confirmado visualmente por el usuario. Entrega en segundo plano y T-02 sin validar. No rearmar.

Actualización técnica local: [controlador del PC corregido](docs/F2-09-control-host.md),73 casos PowerShell aprobados (47 controlador +16 captura +10 procesos). Presupuesto compartido para proceso/stdout/stderr, clasificación de fallos y marcas por fase; sin ADB ni teléfono. No acredita entrega real ni cambia los resultados históricos.

Ensayo Android posterior de ese controlador: observación155,875s y recogida inmediata1,836s, sin timeout registrado; fallo cerrado **results_missing** antes de reabrir. Firstposted solo recogido después, sucesor cancelado. Limpieza/restauración normal confirmadas por el controlador e inventario confirmado por el usuario. Entrega en segundo plano y T-02 siguen pendientes; no rearmar.

Preparación diagnóstica local adicional: [observador de estado del proceso integrado](docs/F2-09-estado-proceso.md),126 casos PowerShell aprobados. Ensayo Android posterior:15 muestras de proceso parsed, todas frozen/pending/cached=false con identidad propia coincidente; no evidencia de freezer en esos instantes, sin excluir otras causas. Resultado results_missing antes de reabrir; firstposted solo recogido después, sucesor cancelado. Limpieza/normal6C20.../RESUMED/PID20607 verificados, inventario confirmado visualmente por el usuario con «SI». Entrega/T-02 sin validar; no rearmar.

Preparación local de [hora reportada de entrada del worker](docs/F2-09-inicio-worker.md): análisis limpio,190 Flutter y51 JVM aprobados; APK diagnóstico/normal compilados y aislamiento verificado. Tras mejorar solo la limpieza de fixtures del test de procesos, **128 casos PowerShell aprobados**, más repetición12/12; límites medidos y helper de producción intactos. Preparación local comprobada, fallos históricos conservados. Sin celular ni nuevo ensayo; no valida entrega/T-02.

Ensayo Android posterior autorizado del nuevo campo: results_missing antes de reabrir, native_started/firstposted solo recogidos después; timestamp reportado próximo al UTC del callback, sin evidencia de entrada muy anterior ni causa confirmada. Limpieza/sucesor cancelado y normal6C20.../RESUMED/PID28734/hash instalado verificados; inventario confirmado visualmente con «SI LO VEO». Entrega/T-02 sin validar; no rearmar.

Preparación local de [marca en la fábrica](docs/F2-09-fabrica-worker.md): análisis limpio,190 Flutter,128 PowerShell y65 JVM aprobados; ambos APK offline/aislamiento comprobados tras corregir classpath e invocación. Referencia de compilación existente autorizada, solo diagnóstico. Normal nuevoBC285... cambia solo kernel respecto al6C20... anterior; este último sigue conservado para restauración. Sin celular ni nuevo ensayo; no valida inicialización real/entrega/T-02.

## Alcance de la primera versión

- Registrar, consultar, editar y eliminar alimentos.
- Organizar alimentos por categorías y buscar o filtrar el inventario.
- Identificar alimentos caducados y próximos a vencer mediante días calendario.
- Mostrar un resumen del inventario.
- Sugerir recetas de un recetario local por ingredientes escritos o seleccionados (ampliación R-01).
- Generar notificaciones locales y conservar los datos en el dispositivo.
- Funciones principales sin conexión e interfaz en español.

No incluye backend, API remota, web ni iOS. El registro de usuarios no es obligatorio. Escaneo de códigos, reconocimiento de imágenes, nube e inventarios compartidos siguen siendo funciones futuras no autorizadas. R-01 autoriza solo recetas locales sin fotografías, no reconocimiento ni generación mediante IA.

## Tecnologías

- **Flutter y Dart:** aplicación Android.
- **SQLite:** almacenamiento local.
- **Notificaciones locales Android.**
- **OpenCode:** coordinación con agentes especializados.
- **Git:** control de versiones.

Se mantienen Riverpod3.5.0, GoRouter18.1.5, sqflite2.4.6 y path1.9.1. F2-09 añade flutter_local_notifications23.0.4, workmanager0.10.10, flutter_timezone5.1.1 y timezone0.11.2 para la prueba técnica, sin activarlos en la app normal. compileSdk37, mínimo26 y target36. Backup/transfer se excluyen en lo controlable; sin promesa de cifrado ni garantía universal OEM. La compilación no demuestra ejecución headless ni recordatorios funcionales.

## Documentación

1. [DERCAS.md](DERCAS.md): objetivos, alcance, requisitos, reglas de negocio y fases.
2. [AGENTS.md](AGENTS.md): instrucciones de trabajo, responsabilidades y aprobación de cambios.
3. [Informe de Fase 0](docs/fase-0.md): entorno verificado, resultados, limitaciones y próximos pasos.
4. [Historias y criterios de aceptación](docs/requisitos.md): 15 historias, trazabilidad, confirmaciones y propuestas.
5. [Decisiones agrupadas](docs/decisiones-fase-1.md): línea base aceptada y registro de aprobación.
6. [Pantallas y navegación](docs/pantallas-navegacion.md): vistas, rutas, formularios y accesibilidad.
7. [Arquitectura](docs/arquitectura.md): estructura, contratos, dependencias y recordatorios.
8. [Base de datos](docs/base-datos.md): diseño SQLite y migraciones no destructivas.
9. [Plan de pruebas](docs/plan-pruebas.md): matriz de diseño y alcance de las comprobaciones parciales realizadas.
10. [Informe de Fase 1](docs/fase-1.md): cierre aceptado, verificaciones y propuesta de próximas tareas.
11. [F2-01](docs/F2-01.md): estructura y pantalla inicial creadas; evidencia de preparación.
12. [F2-02](docs/F2-02.md): dependencias, análisis, pruebas y build debug verificados; incidencia AAPT2 y ajuste local documentados.
13. [F2-03](docs/F2-03.md): reglas de fecha/cantidad, 14 pruebas nuevas y límites de integración.
14. [F2-04](docs/F2-04.md): SQLite v1, repositorios, 29 pruebas host y 22 casos Android aprobados; bienvenida restaurada.
15. [Informe general de avance](docs/informe-avance.md): corte histórico hasta F2-03; actualización posterior en F2-04. El archivo general estaba bloqueado al intentar actualizarlo y se conservó sin cambios.
16. [F2-05](docs/F2-05.md): inventario y alta, 51 pruebas host, suite Android de dos recorridos aprobada, privacidad verificada e instalación normal confirmada.
17. [F2-06](docs/F2-06.md): detalle, edición y eliminación confirmada; 82 pruebas host y tres recorridos Android aprobados, APK normal instalado.
18. [F2-07](docs/F2-07.md): gestión de categorías; 111 pruebas host y recorrido Android aprobados, APK normal instalado.
19. [F2-08](docs/F2-08.md): búsqueda, filtros, resumen y fecha observable; 132 pruebas host y recorrido Android aprobados, APK normal instalado.
20. [F2-09](docs/F2-09.md): preparación de notificaciones y POC inicial; T-02 y teléfono pendientes.

Los originales `DERCAS.md.docx` y `AGENTS.md.docx` se conservan sin cambios. Los documentos de Fase 1 constituyen diseño aceptado, no funcionalidades implementadas ni pruebas de aplicación superadas.

## Estructura actual

```text
AlertFood/
├── .gitignore
├── .opencode/
│   └── agents/
│       ├── coordinador.md
│       ├── analista.md
│       ├── arquitecto.md
│       ├── flutter-developer.md
│       ├── database-developer.md
│       ├── qa-tester.md
│       └── reviewer.md
├── AGENTS.md
├── AGENTS.md.docx
├── DERCAS.md
├── DERCAS.md.docx
├── README.md
├── docs/
│   ├── fase-0.md
│   ├── fase-1.md
│   ├── F2-01.md
│   ├── F2-02.md
│   ├── F2-03.md
│   ├── F2-04.md
│   ├── informe-avance.md
│   ├── requisitos.md
│   ├── decisiones-fase-1.md
│   ├── pantallas-navegacion.md
│   ├── arquitectura.md
│   ├── base-datos.md
│   └── plan-pruebas.md
└── mobile/
    ├── android/
    ├── lib/
    ├── test/
    ├── pubspec.yaml
    └── README.md
```

La estructura de `mobile/lib` separa arranque, composición, tema, bienvenida, fecha civil (`core/time`) y reglas de alimentos (`features/foods/domain`). Las reglas aún no están conectadas a pantallas. El resto de la arquitectura se añadirá solo con sus tareas autorizadas.

## Comprobar el entorno Android

Desde una terminal nueva con las herramientas en `PATH`:

```powershell
flutter --version
dart --version
flutter doctor -v
adb devices -l
flutter devices
```

Para probar posteriormente en un teléfono, desbloquearlo, activar depuración USB y autorizar el ordenador. ADB debe mostrar `device`, no `unauthorized`. No compartir identificadores de dispositivos en reportes públicos.

La advertencia de Visual Studio para aplicaciones Windows no impide trabajar exclusivamente para Android. No se necesita un emulador si se utiliza un teléfono físico compatible.

`mobile/pubspec.yaml` ya existe, pero F2-01 se creó con `--no-pub`. Resolver dependencias, ejecutar análisis/pruebas o compilar se realizará al autorizar la validación correspondiente; no repetir `flutter create` sobre archivos ya implementados. Ver [README móvil](mobile/README.md).

## Trabajo con agentes y DERCAS

Cada tarea seguirá **Definir → Especificar → Revisar → Construir → Asegurar → Documentar y cerrar**. Se trabaja una tarea a la vez, con criterios verificables y aprobación antes de cambios importantes.

El perfil `coordinador` es principal y delega a los otros seis perfiles. Analista, arquitecto y reviewer trabajan en solo lectura. Los desarrolladores y QA tienen edición limitada por rol y comandos específicos sujetos a confirmación. Las búsquedas de contenido y las consultas a documentación oficial requieren confirmación.

Las herramientas no autorizadas están denegadas por defecto en estos perfiles. Las reglas no son un sandbox: pruebas, formato o compilación pueden ejecutar código y generar archivos. Los bloqueos deben reportarse, no eludirse. Las tareas de mantenimiento de Git requieren un agente autorizado distinto de estos perfiles restringidos.

## Git y privacidad

El repositorio se inicializó en `main`, sin commits ni remoto. El `.gitignore` excluye secretos habituales, claves de firma, bases de datos locales, cachés y artefactos generados; no reemplaza una revisión de los archivos antes de publicarlos. Las plantillas `.env.example` deben contener solo valores ficticios o vacíos.

Los documentos, perfiles y el futuro `pubspec.lock` de la aplicación no están excluidos. No se ha realizado staging ni publicación.

No hacer `git commit`, `git push` ni crear un Pull Request sin recibir exactamente **`APROBADO`**. Una autorización de edición no equivale a autorización de publicación. Cuando exista un remoto autorizado, el flujo exige una rama por tarea y revisión de `luis149`; no fusionar sin su autorización explícita.
