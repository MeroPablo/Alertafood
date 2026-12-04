# Diseño de pantallas y navegación — AlertaFood

**Estado: diseño aceptado en la validación conjunta de Fase 1.** Especificación textual, no maqueta gráfica ni código. Depende de [requisitos](requisitos.md) y de las [decisiones PF/PT aceptadas](decisiones-fase-1.md). Las propuestas de disposición del cuerpo forman parte de la línea base; sus pruebas siguen pendientes.

## 1. Estructura de navegación

Barra inferior con **Inicio**, **Inventario** y **Alertas**. Categorías se abre desde Inventario. Formularios y detalle ocupan una vista con retorno Android; no hay login ni rutas web.

| Vista | Ruta propuesta | Entrada y salida | Trazabilidad |
| --- | --- | --- | --- |
| P-01 Inicio | `/` | Arranque normal; accesos a Inventario y Alertas | RF-12 |
| P-02 Inventario | `/inventario` | Desde Inicio/barra; abre detalle, alta y categorías | RF-04, RF-05, RF-09 |
| P-03 Nuevo alimento | `/alimentos/nuevo` | Desde Inventario; guardado lleva al detalle nuevo; cancelar vuelve sin crear | RF-01 |
| P-04 Detalle | `/alimentos/:id` | Desde listas; acciones Editar y Eliminar; eliminación vuelve a Inventario | RF-02, RF-03, RF-06 a RF-08 |
| P-05 Editar alimento | `/alimentos/:id/editar` | Desde detalle; guardar vuelve al detalle actualizado | RF-02 |
| P-06 Categorías | `/categorias` | Desde Inventario; diálogos Crear/Renombrar/Eliminar | RF-05 |
| P-07 Alertas | `/alertas` | Barra o toque de notificación; lista actual y estado de recordatorios | RF-07, RF-10 |

`nuevo` es ruta estática, no ID. Solo IDs enteros positivos válidos; una ruta desconocida o ID ausente/inexistente muestra error comprensible con acceso al Inventario. No se recrean registros desde rutas.

Arranque desde notificación: inicializar BD, recuperar intención una sola vez y abrir Alertas. No interpretar nombres, SQL ni rutas externas procedentes del payload; el payload contiene solo una acción interna conocida. Consultar inventario vigente, incluso si el aviso fue mostrado otro día. Atrás desde esa entrada lleva a Inicio, no cierra inesperadamente una pila inválida.

## 2. Vistas y disposición textual

### P-01 — Inicio

```text
AlertaFood
[ Total ] [ Próximos ]
[ Caducados ] [ Vigentes ]
Resumen del inventario
[Ver inventario] [Ver próximos]
Inicio | Inventario | Alertas
```

Los conteos son registros, no unidades físicas (PF-09). Inventario vacío: ceros y acción «Registrar alimento». Error de BD: mensaje y «Reintentar», no ceros falsos. Actualizar tras mutaciones y cambio de fecha local.

### P-02 — Inventario

```text
Inventario                 [Categorías]
[Buscar por nombre              ×]
[Todas las categorías          v]
Nombre · cantidad unidad
Categoría · fecha de caducidad
Estado textual · días
... lista desplazable ...
[+ Registrar alimento]
Inicio | Inventario | Alertas
```

PF-08: búsqueda y categoría se intersectan; selector incluye «Todas» y «Sin categoría» (esta última PF-03). Orden caducidad/ID estable. Conservar consulta, filtro y posición al volver del detalle; invalidar resultados después de guardar. Diferenciar «No tienes alimentos» de «No hay coincidencias»; este último ofrece limpiar filtros. No filtrar la lista antes de actualizar los datos guardados.

### P-03 / P-05 — Formulario compartido

| Campo | Control y regla |
| --- | --- |
| Nombre | Texto obligatorio; límites y recorte de PF-11 |
| Cantidad | Entrada decimal; positiva, hasta tres decimales, coma o punto; PF-04 acota formato/rango |
| Unidad | Selector obligatorio: unidad, g, kg, ml, L; sin convertir cantidades al cambiar unidad |
| Categoría | Selector opcional con «Sin categoría»; no sustituir por «Otros» |
| Caducidad | Selector/entrada de fecha validada, formato visual español; pasada permitida con advertencia no bloqueante |
| Fecha de entrada | Solo lectura, local al crear según PF-11; se conserva al editar |
| Notas | Texto opcional, límite PF-11 |

Botones Guardar/Cancelar. Al guardar: validar, enfocar primer error, impedir doble envío mientras se escribe y conservar campos si falla. No publicar éxito hasta confirmar SQLite. Si solo falla programación: «Datos guardados; recordatorios pendientes de actualizar», sin duplicar el alimento al reintentar. No bloquear el inventario por permiso denegado. Cancelar no escribe; salir con cambios pide descarte (PF-12). El teclado no tapa Guardar ni los errores.

### P-04 — Detalle

Nombre, cantidad/unidad, categoría, caducidad, días/estado, entrada y notas. Botones Editar y Eliminar. PF-12: diálogo «¿Eliminar este alimento? Esta acción no se puede deshacer», con Cancelar/Eliminar. No usar un gesto silencioso de borrado. Si el registro desapareció: «El alimento ya no está disponible» y volver a Inventario.

### P-06 — Categorías

Lista de iniciales y propias, botón «Crear categoría», acciones Renombrar y Eliminar en cada fila. Mismas validaciones para ambas clases. Mensaje de duplicado junto al nombre. Confirmación de borrado explica que los alimentos pasarán a «Sin categoría». Cancelar conserva todo. Error de escritura conserva formulario. Una categoría eliminada no reaparece al reabrir (PF-03).

### P-07 — Alertas

```text
Próximos a vencer
Recordatorio: diario, 09:00 hora local
Estado: activo / sin permiso / actualización pendiente
[Configurar recordatorios] o [Abrir ajustes de notificaciones]
... lista actual de alimentos con 0–3 días ...
Inicio | Inventario | Alertas
```

La lista es útil aun sin permiso. Primera configuración explica finalidad antes del diálogo Android aplicable. Al denegar, mostrar estado y acceso voluntario a ajustes; no repetir solicitudes automáticamente. Diferenciar permiso concedido de programación verificada: no mostrar «activo» si hay fallo técnico pendiente. Si no quedan próximos: «No hay alimentos próximos a vencer». Al tocar un alimento abre su detalle.

## 3. Estados y mensajes comunes

- **Cargando:** indicador accesible; evitar botones de escritura duplicados.
- **Datos:** lista y acciones; vacío válido distinto de error.
- **Error:** explicación en español, reintento seguro; no mostrar SQL, rutas privadas ni stack traces.
- **Guardando:** bloquear solo la operación correspondiente, no toda la app innecesariamente.
- **Guardado parcial:** datos confirmados, aviso técnico pendiente; reintento solo de conciliación.
- **Cambio horario:** recalcular valores derivados sin alterar la caducidad almacenada; no avisar retroactivamente.

## 4. Apariencia y accesibilidad propuestas

Material, tipografía de sistema y recursos locales; no descargar fuentes. Paleta provisional: primario verde `#2E7D32`, fondo `#F7FAF7`, texto `#1B1B1B`; verificar contraste real antes de aprobar pantallas. Próximo/caducado/vigente llevan texto e icono, no solo colores.

Controles de al menos 48 dp, etiquetas TalkBack, orden de foco, texto ampliado hasta 200 %, formularios desplazables. A 360 dp usar una columna; a 800 dp ampliar márgenes y distribuir tarjetas sin ocultar controles. Probar horizontal, teclado abierto, mensajes largos y nombres máximos. No se establece identidad visual definitiva mediante esta propuesta.

## 5. Escenarios de aceptación de navegación

1. Alta válida → detalle → atrás → Inventario actualizado, una sola fila nueva.
2. Editar → cancelar/descarte → datos anteriores intactos.
3. Categoría eliminada confirmada → alimentos conservados sin categoría.
4. Aviso con app cerrada → inicialización → Alertas actuales; atrás → Inicio.
5. Aviso antiguo con cero próximos actuales → estado vacío, no datos antiguos.
6. ID inexistente → error recuperable, sin crear filas.
7. Permiso denegado → inventario/Alertas consultables, acceso a ajustes sin bucle de permisos.

La verificación futura se detalla en el [plan de pruebas](plan-pruebas.md). No se han ejecutado estos flujos en una aplicación.
