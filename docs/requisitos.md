# AlertaFood — Historias de usuario y criterios de aceptación

**Fase:** 1, análisis y diseño. **Tarea:** F1-01, especificación y consolidación para revisión final.

**Estado:** línea base de requisitos aceptada por el usuario mediante «si acepto», tras revisar el conjunto de [decisiones-fase-1.md](decisiones-fase-1.md). Fase 1 cerrada; implementación, instalación de paquetes, pruebas de app y publicación todavía no autorizadas. Las puertas técnicas T-01/T-02 siguen pendientes.

## 1. Fuentes y alcance

Fuentes: [DERCAS.md](../DERCAS.md), [AGENTS.md](../AGENTS.md) e [informe de Fase 0](fase-0.md). El usuario autorizó en conversación el cierre de Fase 0 y el inicio de Fase 1 con historias y criterios, sin publicación.

Actora de todas las historias: persona que administra el inventario doméstico en su dispositivo Android. No se exige cuenta de usuario, backend ni conexión para las funciones principales. Flutter, Dart, SQLite, notificaciones locales y mensajes en español son restricciones existentes, no propuestas nuevas.

No se añaden web, iOS, escaneo, reconocimiento de imágenes, sincronización, inventarios compartidos ni recetas. La arquitectura y el esquema aceptados se describen en sus documentos; las versiones observadas de paquetes requieren validación técnica posterior.

El párrafo anterior corresponde a la línea base de Fase1. La ampliación posterior [R-01: recetas locales](R-01-recetas-locales.md), autorizada por el usuario, añade solo sugerencias por ingredientes escritos/seleccionados. No autoriza fotografías ni cambia los requisitos históricos o la puerta T-02.

Los criterios siguientes forman la especificación aceptada. Cada criterio se identifica mediante historia y número, por ejemplo `HU-01/CA-1`. Las reglas existentes siguen en DERCAS y el detalle DEC/PF/PT aceptado se consolida en la sección 6. Las notas de formulación anteriores se actualizan por esa aceptación, no por supuestos de implementación.

## 2. Fechas y estados: reglas y ejemplos

### Reglas documentadas

- Usar días calendario, no periodos de 24 horas.
- Un alimento está caducado cuando su fecha es anterior al día actual; uno que vence hoy no está caducado.
- DERCAS indica próximo a caducar «dentro de los próximos tres días, incluido el día de vencimiento».
- Cambiar la caducidad actualiza la notificación y eliminar el alimento cancela sus notificaciones pendientes.

### Límite de alerta aprobado y decisiones restantes

El usuario confirmó en conversación que un alimento está próximo a vencer cuando le quedan **0, 1, 2 o 3 días**, ambos extremos incluidos. Si vence hoy, no está caducado; pasa a estarlo al día siguiente. Queda descartada la interpretación 0–2.

El usuario confirmó tres estados excluyentes según la diferencia entre fechas calendario: **caducado** si la diferencia es negativa; **próximo a vencer** si es de 0 a 3 inclusive; **vigente** si es mayor que 3. Cada alimento pertenece a un único estado. La aceptación conjunta añade PF-01: «Venció hace N días», «Vence hoy» o «Vence en N días», con singular adecuado.

Con hoy = **10/05/2027**, los ejemplos con el límite aprobado 0–3 son:

| Caducidad | Diferencia en días calendario | Estado aprobado |
| --- | ---: | --- |
| 09/05/2027 | -1 | Caducado |
| 10/05/2027 | 0 | Próximo, no caducado |
| 11/05/2027 | 1 | Próximo |
| 12/05/2027 | 2 | Próximo |
| 13/05/2027 | 3 | Próximo; límite aprobado |
| 14/05/2027 | 4 | Vigente |

El usuario aprobó usar la fecha local del teléfono y recalcular días restantes y estados al abrir o retomar la aplicación y al cambiar de día mientras esté abierta (`DEC-02`). PF-02 añade recálculo al detectar cambios de reloj/zona, sin modificar fechas guardadas; el mecanismo real se comprobará técnicamente. La reprogramación se rige por DEC-06. Las fechas de los ejemplos son datos de prueba, no el reloj real durante una prueba.

## 3. Historias y criterios propuestos

### HU-01 — Registrar un alimento

**Origen:** RF-01; reglas DERCAS 1–3. Como persona usuaria, quiero registrar un alimento para incorporarlo a mi inventario.

- **CA-1:** Dado nombre, cantidad positiva y caducidad válidos según las políticas aprobadas, cuando guardo, entonces se incorpora un alimento con esos valores y se informa el resultado.
- **CA-2:** Dado nombre vacío, cantidad ausente, cero, negativa o no numérica, o fecha ausente o imposible, cuando intento guardar, entonces no se crea el alimento y se indica qué corregir.
- **CA-3:** Dado un fallo de almacenamiento, cuando intento guardar, entonces se informa el error en español y no se comunica un registro exitoso.
- **CA-4, comportamiento confirmado:** Dado un alimento con caducidad anterior a la fecha local actual y los demás campos válidos, cuando lo registro, entonces se permite guardarlo, se muestra una advertencia de que ya está caducado y queda clasificado como caducado. La fecha pasada por sí sola no impide el registro.
- **CA-5, comportamiento confirmado:** Dados los demás campos válidos y una cantidad positiva decimal como medio kilogramo, cuando registro el alimento usando la unidad kg y un formato de entrada válido, entonces se conserva la cantidad decimal sin convertirla a un entero.
- **CA-6, comportamiento confirmado:** Cuando selecciono una unidad para registrar o editar un alimento, entonces las opciones disponibles son unidad, g, kg, ml y L. La cantidad debe ser mayor que cero tanto con valores enteros como decimales.
- **CA-7, comportamiento confirmado:** Dados los demás campos válidos, cuando intento guardar un alimento sin unidad al registrar o editar, entonces no se guarda el cambio y se informa que la unidad es obligatoria.
- **CA-8, comportamiento confirmado:** Dados los demás campos válidos, cuando introduzco `0,5` o `0.5` como cantidad, entonces ambas entradas representan medio de la unidad seleccionada y se conserva el mismo valor numérico.
- **CA-9, comportamiento confirmado:** Dada una cantidad positiva con hasta tres cifras decimales, como `0,001` o `1.125`, cuando guardo con los demás campos válidos, entonces se conserva ese valor. Si la entrada supera tres cifras decimales, se informa el límite y no se guarda ni se redondea silenciosamente.

**Confirmado:** caducidad pasada con advertencia, categoría opcional, cantidad positiva de hasta tres decimales, coma o punto y unidad obligatoria entre unidad/g/kg/ml/L. La aceptación conjunta fija además los límites y validaciones de PF-03/PF-04/PF-11 y la representación exacta PT-02. Se aplican al registrar y editar; no se permite redondeo automático.

### HU-02 — Editar un alimento

**Origen:** RF-02; reglas 1–3 y 8. Como persona usuaria, quiero corregir un alimento registrado para mantener sus datos actualizados.

- **CA-1:** Dado un alimento existente, cuando guardo cambios válidos, entonces se actualiza el mismo registro sin duplicarlo.
- **CA-2:** Dados cambios inválidos, cuando intento guardarlos, entonces se explican los errores y se conservan los valores anteriores.
- **CA-3:** Dada una nueva caducidad guardada, cuando consulto el alimento, entonces los días y estado corresponden a esa fecha y se actualizan sus alertas según HU-10B.
- **CA-4:** Dada una edición sin guardar, cuando cancelo explícitamente, entonces el registro permanece sin esos cambios.
- **CA-5, comportamiento confirmado:** Dado un alimento existente y los demás campos válidos, cuando cambio su caducidad a una fecha anterior a la fecha local actual y guardo, entonces se permite la edición, se muestra una advertencia de caducidad y el alimento queda clasificado como caducado. La fecha pasada por sí sola no impide guardar.

**Confirmado:** se permite cambiar la caducidad a una fecha pasada al editar, mostrando una advertencia (`DEC-03`). Las demás políticas de campos son las de HU-01. Se propone informar si el registro ya no existe, sin recrearlo automáticamente. La política de recordatorios tras ese cambio sigue sujeta a HU-10B y las decisiones pendientes de notificaciones; esta aprobación no programa alertas para fechas pasadas.

### HU-03 — Eliminar un alimento

**Origen:** RF-03; regla 9. Como persona usuaria, quiero retirar un alimento que ya no necesito en el inventario.

- **CA-1:** Dado un alimento existente, cuando completo su eliminación, entonces deja de aparecer en el inventario, búsquedas y resumen.
- **CA-2:** Dadas alertas pendientes del alimento, cuando lo elimino, entonces se cancelan según HU-10C.
- **CA-3:** Dado un fallo que impide eliminar, cuando finaliza el intento, entonces se informa el error, no se anuncia éxito y el registro se conserva.

**Aceptado mediante PF-12 y PF-07:** eliminación permanente confirmada, sin papelera; repetir sobre un registro inexistente informa sin recrearlo. Cancelar conserva los datos. Los fallos parciales de alertas se registran y concilian conservando el cambio guardado. No se elimina automáticamente por caducidad.

### HU-04 — Consultar el inventario

**Origen:** RF-04. Como persona usuaria, quiero consultar mis alimentos para conocer las existencias.

- **CA-1:** Dados alimentos guardados, cuando abro el inventario, entonces puedo consultar cada registro con nombre, cantidad y caducidad.
- **CA-2:** Dado un inventario vacío, cuando lo consulto, entonces se muestra un estado vacío en español, no un error.
- **CA-3:** Dado un fallo de lectura, cuando consulto, entonces se informa ese fallo sin presentarlo como ausencia de alimentos.

**Aceptado mediante PF-08/PF-11:** orden por caducidad e ID, campos según el diseño de pantallas y nombres de alimentos repetidos como registros distintos.

### HU-05 — Clasificar por categoría

**Origen:** RF-05. Como persona usuaria, quiero asociar alimentos a categorías para organizarlos por tipo.

- **CA-1:** Dadas categorías disponibles, cuando selecciono una para un alimento y guardo, entonces queda asociada y puedo consultarla.
- **CA-2:** Dado un alimento clasificado, cuando guardo otra categoría válida, entonces se actualiza la asociación sin duplicar el alimento.
- **CA-3:** Dada una categoría que ya no existe, cuando intento asignarla, entonces no se guarda una referencia inválida y se informa la situación.
- **CA-4, comportamiento confirmado:** Dados los demás campos válidos, cuando guardo un alimento sin asignar categoría, entonces se permite guardarlo y aparece identificado como «Sin categoría» al consultar su clasificación.
- **CA-5, comportamiento confirmado:** Dado el primer uso con almacenamiento nuevo, cuando consulto las categorías disponibles, entonces se ofrecen Frutas, Verduras, Lácteos, Carnes, Cereales, Bebidas y Otros.
- **CA-6, comportamiento confirmado:** Dado un nombre de categoría propia válido según las reglas aprobadas, cuando creo la categoría, entonces queda disponible para clasificar alimentos y se conserva al cerrar y volver a abrir la aplicación.
- **CA-7, comportamiento confirmado:** Dada una categoría inicial o propia y un nuevo nombre válido, cuando la renombro y guardo, entonces se muestra el nuevo nombre y sus alimentos conservan la asociación, sin duplicarlos.
- **CA-8, comportamiento confirmado:** Dada una categoría inicial o propia con alimentos asociados, cuando la elimino correctamente, entonces la categoría deja de estar disponible y los alimentos se conservan, mostrando «Sin categoría». No se elimina ningún alimento como consecuencia de borrar su categoría.
- **CA-9, comportamiento confirmado:** Dada una categoría sin alimentos, cuando la elimino correctamente, entonces deja de estar disponible sin modificar el inventario.
- **CA-10, comportamiento confirmado:** Dado un nombre vacío o formado solo por espacios, cuando intento crear o renombrar una categoría, entonces se rechaza el cambio, se informa el error y no se modifican los datos guardados.
- **CA-11, comportamiento confirmado:** Dada una categoría llamada «Frutas», cuando intento crear otra o renombrar una distinta como « frutas », entonces se rechaza el nombre duplicado, ignorando mayúsculas y espacios al inicio o final. La comparación se realiza contra las demás categorías, no contra el propio registro que se edita.
- **CA-12, comportamiento confirmado:** Dada una categoría inicial o propia, cuando solicito eliminarla, entonces se pide confirmación antes de cambiar datos. Si cancelo, se conservan la categoría y sus asociaciones; si confirmo, se aplican CA-8 o CA-9 según corresponda.

**Aceptado:** categoría opcional, siete iniciales, creación/renombrado/eliminación confirmada conservando alimentos y etiqueta/filtro «Sin categoría», distinto de «Otros». PF-03 fija nombre1–50, recorte/minúsculas para duplicados y conservación de tildes/espacios internos. PT-02 define relación nullable y conservación mediante FK; aún debe implementarse y probarse.

### HU-06 — Consultar días restantes

**Origen:** RF-06; reglas 4–5. Como persona usuaria, quiero conocer los días restantes para planificar el consumo.

- **CA-1:** Dado hoy 10/05/2027 y caducidad 11/05/2027, cuando calculo a las 00:01 o a las 23:59 de ese día, entonces el resultado es 1 en ambos casos.
- **CA-2:** Dada caducidad igual a hoy, cuando calculo, entonces el resultado es 0.
- **CA-3:** Dado hoy 31/12/2027 y caducidad 01/01/2028, cuando calculo, entonces el resultado es 1.
- **CA-4:** Dado hoy 28/02/2028 y caducidad 01/03/2028, cuando calculo, entonces el resultado es 2.
- **CA-5, comportamiento confirmado:** Dada una fecha local distinta de la última utilizada, cuando abro o retomo la aplicación, entonces se recalculan los días restantes y estados con la fecha local vigente del teléfono.
- **CA-6, comportamiento confirmado:** Dada la aplicación abierta al cambiar de día local, cuando comienza el nuevo día, entonces se recalculan los días restantes y estados sin exigir cerrar y abrir la aplicación.

**Aceptado mediante PF-01/PF-02:** textos de días y recálculo ante cambios de reloj/zona detectados. Las pruebas deberán controlar la fecha utilizada; no se afirma funcionamiento del mecanismo antes de probarlo.

### HU-07 — Identificar próximos a vencer

**Origen:** RF-07; reglas 6–7. Como persona usuaria, quiero distinguir alimentos próximos a vencer para priorizar su consumo.

- **CA-1, límite confirmado:** Dado hoy 10/05/2027, cuando consulto alimentos que vencen del 10 al 13/05/2027, entonces se identifican como próximos bajo la regla aprobada 0–3.
- **CA-2, límite confirmado:** Dados alimentos que vencen el 09 y el 14/05/2027, cuando los consulto ese mismo día actual, entonces no se identifican como próximos bajo esa regla.

**Validación:** límites y exclusividad de estados confirmados por el usuario. No se ha implementado ni probado esta regla en una aplicación.

### HU-08 — Identificar caducados

**Origen:** RF-08; regla 5. Como persona usuaria, quiero distinguir alimentos caducados para reconocerlos en mi inventario.

- **CA-1:** Dado hoy 10/05/2027 y caducidad 09/05/2027, cuando consulto el alimento, entonces aparece como caducado.
- **CA-2:** Dada caducidad 10/05/2027, cuando consulto durante ese día, entonces no aparece como caducado.
- **CA-3:** Dado ese alimento conservado hasta el 11/05/2027, cuando vuelvo a consultar, entonces aparece como caducado.

**Comportamiento confirmado:** al cambiar de día local mientras la aplicación está abierta, un alimento cuya caducidad era el día anterior pasa a caducado sin exigir reiniciar la aplicación. PF-02 añade actualización al detectar cambios manuales del reloj o zona; se verificará en la implementación.

### HU-09A — Buscar por nombre

**Origen:** RF-09. Como persona usuaria, quiero buscar por nombre para localizar un alimento.

- **CA-1:** Dado un registro llamado «Arroz», cuando busco «Arroz», entonces aparece entre los resultados.
- **CA-2:** Dada una búsqueda sin coincidencias, cuando se procesa, entonces se muestra un estado sin resultados sin alterar el inventario.

**Aceptado mediante PF-08:** subcadena sin distinguir mayúsculas, conservando tildes y espacios internos; recortar extremos. `%` y `_` son literales.

### HU-09B — Filtrar por categoría

**Origen:** RF-09 y RF-05. Como persona usuaria, quiero filtrar por categoría para consultar un grupo de alimentos.

- **CA-1:** Dados alimentos de dos categorías, cuando selecciono una, entonces solo se muestran los asociados a ella.
- **CA-2:** Dado un filtro activo, cuando lo retiro, entonces se recupera el inventario sin ese filtro.
- **CA-3:** Dada una categoría sin alimentos, cuando la selecciono, entonces se muestra un estado sin resultados sin borrar registros.

**Aceptado mediante PF-03/PF-08:** filtro «Sin categoría», distinto de «Otros», y combinación AND entre búsqueda y categoría. No se añaden filtros genéricos de estado adicionales; Alertas sigue siendo la vista de próximos requerida.

### HU-10A — Recibir alertas locales

**Origen:** RF-10; reglas 6 y 10, AGENTS §8. Como persona usuaria, quiero recibir recordatorios locales para consumir a tiempo mis alimentos.

- **CA-1, horario, frecuencia y agrupación confirmados:** Dados permisos concedidos y alimentos a los que les quedan entre 0 y 3 días, cuando llega el recordatorio diario programado para las **09:00, hora local del teléfono**, en las condiciones Android acordadas, entonces se presenta **una sola notificación local diaria agrupada**, identificable y en español, sin conexión, en lugar de un aviso por alimento.
- **CA-2, comportamiento confirmado:** Dados permisos denegados, cuando la aplicación comprueba esa condición, entonces indica que las alertas están desactivadas y permite seguir gestionando el inventario sin exigir conceder el permiso.
- **CA-3:** Dado un mismo recordatorio lógico, cuando se repite su programación, entonces no se crean duplicados.
- **CA-4, comportamiento confirmado:** Dado un alimento que vence hoy, cuando se determina el contenido del recordatorio diario, entonces ese alimento es elegible. Dado un alimento ya caducado, entonces no se incluyen ni programan recordatorios de caducidad para él.
- **CA-5, comportamiento confirmado:** Dado un alimento que permanece registrado, cuando transcurren los días de alerta aprobados, entonces es elegible para el recordatorio diario de las 09:00 durante los días con diferencia 3, 2, 1 y 0, pero no después de vencer. Si se registra o edita después de las 09:00 locales, se aplica CA-7, sin recuperar un aviso de ese día mediante una notificación inmediata.
- **CA-6, comportamiento confirmado:** Dada la notificación diaria agrupada, cuando la persona la toca, entonces se abre en la aplicación la lista de alimentos próximos a vencer según la fecha local vigente y el inventario actual, no una copia desactualizada del inventario al programar el aviso.
- **CA-7, comportamiento confirmado:** Dado un alimento registrado o editado después de las 09:00 locales, cuando se guarda correctamente, entonces se muestra su estado actualizado en la aplicación sin emitir una notificación inmediata por esa operación. Se incluye en el siguiente aviso diario solo si sigue siendo elegible en la fecha de ese aviso.
- **CA-8, caso límite de CA-7:** Dado un alimento que vence hoy y se registra después de las 09:00, cuando se guarda, entonces aparece como próximo a vencer sin aviso inmediato; en el aviso de mañana no se incluye porque ya estará caducado.
- **CA-9, comportamiento confirmado:** Dada la primera configuración de recordatorios, cuando corresponde solicitar autorización de notificaciones, entonces la aplicación explica previamente para qué sirven y solicita el permiso mediante el mecanismo Android aplicable. La denegación no bloquea el inventario y se informa según CA-2. No se presupone un diálogo de permiso en versiones Android que no lo requieren.
- **CA-10, comportamiento confirmado:** Dadas alertas desactivadas por denegación o revocación, cuando consulto esa condición, entonces se ofrece el botón «Abrir ajustes de notificaciones». Al pulsarlo se abren los ajustes Android correspondientes para que la persona pueda habilitarlas; la aplicación no concede el permiso por sí misma ni repite solicitudes automáticamente.
- **CA-11, comportamiento confirmado:** Dado que se recupera el permiso de notificaciones o se detecta un cambio de hora o zona horaria, cuando se revisan los recordatorios, entonces se actualiza la programación para las próximas 09:00 locales con los alimentos elegibles en la fecha del aviso, sin duplicados ni notificaciones retroactivas.
- **CA-12, casos de CA-11:** Dado que se recupera el permiso a las 08:00 locales, cuando se concilia la programación, entonces el próximo horario objetivo es hoy a las 09:00. Si se recupera a las 10:00, el próximo horario es mañana a las 09:00, sin emitir un aviso inmediato por el horario perdido. Los alimentos que ya no sean elegibles en ese horario no se incluyen.

**Confirmado:** una sola notificación diaria agrupada a las 09:00 locales para alimentos próximos a vencer (0–3 días), incluido el día de vencimiento, sin recordatorios para alimentos ya caducados. Al tocarla se abre la lista actual de próximos a vencer. Registrar o editar después de las 09:00 no genera un aviso inmediato: el estado se actualiza y el alimento participa en el siguiente aviso diario si aún es elegible. Al configurar los recordatorios por primera vez se explica su finalidad y se solicita el permiso aplicable; si se rechaza, el inventario sigue funcionando y se indica que las alertas están desactivadas. Se ofrece «Abrir ajustes de notificaciones» para habilitarlas posteriormente, sin repetir solicitudes automáticamente. Al recuperar el permiso o detectar cambios de hora o zona se revisan y ajustan los recordatorios a las próximas 09:00 locales, sin duplicados ni avisos retroactivos. La edición hacia una fecha pasada debe retirar su elegibilidad y actualizar la programación según HU-10B. **Pendientes:** texto y detalle del contenido, mecanismo y condiciones de detección de cambios horarios, restricciones de batería, reinicios y recuperación de avisos perdidos por otras causas, como teléfono apagado (`DEC-06`). Las 09:00 son el horario objetivo, no una garantía de entrega exacta en cualquier condición Android ni autorización para solicitar alarmas exactas. No se elige todavía el mecanismo técnico de programación o navegación.

### HU-10B — Actualizar una alerta

**Origen:** RF-10 y RF-02; regla 8. Como persona usuaria, quiero que las alertas reflejen la caducidad corregida.

- **CA-1:** Dada una alerta pendiente, cuando guardo otra caducidad y su actualización finaliza correctamente, entonces la programación anterior deja de estar activa y la nueva corresponde a la fecha guardada y a la política aprobada.
- **CA-2:** Dado un fallo de actualización de alertas después de guardar el alimento, cuando ocurre, entonces se informa la inconsistencia sin afirmar que el recordatorio se actualizó.
- **CA-3, coherencia con agrupación aprobada:** Dada una notificación pendiente que agrupa varios alimentos, cuando cambio correctamente la caducidad de uno, entonces se actualiza su participación en el grupo según las nuevas fechas sin crear un aviso individual adicional ni retirar los recordatorios de los demás alimentos elegibles.

**Aceptado mediante PF-05/PF-07 y PT-04:** aviso genérico sin nombres, pendiente durable y conciliación idempotente; permisos comprobados desde Android. T-02 debe verificar recuperación y fallos parciales antes de dar alertas por funcionales.

### HU-10C — Cancelar alertas al eliminar

**Origen:** RF-10 y RF-03; regla 9. Como persona usuaria, quiero dejar de recibir recordatorios de alimentos eliminados.

- **CA-1:** Dado un alimento con recordatorios pendientes, cuando lo elimino y la actualización de notificaciones finaliza correctamente, entonces ese alimento deja de estar incluido en cualquier recordatorio pendiente. Si el aviso agrupado contiene otros alimentos elegibles, sus recordatorios se conservan; si ya no quedan alimentos elegibles para ese aviso, se cancela el aviso pendiente.
- **CA-2:** Dado un alimento sin alertas, cuando lo elimino, entonces la ausencia de recordatorios no provoca un error.
- **CA-3:** Dado un fallo de cancelación, cuando ocurre, entonces se informa el problema sin declarar cancelación exitosa.

**Aceptado mediante PF-07:** retirar aviso visible cuando ya no hay elegibles y conservar datos ante fallo parcial de cancelación, con aviso de error y conciliación pendiente.

### HU-11 — Conservar la información

**Origen:** RF-11; AGENTS §7. Como persona usuaria, quiero recuperar mi inventario al volver a abrir la aplicación.

- **CA-1:** Dados alimentos y asociaciones guardados, cuando cierro y vuelvo a abrir la aplicación, entonces sus datos se conservan.
- **CA-2:** Dadas ediciones y eliminaciones completadas, cuando reabro, entonces permanecen las ediciones y no reaparecen registros eliminados.
- **CA-3:** Dado un fallo al abrir el almacenamiento, cuando inicio la aplicación, entonces se informa el error sin borrar o reinicializar la base de datos como reparación automática.

**Límites aceptados:** no se promete recuperación tras desinstalación, borrado de datos o pérdida del teléfono. PF-10 define exclusiones controlables de respaldo/transferencia; migraciones según PT-02 deben comprobarse antes de aplicarse a datos reales.

### HU-12 — Consultar el resumen

**Origen:** RF-12; reglas 5–7. Como persona usuaria, quiero un resumen para conocer la situación del inventario.

**Contenido aceptado mediante PF-09:** número global de registros total y por estado, sin sumar cantidades de unidades distintas; filtros del inventario no cambian los conteos.

- **CA-1, condicional a DEC-08:** Dados cinco registros, dos caducados, dos próximos y uno vigente según los estados excluyentes aprobados, cuando abro el resumen, entonces aparecen total 5 y subtotales 2, 2 y 1.
- **CA-2, condicional a DEC-08:** Dado un inventario vacío, cuando abro el resumen, entonces los contadores aprobados muestran 0.
- **CA-3:** Dada una operación guardada que cambia el inventario, cuando vuelvo al resumen, entonces sus indicadores corresponden al inventario actualizado.

## 4. Requisitos no funcionales: verificaciones propuestas

Los identificadores de esta tabla son locales a este documento, no sustituyen identificadores de DERCAS.

| ID | Origen en DERCAS §7 / AGENTS | Comprobación propuesta | Pendiente para aceptación |
| --- | --- | --- | --- |
| RNF-P01 | Interfaz intuitiva e idioma | Recorrer registro, consulta, edición y eliminación; verificar mensajes españoles y errores comprensibles | Métricas de usabilidad y participantes, DEC-10 |
| RNF-P02 | Adaptación Android | Formularios y listas sin controles inaccesibles por desbordamiento | Versiones, tamaños, orientación y escala de texto, DEC-10 |
| RNF-P03 | Sin conexión | CRUD, búsqueda, fechas, persistencia y alerta programada con red desactivada | Política de alertas, DEC-06 |
| RNF-P04 | Almacenamiento confiable | Ejecutar HU-11 y fallos de lectura/escritura; no anunciar éxito falso ni borrar para reparar | Diseño de migraciones y recuperación |
| RNF-P05 | Privacidad y permisos mínimos | Revisar permisos; no solicitar ubicación/contactos ni enviar inventario a servicios externos | Respaldo Android, DEC-09; no se presume cifrado aprobado |
| RNF-P06 | Validación | Probar entradas inválidas de HU-01 y HU-02 sin cambios persistidos; una fecha pasada válida se permite con advertencia al registrar o editar | Políticas de campos, DEC-04, DEC-05 y DEC-11 |
| RNF-P07 | Código mantenible | Revisar lógica de fechas testeable, separación de UI y datos y SQL parametrizado fuera de widgets | Arquitectura y esquema definitivos |
| RNF-P08 | Buen rendimiento | Medir apertura, listado, búsqueda y guardado con volumen y dispositivo acordados | Umbrales, volumen y método, DEC-10 |

DERCAS no fija tiempos máximos ni volúmenes de inventario. No se importan umbrales del documento web heredado. Sin métricas aprobadas no se declarará aceptado el rendimiento.

## 5. Trazabilidad

| Requisito | Historias | Reglas DERCAS §8 |
| --- | --- | --- |
| RF-01 | HU-01 | 1–3 |
| RF-02 | HU-02 | 1–3, 8 |
| RF-03 | HU-03 | 9 |
| RF-04 | HU-04 | — |
| RF-05 | HU-05 | — |
| RF-06 | HU-06 | 4–5 |
| RF-07 | HU-07 | 6–7 |
| RF-08 | HU-08 | 5 |
| RF-09 | HU-09A, HU-09B | — |
| RF-10 | HU-10A, HU-10B, HU-10C | 6, 8–10 |
| RF-11 | HU-11 | — |
| RF-12 | HU-12 | 5–7 |

La tabla cubre los 12 requisitos y las 10 reglas mediante historias y criterios propuestos, no mediante funcionalidades ya implementadas. Los casos de alertas y resumen dependen de las decisiones de fechas y políticas correspondientes.

## 6. Registro de decisiones

El usuario aceptó el conjunto funcional, privacidad, calidad y diseño técnico. DEC-01 a DEC-12 quedan resueltas como línea base mediante PF-01 a PF-12 y PT-01 a PT-04. Permanecen pendientes implementación, validación de versiones, pruebas y T-01/T-02; no se autorizan por aceptar el diseño.

| ID | Pregunta a resolver |
| --- | --- |
| DEC-01 | **Aceptada:** estados exclusivos negativo/0–3/mayor que3; textos PF-01 sin depender solo del color. |
| DEC-02 | **Aceptada:** fecha local, recálculo al abrir/retomar/cambiar de día y al detectar cambio de reloj/zona sin alterar fechas guardadas; ver PF-02. |
| DEC-03 | **Aprobada:** permitir caducidad pasada tanto al registrar como al editar, mostrando una advertencia y clasificando el alimento como caducado, para reflejar el inventario real. La política de notificaciones se define por separado en DEC-06 y DEC-07. |
| DEC-04 | **Aceptada:** categoría opcional, siete iniciales y gestión confirmada conservando alimentos; «Sin categoría» también como filtro. Nombres1–50, recorte/minúsculas para duplicados, tildes y espacios internos conservados; PF-03 y esquema PT-02. |
| DEC-05 | **Aceptada:** cantidad0,001–999999,999, hasta tres decimales sin redondeo, unidad obligatoria entre unidad/g/kg/ml/L. Coma o punto, no miles ni formato mixto; PF-04 y entero de milésimas PT-02. |
| DEC-06 | **Aceptada:** un aviso diario agrupado genérico a las09:00locales para próximos0–3, sin caducados; tocar abre lista actual. Sin aviso inmediato por altas/ediciones tardías ni recuperación retroactiva. Permiso explicado y ajustes voluntarios; conciliar tras recuperar permiso, cambios horarios, reinicio/reapertura. PF-05/PF-06 y PT-04 fijan contenido, estrategia aproximada y límites; T-02 no ejecutada. Sin alarmas exactas ni garantía de entrega puntual. |
| DEC-07 | **Aceptada:** conservar commit de datos, informar fallo parcial, pendiente durable y conciliación sin repetir CRUD; PF-07/PT-04. |
| DEC-08 | **Aceptada:** búsqueda parcial/minúsculas conservando tildes, AND categoría, orden caducidad/ID y resumen global de registros; PF-08/PF-09 y pantallas PT-03. |
| DEC-09 | **Aceptada:** privacidad local y exclusiones controlables de respaldo/transferencia, sin garantía OEM/cifrado ni nube; PF-10. |
| DEC-10 | **Aceptada como objetivos no medidos:** matriz API26/33/36 y métricas de calidad de decisiones-fase-1.md; verificar compatibilidad nativa antes de implementar. |
| DEC-11 | **Aceptada:** nombre alimento1–100, duplicados permitidos, notas0–500, entrada automática conservada y fechas válidas; PF-11. |
| DEC-12 | **Aceptada:** confirmación de eliminación permanente sin deshacer/papelera y descarte de formulario confirmado; PF-12. |

La aceptación conjunta de PF-01 a PF-12, calidad y PT-01 a PT-04 se registra en [decisiones-fase-1.md](decisiones-fase-1.md). Las versiones observadas y los mecanismos necesitan validación posterior; si obligan a cambiar una decisión aceptada, se solicitará aprobación del cambio.

## 7. Comprobación documental y próximos pasos

DERCAS aplicado: objetivo definido, requisitos especificados, fuentes y riesgos revisados, documento construido, trazabilidad revisada y pendientes registrados. No se ejecutan pruebas funcionales: todavía no existe una aplicación.

Los diseños de [pantallas y navegación](pantallas-navegacion.md), [arquitectura](arquitectura.md), [SQLite](base-datos.md) y [pruebas](plan-pruebas.md) están aceptados como línea base, no implementados. No se comunicaron excepciones a la aceptación del conjunto.

La aceptación humana cierra Fase 1, pero no autoriza crear Flutter, instalar paquetes o publicar cambios.

## 8. Criterios complementarios de la línea base aceptada

Los siguientes criterios se aceptan mediante la validación conjunta de PF/PT, no por las confirmaciones individuales previas. Completan las historias sin cambiar su numeración. Ninguno se ha ejecutado en una aplicación.

| ID | Historias | Condición y resultado esperado propuestos | Dependencia |
| --- | --- | --- | --- |
| CP-01 | HU-06/07/08 | Dada caducidad ayer/hoy/hoy+3/hoy+4, al consultar se muestra «Venció hace 1 día»/«Vence hoy»/«Vence en 3 días»/«Vence en 4 días», junto al estado correspondiente | PF-01 |
| CP-02 | HU-06/08/12 | Dada una fecha guardada, al detectar cambio de reloj/zona se recalculan días, estado y resumen sin cambiar esa fecha | PF-02 |
| CP-03 | HU-01/02 | Dadas cantidades 0,001 y 999999.999 se permiten; 0,0001, 1000000, 1,234.56 y agrupadores de miles se rechazan sin redondeo | PF-04 |
| CP-04 | HU-01/02/05 | Dados nombres/notas en límites máximos se permiten; máximo+1 se rechaza; alimentos con mismo nombre son registros diferentes, categorías duplicadas no | PF-03, PF-11 |
| CP-05 | HU-09A/09B | Dada búsqueda «ARRO», se encuentra «Arroz»; `%` y `_` son literales; búsqueda y categoría se intersectan y «Sin categoría» no equivale a «Otros» | PF-03, PF-08 |
| CP-06 | HU-12 | Dados cinco registros con estados2/2/1, al filtrar Inventario el resumen global mantiene total5 y subtotales2/2/1, sin sumar unidades distintas | PF-09 |
| CP-07 | HU-10A | Dado reinicio/reapertura08:00/10:00, se concilian próximas09:00hoy/mañana, sin avisos retroactivos; no se publica aviso vacío ni detalles personales | PF-05, PF-06 |
| CP-08 | HU-02/03/10B/10C | Dado commit SQLite correcto y fallo posterior de recordatorios, se conservan datos, se informa pendiente y se concilia sin repetir el CRUD ni duplicar avisos | PF-07, PT-04 |
| CP-09 | HU-03 | Dada solicitud de eliminación, cancelar conserva todo y confirmar elimina permanentemente, sin papelera ni recreación al repetir | PF-12 |
| CP-10 | HU-11 y RNF | Dados datos ficticios, al revisar respaldo/transferencia se verifican exclusiones controlables y se documentan límites OEM, sin prometer recuperación remota | PF-10 |

La aceptación del diseño se registra en [fase-1.md](fase-1.md). Todos los casos de aplicación permanecen no ejecutados.
