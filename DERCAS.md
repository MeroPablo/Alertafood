# DERCAS — Proyecto AlertaFood

- **Versión:** 1.0.
- **Proyecto:** AlertaFood.
- **Plataforma:** Android.
- **Framework:** Flutter.
- **Lenguaje:** Dart.
- **Base de datos:** SQLite.
- **Herramienta de desarrollo:** OpenCode con agentes de IA.

> Versión Markdown del documento `DERCAS.md.docx`, cuyo original se conserva sin cambios. Esta conversión no aprueba nuevas funcionalidades, dependencias ni decisiones de arquitectura.

## 1. Descripción del proyecto

AlertaFood es una aplicación móvil diseñada para ayudar a las personas a administrar los alimentos que tienen almacenados en sus hogares, controlar sus fechas de caducidad y recibir notificaciones cuando un producto esté próximo a vencer.

El propósito principal es reducir el desperdicio de alimentos mediante una herramienta digital sencilla, práctica y fácil de utilizar.

La aplicación permitirá registrar alimentos, consultar su información, clasificarlos por categorías y recibir alertas de vencimiento.

## 2. Objetivo general

Desarrollar una aplicación móvil para Android que permita gestionar el inventario doméstico de alimentos, controlar sus fechas de caducidad y generar notificaciones oportunas para evitar el desperdicio de comida.

## 3. Objetivos específicos

- Permitir el registro y administración de alimentos.
- Organizar los productos mediante categorías.
- Controlar las fechas de caducidad.
- Mostrar los alimentos próximos a vencer.
- Implementar notificaciones locales.
- Facilitar la búsqueda y consulta de alimentos.
- Almacenar la información de manera local mediante SQLite.

## 4. Alcance del proyecto

La primera versión de AlertaFood estará disponible únicamente para Android.

### Funcionalidades principales

- Registro de usuarios: no será obligatorio en la primera versión.
- Gestión de alimentos: registrar, editar, consultar y eliminar productos.
- Gestión de categorías: organizar alimentos por tipo.
- Control de caducidad: calcular los días restantes.
- Alertas: notificar cuando un alimento esté próximo a vencer.
- Panel principal: mostrar un resumen de los alimentos registrados.
- Búsqueda: localizar alimentos por nombre o categoría.
- Persistencia: conservar los datos en el dispositivo.

### Funciones futuras

- Escaneo de códigos de barras.
- Reconocimiento de alimentos mediante fotografías.
- Sincronización en la nube.
- Compartir inventarios entre familiares.
- Recomendaciones de recetas.
- Aplicación para iOS.

Estas funciones no se desarrollarán en la primera versión sin autorización.

**Ampliación posterior autorizada:** [R-01](docs/R-01-recetas-locales.md) incorpora únicamente sugerencias de un recetario local mediante ingredientes escritos o seleccionados del inventario, en modo de solo lectura. La autorización del usuario no incluye fotografías, reconocimiento, IA remota ni sincronización. Esta nota complementa la línea base; el original Word se conserva sin cambios.

## 5. Tecnologías

| Componente | Tecnología |
| --- | --- |
| Aplicación móvil | Flutter |
| Lenguaje | Dart |
| Plataforma | Android |
| Base de datos | SQLite |
| Notificaciones | Notificaciones locales |
| Navegación | GoRouter (por evaluar) |
| Gestión de estado | Riverpod (por evaluar) |
| Editor y agentes | OpenCode |
| Control de versiones | Git |

Paquetes candidatos:

- `sqflite`: almacenamiento SQLite.
- `flutter_local_notifications`: notificaciones.
- `flutter_riverpod`: gestión de estado.
- `go_router`: navegación.

Las versiones se seleccionarán después de revisar el entorno de desarrollo. Los candidatos no constituyen dependencias aprobadas ni instaladas.

## 6. Requisitos funcionales

| ID | Requisito |
| --- | --- |
| RF-01 | El sistema permitirá registrar alimentos. |
| RF-02 | El sistema permitirá editar alimentos. |
| RF-03 | El sistema permitirá eliminar alimentos. |
| RF-04 | El sistema permitirá consultar el inventario. |
| RF-05 | El sistema permitirá clasificar alimentos por categorías. |
| RF-06 | El sistema calculará los días restantes hasta la caducidad. |
| RF-07 | El sistema identificará alimentos próximos a vencer. |
| RF-08 | El sistema identificará alimentos caducados. |
| RF-09 | El sistema permitirá buscar y filtrar alimentos. |
| RF-10 | El sistema generará notificaciones locales. |
| RF-11 | El sistema conservará la información después de cerrar la aplicación. |
| RF-12 | El sistema mostrará un resumen del inventario. |

## 7. Requisitos no funcionales

- Interfaz intuitiva y fácil de utilizar.
- Diseño adaptable a diferentes dispositivos Android.
- Funcionamiento sin conexión a Internet para las funciones principales.
- Almacenamiento local seguro y confiable.
- Validación de los datos ingresados.
- Código organizado y mantenible.
- Buen rendimiento.
- Permisos Android limitados a los estrictamente necesarios.

## 8. Reglas de negocio

1. Todo alimento debe tener un nombre.
2. La cantidad debe ser mayor que cero.
3. Todo alimento debe tener una fecha de caducidad.
4. Los días restantes se calcularán utilizando días calendario.
5. Un alimento estará caducado cuando su fecha sea anterior al día actual.
6. Un alimento estará próximo a caducar cuando venza dentro de los próximos tres días, incluido el día de vencimiento.
7. Un alimento estará vigente cuando no se encuentre dentro del periodo de alerta.
8. Cuando se modifique la fecha de caducidad, se actualizará su notificación.
9. Cuando se elimine un alimento, se cancelarán sus notificaciones pendientes.
10. La aplicación informará cuando el usuario no haya concedido permisos para notificaciones.

## 9. Modelo inicial de base de datos

### Tabla `categories`

- `id`
- `name`
- `created_at`

### Tabla `foods`

- `id`
- `name`
- `category_id`
- `quantity`
- `unit`
- `expiration_date`
- `entry_date`
- `notes`
- `created_at`
- `updated_at`

Se utilizarán claves primarias y relaciones mediante claves foráneas.

El diseño definitivo deberá establecer los tipos de datos, restricciones y migraciones antes de implementar la base de datos.

## 10. Metodología DERCAS

El desarrollo se organizará mediante seis etapas de trabajo:

| Etapa | Actividad |
| --- | --- |
| **D — Definir** | Identificar el problema, los objetivos, el alcance y las necesidades del proyecto. |
| **E — Especificar** | Establecer los requisitos funcionales, no funcionales, reglas de negocio y criterios de aceptación. |
| **R — Revisar** | Analizar la arquitectura, las tecnologías, los riesgos y las dependencias antes de desarrollar. |
| **C — Construir** | Implementar las funcionalidades mediante tareas pequeñas asignadas a los agentes de IA. |
| **A — Asegurar** | Realizar pruebas, verificar el funcionamiento y revisar la calidad del código. |
| **S — Documentar y cerrar** | Registrar los cambios, resultados, pruebas realizadas y documentación correspondiente. |

## 11. Fases de desarrollo

### Fase 0: Preparación del entorno

- Revisar Flutter y Dart.
- Revisar Android Studio y Android SDK.
- Revisar Java y Git.
- Verificar OpenCode.
- Inspeccionar el entorno y el repositorio.
- Preparar la estructura inicial del proyecto.

### Fase 1: Análisis y diseño

- Definir historias de usuario.
- Diseñar las pantallas.
- Diseñar la navegación.
- Diseñar la base de datos.
- Definir la arquitectura.

### Fase 2: Desarrollo

- Crear el proyecto Flutter.
- Implementar la pantalla principal.
- Implementar el registro de alimentos.
- Implementar la edición y eliminación.
- Implementar SQLite.
- Implementar categorías.
- Implementar el control de caducidad.
- Implementar notificaciones.

### Fase 3: Pruebas

- Probar el registro de alimentos.
- Probar la edición y eliminación.
- Verificar los cálculos de caducidad.
- Probar las notificaciones.
- Comprobar la persistencia de datos.
- Corregir errores.

### Fase 4: Entrega

- Revisar el diseño.
- Optimizar el funcionamiento.
- Preparar la documentación.
- Generar el APK de Android.
- Realizar pruebas finales.

## 12. Organización del trabajo con agentes IA

| Agente | Responsabilidad |
| --- | --- |
| Coordinador | Organizar y supervisar el proyecto. |
| Analista | Analizar requisitos e historias de usuario. |
| Arquitecto | Diseñar la estructura técnica. |
| Flutter Developer | Desarrollar la aplicación. |
| Database Developer | Gestionar SQLite. |
| QA | Ejecutar pruebas. |
| Reviewer | Revisar calidad y seguridad. |

Ningún agente debe modificar archivos importantes sin autorización cuando el cambio afecte la arquitectura o el alcance.

## 13. Riesgos del proyecto

- Problemas de compatibilidad entre paquetes Flutter.
- Errores en el cálculo de fechas.
- Restricciones de Android para las notificaciones.
- Pérdida de información en SQLite.
- Retrasos por exceso de funcionalidades.

Se deberán realizar pruebas frecuentes y mantener el alcance inicial.

## 14. Resultado esperado

Obtener una aplicación móvil Android funcional que permita administrar alimentos, consultar sus fechas de caducidad y recibir alertas oportunas para reducir el desperdicio de comida.

**Principio del proyecto:** desarrollar AlertaFood de manera organizada, incremental y utilizando agentes de inteligencia artificial bajo supervisión.
