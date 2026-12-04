# Decisiones aceptadas — Fase 1

**Estado: línea base aceptada por el usuario.** Tras presentar el resumen agrupado y preguntar si aceptaba el conjunto, el usuario respondió **«si acepto»**. Se aceptan PF-01 a PF-12, la matriz de calidad y PT-01 a PT-04 como diseño, preservando las aprobaciones previas. Esto no autoriza implementación, instalaciones ni publicación.

El usuario pidió completar Fase 1 y posteriormente aceptó el diseño agrupado. Se conserva la redacción original de las recomendaciones como trazabilidad de lo presentado; donde se lee «propuesta», «recomendación» o «pendiente de aprobación» respecto de PF/PT, su estado de decisión queda actualizado por este registro. Permanecen pendientes las verificaciones de funcionamiento y compatibilidad, no la aceptación funcional del conjunto.

## 1. Base ya confirmada

- Android, Flutter, Dart, SQLite, operación local e interfaz en español.
- Caducado: fecha anterior a hoy; próximo: 0–3 días; vigente: más de 3. Estados excluyentes.
- Fecha local; recálculo al abrir, retomar y cambiar de día con la aplicación abierta.
- Caducidad pasada permitida al registrar y editar, con advertencia.
- Categoría opcional y etiqueta «Sin categoría»; siete iniciales; creación, renombrado y eliminación de iniciales y propias. Eliminación confirmada que conserva los alimentos. Nombres no vacíos y unicidad ignorando mayúsculas y espacios extremos.
- Cantidad positiva, hasta tres decimales; coma o punto; unidad obligatoria entre unidad, g, kg, ml y L; sin redondeo silencioso.
- Una notificación diaria agrupada a las 09:00 locales, sin caducados; al tocarla abre los próximos actuales. Altas/ediciones después de las 09:00 no generan aviso inmediato.
- Explicación y permiso al configurar recordatorios; inventario operativo si se deniega; acceso a ajustes sin solicitudes repetidas. Recuperación del permiso o detección de cambio horario: próximas 09:00, sin duplicados ni retroactividad.

La conciliación tras reinicio/reapertura no tenía confirmación individual al redactar el paquete; quedó aceptada posteriormente mediante PF-06 en la validación conjunta.

## 2. Recomendaciones funcionales aceptadas

| ID de propuesta | Decisiones relacionadas | Recomendación concreta |
| --- | --- | --- |
| PF-01 | DEC-01 | Mostrar «Venció hace N días», «Vence hoy» o «Vence en N días», con singular adecuado y estado textual, no solo color. |
| PF-02 | DEC-02 | Ante un cambio de reloj/zona detectado, recalcular días, estados y resumen sin modificar las fechas guardadas. Verificación al retomar y mecanismo Android de detección sujeto a prueba técnica. |
| PF-03 | DEC-04 | Filtro «Sin categoría». Nombre de categoría de 1 a 50 puntos de código Unicode tras recortar extremos; conservar tildes y espacios internos. Comparación en minúsculas, sin eliminar tildes ni compactar espacios internos. No reponer categorías iniciales que el usuario haya borrado. |
| PF-04 | DEC-05 | Cantidad entre 0,001 y 999999,999 inclusive. Un separador decimal, coma o punto; sin separadores de miles, exponentes ni signos. `1.125` significa 1 con 125 milésimas, no 1125. Rechazar entradas mixtas como `1,234.56`. |
| PF-05 | DEC-06 | Notificación genérica «AlertaFood: revisa tus alimentos próximos a vencer», sin nombres ni cantidades en la pantalla bloqueada. Si no hay elegibles, no mostrar un aviso vacío. |
| PF-06 | DEC-06 | Tras reinicio o reapertura, revisar la programación para las próximas 09:00 locales, sin avisos retroactivos. Si se detecta un objetivo exactamente a las 09:00, permitir el único aviso de esa fecha si sigue pendiente; nunca duplicarlo. |
| PF-07 | DEC-07 | Inventario SQLite como fuente de verdad. Si el guardado se completó y falla el recordatorio, conservar datos y mostrar «Datos guardados; recordatorios pendientes de actualizar». Registrar pendiente y reintentar al retomar y en mantenimiento autorizado; no afirmar éxito completo ni restaurar alimentos eliminados. Cancelar un aviso visible si ya no hay elegibles. |
| PF-08 | DEC-08 | Búsqueda por subcadena de nombre, sin distinguir mayúsculas, conservando tildes y espacios internos. Recortar extremos de consulta; `%` y `_` son literales. Combinar búsqueda y categoría mediante AND. Orden por caducidad ascendente y después ID. |
| PF-09 | DEC-08 | Resumen global con total de registros y conteos caducados/próximos/vigentes, sin sumar cantidades de unidades distintas. Los filtros de Inventario no alteran el resumen. La vista Alertas es la lista 0–3 ya requerida por el aviso; no se añaden filtros genéricos de estado adicionales. |
| PF-10 | DEC-09 | Almacenamiento privado de la app; excluir inventario de respaldo cloud y transferencia Android en lo técnicamente controlable; sin exportación ni sincronización. Advertir límites de fabricantes y que borrar datos/desinstalar puede perder el inventario. SQLite no se declara cifrado. |
| PF-11 | DEC-11 | Nombre de alimento de 1 a 100 puntos de código Unicode tras recorte; rechazar solo espacios y permitir nombres duplicados como registros distintos. Notas opcionales hasta 500 puntos de código. Entrada automática con fecha local del registro; se conserva al editar. Fechas gregorianas válidas entre años 0001 y 9999, sin prohibir caducidad pasada. |
| PF-12 | DEC-12 | Confirmar eliminación permanente de alimento; sin papelera ni deshacer en esta versión. Cancelar no cambia datos. Registro ya inexistente: informar, no recrear. Al salir de un formulario con cambios, confirmar descarte. |

No se equiparan nombres con distintas tildes ni normalizaciones Unicode no especificadas. La comparación básica propuesta usa recorte y minúsculas de Dart; cualquier equivalencia adicional exige modificar y probar esa política.

## 3. Calidad propuesta — DEC-10

| Aspecto | Objetivo propuesto, no resultado medido |
| --- | --- |
| Android | Mínimo API 26 propuesto; matriz API 26, 33 y 36. Supeditado a requisitos nativos de paquetes y autorización; si cambian, revisar diseño antes de instalar. |
| Presentación | Anchos 360 y 800 dp; vertical/horizontal; texto 100 % y 200 %; sin controles inaccesibles por desbordamiento, con desplazamiento. |
| Accesibilidad | TalkBack, foco lógico, etiquetas, estados textuales, objetivos táctiles de al menos 48 dp y contraste comprobado. |
| Datos de prueba | 1.000 registros representativos y 10.000 de estrés; son volúmenes de prueba, no límite de inventario. |
| Rendimiento con 1.000 | Apertura fría p95 ≤3 s; primer listado, búsqueda/filtro y guardado local p95 ≤1 s cada uno. |
| Rendimiento con 10.000 | Apertura fría p95 ≤5 s; restantes operaciones p95 ≤2 s. |
| Medición | 20 repeticiones por operación, p95 por rango más próximo (posición 19 ordenada); registrar también máximo. Compilación release en TECNO BG6/API 33 como referencia propuesta, sin interacción humana ni entrega del sistema de notificaciones en el tiempo de guardado. |
| Usabilidad | Cinco participantes; al menos cuatro completan sin ayuda alta, búsqueda, edición y eliminación. Registrar incidencias; todos deben poder cancelar antes de eliminar. |

Estos umbrales son propios de AlertaFood, no importados de las instrucciones web heredadas. Se aceptan como objetivos de diseño; no se han medido ni demostrado.

## 4. Paquete técnico para aprobación conjunta

| ID | Propuesta | Documento |
| --- | --- | --- |
| PT-01 | Arquitectura modular por funcionalidades, repositorios y lógica pura de fechas/cantidades; Riverpod sin generación y GoRouter | [Arquitectura](arquitectura.md) |
| PT-02 | SQLite versionada; cantidad exacta en milésimas enteras; categoría nullable; índices y metadatos de conciliación y primera fecha permitida de recordatorio para excluir ediciones tardías de avisos retrasados | [Base de datos](base-datos.md) |
| PT-03 | Siete vistas y navegación Android, estados de carga/error/vacío y accesibilidad | [Pantallas y navegación](pantallas-navegacion.md) |
| PT-04 | Aviso generado con consulta actual desde trabajo Android persistente; WorkManager como candidato adicional y ejecución aproximada, no alarma exacta | [Arquitectura](arquitectura.md) |

PT-04 exige aceptar que Android puede retrasar u omitir ejecución bajo restricciones. En caso de cierre entre reclamar una entrega y mostrarla, se propone privilegiar evitar duplicados y no reenviar una entrega incierta; puede omitirse un aviso. No se promete exactamente una vez. Si esta tolerancia no es aceptable, se revisará el mecanismo antes de implementar alertas.

Las versiones de paquetes son una fotografía de candidatos, no un lockfile resuelto ni una afirmación de compatibilidad nativa. Se requiere resolver y compilar posteriormente en una tarea autorizada.

## 5. Registro de aceptación y límites

El mensaje **«si acepto»**, en respuesta a la solicitud de aceptar el conjunto, fija la línea base PF-01 a PF-12, calidad y PT-01 a PT-04 sin excepciones comunicadas. La aceptación incluye las limitaciones descritas de privacidad Android, ejecución aproximada de recordatorios y ausencia de garantía de entrega exacta. No convierte candidatos/versiones observadas en dependencias resueltas ni pruebas pendientes en resultados satisfactorios.

El cierre documental y su aceptación son distintos de autorizar Fase 2 o de recibir la palabra `APROBADO` para publicar. No se ha hecho commit, push ni configurado un remoto.
