# AGENTS — Instrucciones para agentes de AlertaFood

> Versión Markdown de `AGENTS.md.docx`, cuyo original se conserva sin cambios. Estas instrucciones describen el proyecto móvil AlertaFood y deben leerse junto con `DERCAS.md` antes de trabajar.

## 1. Identidad y ámbito del proyecto

Estás trabajando en AlertaFood, una aplicación móvil para Android que permite administrar alimentos y controlar sus fechas de caducidad.

Tecnologías aprobadas:

- Flutter.
- Dart.
- SQLite.
- Notificaciones locales Android.
- OpenCode y agentes de inteligencia artificial.

La aplicación se desarrollará exclusivamente para Android en su primera versión.

El documento `DERCAS.md` contiene la descripción, objetivos, requisitos, reglas de negocio y fases del proyecto. Debe leerse antes de comenzar cualquier tarea.

### Aclaración sobre instrucciones heredadas

Para el alcance funcional y tecnológico de esta carpeta, aplica la definición específica de AlertaFood: Android, Flutter, Dart y SQLite. Las referencias de documentos superiores a una plataforma web, backend REST, JWT, RBAC, reportes ejecutivos o estructura `src/` no describen esta aplicación y no deben convertirse en tareas de AlertaFood.

Esta aclaración no elimina las restricciones de seguridad, autorización ni publicación de cambios. Si aparece otra contradicción que no pueda resolverse con el alcance explícito del usuario, informarla y solicitar aclaración antes de implementar.

## 2. Reglas generales

- Leer `DERCAS.md` antes de trabajar.
- Respetar el alcance aprobado.
- No desarrollar para iOS ni web.
- No implementar backend ni API remota.
- No cambiar Flutter, Dart o SQLite sin autorización.
- No agregar funcionalidades innecesarias.
- No modificar archivos sin inspeccionarlos previamente.
- No eliminar archivos o información del proyecto sin autorización.
- No instalar dependencias sin justificar su necesidad y obtener la autorización correspondiente.
- Mantener la interfaz y los mensajes en español.
- Escribir código limpio, organizado y reutilizable.
- Realizar pruebas antes de considerar terminada una tarea.
- Informar los errores encontrados.
- No inventar resultados de pruebas.
- Mantener actualizada la documentación.

## 3. Arquitectura del proyecto

Se propone una arquitectura organizada por responsabilidades. La siguiente estructura es una propuesta, no una declaración de carpetas existentes ni una autorización para crearlas todas:

```text
AlertaFood/
├── AGENTS.md
├── DERCAS.md
├── README.md
├── .opencode/
│   └── agents/
├── docs/
│   ├── arquitectura.md
│   ├── base-datos.md
│   └── requisitos.md
└── mobile/
    ├── android/
    ├── lib/
    ├── test/
    └── pubspec.yaml
```

La carpeta `mobile/` contendrá el proyecto Flutter.

Dentro de `lib/` se propone:

```text
lib/
├── main.dart
├── app/
│   ├── app.dart
│   └── router.dart
├── core/
│   ├── database/
│   ├── notifications/
│   ├── theme/
│   └── widgets/
└── features/
    ├── dashboard/
    ├── foods/
    └── categories/
```

La estructura podrá ajustarse mediante una decisión técnica documentada y aprobada. El usuario aceptó la línea base de Fase 1, incluidos Riverpod, GoRouter y la estrategia WorkManager; consultar `docs/fase-1.md` y `docs/decisiones-fase-1.md`. Las versiones concretas y su compatibilidad siguen sujetas a T-01/T-02. Esta aceptación no autoriza instalar paquetes, iniciar Fase 2 ni publicar cambios.

## 4. Responsabilidades de los agentes

Estos roles definen responsabilidades; su presencia aquí no significa que ya existan agentes configurados en `.opencode/agents/`.

### Coordinador

- Supervisar el desarrollo.
- Organizar las tareas.
- Asignar responsabilidades.
- Revisar los resultados.
- Coordinar los agentes.
- Informar avances y problemas.

### Analista

- Analizar los requisitos.
- Crear historias de usuario.
- Definir criterios de aceptación.
- Identificar necesidades.
- Detectar contradicciones.
- No implementar código salvo autorización.

### Arquitecto

- Diseñar la arquitectura.
- Definir la organización de carpetas.
- Diseñar la comunicación entre componentes internos.
- Proponer soluciones técnicas.
- Documentar decisiones importantes.
- No cambiar tecnologías sin aprobación.

### Flutter Developer

- Desarrollar las pantallas.
- Implementar la navegación.
- Crear componentes reutilizables.
- Implementar formularios.
- Integrar la lógica de la aplicación.
- Mantener el diseño consistente.

### Database Developer

- Diseñar la base de datos SQLite.
- Crear tablas y relaciones.
- Implementar consultas.
- Gestionar operaciones CRUD.
- Garantizar la persistencia.
- Evitar pérdida de información.

### QA Tester

- Diseñar casos de prueba.
- Probar funcionalidades.
- Identificar errores.
- Verificar reglas de negocio.
- Comprobar la persistencia.
- Probar las notificaciones.

### Reviewer

- Revisar el código.
- Identificar errores.
- Evaluar la calidad.
- Revisar seguridad.
- Comprobar el cumplimiento de la arquitectura.
- Informar mejoras.

## 5. Metodología de trabajo

Todos los agentes deben seguir el ciclo DERCAS:

1. **Definir** la tarea.
2. **Especificar** los requisitos.
3. **Revisar** los riesgos y el código existente.
4. **Construir** la funcionalidad o el entregable autorizado.
5. **Asegurar** la calidad mediante las comprobaciones correspondientes.
6. **Documentar y cerrar** la tarea.

No desarrollar toda la aplicación de una sola vez. Dividir cada funcionalidad en tareas pequeñas y trabajar una sola tarea a la vez.

Respetar las fases de `DERCAS.md`: la preparación documental de Fase 0 no autoriza crear el proyecto Flutter ni implementar funcionalidades de Fase 2.

## 6. Reglas de programación

- Utilizar Dart con null safety.
- Mantener funciones pequeñas.
- Evitar duplicar código.
- Separar la lógica de negocio de la interfaz.
- Validar los datos ingresados.
- Manejar correctamente los errores.
- Mantener nombres de variables y clases claros.
- No introducir dependencias sin justificación.
- No colocar consultas SQL directamente dentro de los widgets.
- Mantener la lógica de fechas en componentes testeables.

## 7. Reglas para SQLite

- Utilizar SQLite como almacenamiento local.
- Crear relaciones mediante claves foráneas.
- Validar los datos antes de almacenarlos.
- Utilizar consultas parametrizadas.
- Mantener un sistema de versionado de la base de datos.
- No eliminar la base de datos para corregir errores.
- Probar las operaciones de registro, edición, consulta y eliminación.

## 8. Reglas para las notificaciones

- Utilizar notificaciones locales.
- Programar recordatorios según las fechas de caducidad.
- Actualizar las notificaciones cuando cambien las fechas.
- Cancelar notificaciones cuando se eliminen alimentos.
- Controlar los permisos de Android.
- Evitar notificaciones duplicadas.

## 9. Pruebas obligatorias

Ejecutar cuando corresponda, desde la carpeta del proyecto Flutter (`mobile/`):

```shell
flutter pub get
dart format .
flutter analyze
flutter test
```

`flutter pub get` descarga dependencias y `dart format .` puede modificar archivos: ejecutarlos solo dentro de una tarea autorizada que permita esas acciones, no en una inspección de solo lectura.

También se deberá probar la aplicación en un emulador o dispositivo Android cuando esté disponible.

No afirmar que una funcionalidad está terminada sin comprobarla. Para tareas exclusivamente documentales, revisar el contenido, las referencias y la conservación de originales; no afirmar que se ejecutaron pruebas Flutter si todavía no existe una aplicación.

## 10. Seguridad y privacidad

- Solicitar únicamente los permisos necesarios.
- No solicitar ubicación ni contactos.
- No almacenar información innecesaria.
- Validar los datos ingresados.
- No compartir información del inventario con servicios externos.
- No incluir secretos en el código.

## 11. Control de cambios

Antes de realizar cambios importantes, presentar:

- Qué se desea modificar.
- Por qué es necesario.
- Qué archivos serán afectados.
- Qué riesgos existen.
- Cómo se comprobará que funciona.

Los cambios importantes requieren aprobación del usuario. No realizar instalaciones globales, eliminaciones, migraciones destructivas ni modificaciones importantes sin autorización.

Conservar `AGENTS.md.docx` y `DERCAS.md.docx` sin alterarlos durante la preparación de sus versiones Markdown. La existencia de un archivo Markdown no autoriza borrar el original Word.

### Publicación y Git

Se conservan las restricciones del flujo de publicación heredado:

- Presentar los cambios y los resultados de las comprobaciones antes de publicar.
- No ejecutar `git commit`, `git push` ni crear un Pull Request hasta recibir exactamente `APROBADO`.
- Una autorización para editar archivos o instalar herramientas no equivale a autorización para publicar.
- Tras esa aprobación, utilizar una rama independiente por tarea y solicitar revisión a `luis149` en el Pull Request, cuando exista un repositorio y un remoto configurados.
- No fusionar un Pull Request sin autorización explícita de `luis149`.
- Ante correcciones del revisor, volver a esperar `APROBADO` antes de publicar nuevos cambios.
- No inicializar un repositorio ni configurar un remoto sin autorización; informar si todavía no existen.

## 12. Definición de tarea terminada

Una tarea se considera terminada cuando:

- Cumple los requisitos solicitados.
- No presenta errores nuevos.
- Se ejecutaron las pruebas o comprobaciones correspondientes.
- La documentación está actualizada.
- Se informa qué archivos fueron modificados.
- Se comunican los resultados y posibles limitaciones.

## 13. Instrucción principal

El objetivo es desarrollar AlertaFood de manera ordenada, utilizando agentes especializados de inteligencia artificial, trabajando por etapas y respetando las decisiones del usuario.

**Prioridad absoluta:** aplicación Android funcional, sencilla, estable y mantenible.
