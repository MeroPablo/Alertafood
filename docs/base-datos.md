# Diseño SQLite — AlertaFood

**Estado: diseño técnico PT-02 aceptado en Fase 1.** Especificación de tablas, no script ejecutado ni base de datos creada. Se basa en [DERCAS](../DERCAS.md), [requisitos](requisitos.md) y [PF-03/PF-04/PF-11](decisiones-fase-1.md). Las expresiones de propuesta del cuerpo conservan trazabilidad; la aceptación está registrada en ese último documento y no equivale a verificación de funcionamiento.

## 1. Convenciones e integridad

- Archivo privado de la aplicación: `alertafood.db`; versión inicial propuesta 1.
- Claves enteras positivas; comprobar tipos en campos restringidos porque SQLite aplica afinidad dinámica. Texto y longitudes también se validan en Dart.
- Fechas calendario: `YYYY-MM-DD`, años 0001–9999, validación gregoriana estricta en Dart. No convertir caducidad a medianoche UTC ni persistir el estado calculado.
- Instantes técnicos: UTC `YYYY-MM-DDTHH:mm:ss.SSSZ`. No imponer que `updated_at` sea posterior a `created_at`: el reloj del teléfono puede retroceder.
- Activar `foreign_keys=ON` en **cada conexión**, antes de transacciones. Política de timeout/concurrencia documentada en pruebas; WAL solo si hace falta y se verifica, no por defecto indiscriminado.
- Consultas parametrizadas; ninguna interpolación de nombres, búsqueda o IDs. No SQL en widgets.
- Longitud de texto en puntos de código Unicode, conforme a PF-03/PF-11; recorte Unicode y validación de solo espacios en Dart. `CHECK(trim(...))` de SQLite no sustituye esa validación.

## 2. Tablas de negocio

### `categories`

| Campo | Tipo | Restricción / significado |
| --- | --- | --- |
| `id` | INTEGER | PRIMARY KEY, positivo; identidad estable al renombrar |
| `name` | TEXT | NOT NULL, longitud 1–50; nombre recortado |
| `name_key` | TEXT | NOT NULL, no vacío, UNIQUE COLLATE BINARY; clave de comparación calculada en Dart |
| `created_at` | TEXT | NOT NULL, instante UTC válido |

`name_key = nombre recortado convertido a minúsculas`. Mantener tildes y espacios internos. No confiar en `NOCASE`/`lower()` de SQLite para toda comparación Unicode. El repositorio guarda nombre y clave juntos y prueba su correspondencia. No se introduce normalización adicional silenciosa.

### `foods`

| Campo | Tipo | Restricción / significado |
| --- | --- | --- |
| `id` | INTEGER | PRIMARY KEY positivo; nombres de alimentos pueden repetirse |
| `name` | TEXT | NOT NULL, longitud 1–100, recortado |
| `name_search` | TEXT | NOT NULL, minúsculas calculadas en Dart para búsqueda |
| `category_id` | INTEGER nullable | FK a `categories.id`, ON DELETE SET NULL, ON UPDATE RESTRICT |
| `quantity` | INTEGER | NOT NULL; tipo entero; entre 1 y 999999999; **milésimas** de la unidad |
| `unit` | TEXT | NOT NULL; uno de `unidad`, `g`, `kg`, `ml`, `L` |
| `expiration_date` | TEXT | NOT NULL; fecha calendario válida, incluso pasada |
| `entry_date` | TEXT | NOT NULL; fecha local al crear, conservada al editar según PF-11 |
| `notes` | TEXT | NOT NULL DEFAULT ''; longitud 0–500 |
| `created_at` | TEXT | NOT NULL, instante UTC válido |
| `updated_at` | TEXT | NOT NULL, instante UTC válido |
| `reminder_from_date` | TEXT | NOT NULL, fecha civil mínima de participación en un aviso; metadato de planificación, no estado de caducidad |

El nombre `quantity` se conserva del modelo inicial, pero su escala se define expresamente: `0,001 → 1`, `0,5 → 500`, `1.125 → 1125`. Dominio/UI convierten exactamente entre texto decimal y entero sin pasar por `double`, sin sumar unidades distintas ni cambiar valor al escoger otra unidad. El límite superior corresponde a PF-04 y sigue siendo propuesta.

Las fechas llevan `CHECK` estructural de longitud/patrón/año además de validación estricta en Dart, verificando componentes para rechazar normalizaciones como 31/02. No se usa la cadena SQLite `date()` como única prueba de fecha válida.

`reminder_from_date` se calcula y guarda junto con cada alta/edición: hoy si la operación se confirma antes de las 09:00 locales; mañana si se confirma después. Exactamente a las 09:00 sigue la propuesta PF-06, sin duplicar una fecha ya reclamada. Un callback retrasado consulta también `reminder_from_date <= fecha_objetivo`, por lo que un alimento guardado a las 10:00 no entra en el aviso de hoy aunque este despierte a las 11:00. Se aplica a cualquier edición de alimento, no solo a la caducidad. No se deduce retrospectivamente desde `updated_at`, pues el reloj/zona puede cambiar.

Ante un cambio detectado de reloj/zona que invalida la planificación, PF-02/PT-04 proponen rebasar estos marcadores a la fecha del próximo objetivo local calculado al conciliar, sin publicar avisos anteriores; el dato de caducidad permanece intacto. Esta regla de recuperación es parte de la propuesta técnica pendiente, no una nueva confirmación del usuario. La eliminación de categorías no se trata como edición manual de cada alimento para posponer sus avisos.

«Sin categoría» significa ausencia de relación; no se crea una fila especial. «Otros» sí es una categoría real. Eliminar cualquier categoría conserva todos sus alimentos mediante FK y transacción.

## 3. Tablas técnicas de recordatorios

Sostienen la estrategia propuesta en [arquitectura](arquitectura.md), sin historial del inventario ni datos personales en trabajos Android.

### `notification_state` — singleton

| Campo | Tipo / restricción | Propósito |
| --- | --- | --- |
| `id` | INTEGER PRIMARY KEY, CHECK = 1 | Único coordinador lógico |
| `revision` | INTEGER NOT NULL ≥0 | Cambia con mutaciones relevantes del inventario |
| `dirty` | INTEGER NOT NULL, 0/1 | Indica conciliación pendiente |
| `generation` | INTEGER NOT NULL ≥0 | Invalida trabajos obsoletos al reprogramar |
| `next_local_date` | TEXT nullable | Fecha del objetivo futuro deseado |
| `zone_id` | TEXT nullable | Zona del dispositivo usada al planificar |
| `last_reconciled_revision` | INTEGER nullable | Última revisión aplicada |
| `last_error_code` | TEXT nullable | Código técnico acotado, nunca inventario o stack privado |

`next_local_date` y `zone_id` ambos presentes o ambos nulos. No persistir un booleano de permiso como verdad: se consulta Android; un valor anterior solo sería diagnóstico, no autorización actual.

### `notification_deliveries` — idempotencia por fecha local

| Campo | Tipo / restricción | Propósito |
| --- | --- | --- |
| `local_date` | TEXT PRIMARY KEY | Una entrega lógica agrupada por fecha |
| `state` | TEXT NOT NULL | `claimed`, `posted`, `uncertain` |
| `inventory_revision` | INTEGER NOT NULL ≥0 | Revisión leída al reclamar |
| `claimed_at_utc` | TEXT NOT NULL | Instante de reclamación |
| `posted_at_utc` | TEXT nullable | Instante confirmado de publicación |
| `last_error_code` | TEXT nullable | Fallo de entrega, si se conoce |

Reclamar antes de mostrar evita publicaciones duplicadas por workers concurrentes, pero puede omitir un aviso si el proceso muere entre ambas acciones. Se propone no reenviar una reclamación incierta automáticamente; su aceptación depende de PT-04. No se promete transacción atómica entre SQLite y Android.

Propuesta de retención: eliminar registros técnicos anteriores a 400 días al conciliar. Cambiar manualmente el reloj más allá de esa ventana puede perder protección histórica contra duplicados; registrar esa limitación, no prometer inmunidad a cambios arbitrarios. No se generan entregas ni se reclama una fecha si no hay elegibles o permiso.

## 4. Índices y consultas previstas

- Índice único de `categories(name_key)`.
- `foods(expiration_date, id)` para orden y rango de alertas.
- `foods(category_id, expiration_date, id)` para categoría, incluido NULL.
- Sin índice inicial en `name_search`: una subcadena no se beneficia normalmente de un B-tree. Evaluar solo con mediciones aprobadas.

| Operación | Consulta / contrato lógico |
| --- | --- |
| Inventario | LEFT JOIN categorías; caducidad ascendente, desempate ID; paginar por lotes propuestos de 50 sin alterar el resultado lógico |
| Búsqueda | `instr(name_search, ?) > 0`; consulta recortada/minúsculas de Dart, `%`/`_` literales |
| Categoría | `category_id = ?`, o `IS NULL` para «Sin categoría»; combinar AND con búsqueda |
| Próximos visibles | `expiration_date BETWEEN ? AND ?`; hoy y hoy+3 calculados por calendario, sin ocultar alimentos por el marcador de aviso |
| Participantes del aviso | Rango de próximos y `reminder_from_date <= ?` para su fecha objetivo; no incluir altas/ediciones posteriores al corte9:00 en un callback retrasado |
| Caducados | `expiration_date < ?` |
| Resumen | Conteos condicionales y total sobre el inventario completo, no sobre la página visible |

La selección de SQL final, paginación y tratamiento de errores se implementará después, no se ejecuta aquí. Usar fechas canónicas para que el orden lexicográfico coincida con calendario.

## 5. Transacciones y fallos

1. Validar dominio; abrir transacción corta.
2. Crear/editar/eliminar el registro, calcular el marcador `reminder_from_date` cuando se guarda un alimento y aumentar `notification_state.revision`, marcando `dirty=1`, en la misma transacción. Determinar el corte horario en el momento del guardado, no al abrir el formulario.
3. Confirmar SQLite. Invalidar consultas de UI; conciliar Android **fuera** de la transacción.
4. Si Android falla: conservar datos, conservar pendiente e informar fallo parcial. Reintentar idempotentemente; no repetir el CRUD.

Eliminar categoría: FK SET NULL, eliminación y revisión pendiente en una transacción. Renombrar preserva ID y asociaciones. Ante error de almacenamiento no convertir la consulta en una lista vacía ni anunciar cambio guardado.

El callback diario lee elegibles y revisión y reclama fecha única en una transacción; mostrar fuera de ella. Las comprobaciones de generación y revisión detectan obsolescencia, pero no eliminan toda carrera con Android. Serializar los efectos de plataforma mediante un coordinador, revalidar antes de publicar y cancelar un aviso obsoleto tras una mutación. No asumir que un singleton Dart coordina otros isolates; se debe probar el protocolo con SQLite y trabajos únicos.

## 6. Inicialización y migraciones

- Crear esquema v1 y las siete categorías solo al crear una BD nueva, en una transacción. Inicializar el singleton técnico. Un fallo revierte la creación.
- No sembrar categorías en cada apertura: una inicial eliminada o renombrada debe seguir así.
- Versionar con el mecanismo SQLite/sqflite correspondiente a `user_version`; migraciones ascendentes explícitas y transaccionales.
- Para cada migración futura: inspeccionar versión de origen, transformar sin pérdida, verificar conteos, FK y valores, confirmar al final. Si aparecen colisiones de nombre o cantidades no convertibles, abortar y conservar datos; no truncar ni redondear para ocultarlo.
- Ante downgrade o versión desconocida: error recuperable y plan autorizado; nunca eliminar BD ni usar recreación destructiva como reparación.
- Probar fixtures por versión, rollback de fallos y reapertura. Una copia de seguridad para migración solo dentro de política privada y autorizada; no exportar inventario a servicios externos.

## 7. Privacidad y pruebas pendientes

Ubicación privada Android, sin permiso de almacenamiento compartido, ubicación o contactos. PF-10 propone exclusiones de backup/transfer; debe verificarse en manifest y reglas por versión, con limitaciones OEM. No se añade cifrado ni recuperación remota implícita.

Actualización F2-04: esquema v1 y repositorios implementados y verificados con 29 pruebas host y 22 casos SQLite Android en fixtures; sin BD de inventario real ni migraciones aplicadas. Categorías/alimentos usan AUTOINCREMENT; apertura rechaza objetos extra y verifica SQL canónico, con excepción estricta de la tabla del framework android_metadata. FIFO por ruta coordina escrituras del mismo isolate, no workers distribuidos. La capa sigue desconectada de UI y backup/transfer pendiente antes de datos reales; ver [F2-04](F2-04.md) y el [plan de pruebas](plan-pruebas.md).
