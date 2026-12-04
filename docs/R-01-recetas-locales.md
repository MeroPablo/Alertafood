# R-01 — Sugerencias locales de recetas sin fotografía

## Autorización y alcance

Ampliación posterior a la línea base de DERCAS: el usuario pidió sugerencias por ingredientes y fotos; se propuso comenzar con ingredientes escritos o elegidos del inventario y respondió «dale» tras salir de Plan. Se implementa **solo ese primer incremento**. El diagnóstico F2-09 queda en pausa, sin declararlo aprobado ni iniciar F2-10. Fotos, cámara, reconocimiento, IA remota, cuentas y sincronización no se implementan ni se autorizan por esta tarea.

## Uso

Desde el icono **Qué cocinar** en Inventario o el botón homónimo de Inicio se abre `/recetas`:

1. Escribir ingredientes separados por comas, punto y coma o saltos de línea, o marcar alimentos del inventario.
2. Consultar «Nombres del recetario» si un nombre no tiene correspondencia.
3. Pulsar «Sugerir recetas»: muestra ingredientes que coinciden, faltantes y pasos sencillos.
4. «Limpiar ingredientes» retira la selección y el texto de esta pantalla, sin cambiar alimentos guardados. Volver lleva a Inventario.

La selección y el texto son temporales: no se persisten al abandonar la pantalla. El recetario contiene ocho preparaciones originales y sencillas, embebidas en Dart. No consulta internet ni genera recetas mediante IA.

## Reglas y límites

- Trece ingredientes canónicos, con alias explícitos de plurales, papa/patata y frijoles/alubias **cocidos**. Coincidencia exacta normalizando mayúsculas, espacios y vocales acentuadas precompuestas. No hay coincidencia por fragmentos, sustituciones automáticas ni interpretación de lenguaje natural: «huevo de chocolate», «queso sin lactosa» o «frijoles» no se convierten en otros ingredientes.
- Texto de hasta600 caracteres Unicode, hasta30 entradas separadas y50 caracteres por entrada. Nombres repetidos/alias se deduplican. Desconocidos se muestran como tales, sin inventar equivalencias.
- Inventario de solo lectura, sin consultas SQL en widgets, escrituras ni descuento de cantidades. Se usa inventoryProvider existente y la fecha local observable de la aplicación.
- Caducados del inventario no se pueden seleccionar; vencimiento hoy y hasta3 días se consideran próximos. Una nueva fecha, eliminación o recarga cambia las coincidencias: no se cuenta el snapshot anterior durante carga/error.
- La fecha/conservación de ingredientes escritos es desconocida; se muestra una advertencia. Escribir el mismo nombre que un alimento caducado no demuestra que corresponda a ese lote ni que sea utilizable.
- Solo se muestran recetas con al menos una coincidencia. Primero las completas **por nombre**, después más ingredientes seleccionados próximos a vencer, mayor proporción de coincidencias, menos faltantes e ID estable. Cada ingrediente cuenta una sola vez, aunque se seleccionen varios lotes.
- Completitud no significa cantidad suficiente, aptitud alimentaria ni ausencia de alérgenos. La interfaz pide revisar cantidades, conservación y alergias. Los pasos son orientativos; cocinar no vuelve seguros alimentos deteriorados.
- Agua/aceite cuando son ingredientes de preparación figuran como requisitos del recetario, no se suponen disponibles. Agua para higiene y utensilios no son ingredientes que la app controle.
- Con inventario vacío, cargando o fallido se puede continuar por escrito; errores se muestran con mensaje fijo, no con datos técnicos arbitrarios. Reintentar no borra el borrador.

## Archivos

- Nuevos `mobile/lib/features/recipes/domain/recipe_catalog.dart` y `recipe_matching.dart`: catálogo y motor puro.
- Nuevo `application/recipe_providers.dart`: adaptación de registros/fechas en memoria y provider derivado.
- Nuevo `presentation/recipes_screen.dart`: entrada, selección y tarjetas accesibles/desplazables.
- Cambios en `mobile/lib/app/router.dart`, `features/foods/presentation/inventory_screen.dart` y `features/dashboard/presentation/dashboard_screen.dart`: ruta y accesos.
- Nuevos `mobile/test/features/recipes/recipe_matching_test.dart` y `recipes_screen_test.dart`:13 pruebas de dominio/adaptación y9 de pantalla.
- Sin cambios de paquetes, esquema/migraciones SQLite, permisos Android ni configuración del diagnóstico de notificaciones.

## Comprobaciones

- Formato acotado a nueve archivos Dart comprobado sin cambios pendientes.
- `flutter analyze --no-pub`: limpio2,6s.
- Regresión completa `flutter test --no-pub`: **212 aprobadas67s**,190 anteriores+22 nuevas.
- Historial conservado: la primera ejecución se interrumpió tras formato; al retomarla se detectaron siete fallos en tests de pantalla por búsquedas solo hacia abajo de elementos descartados por ListView y por transición de ruta aún activa. Se corrigió el helper de navegación del test, sin ampliar cache de producción ni relajar aserciones. Tarjetas sin acción se revelan en vez de pulsarlas, evitando avisos de hit-test. La regresión final pasó sin esos fallos.
- Se comprueban: identidad/alias/faltantes/orden, límites, privacidad de errores, cero escrituras, estado vacío/carga/error/reintento, exclusión de caducados y cambio de día, acceso/retorno, texto200% en horizontal con teclado. No se certifica seguridad alimentaria.
- Build normal Gradle offline aprobado; el comando registró1h29m13s transcurridos. No se atribuye ese tiempo a una causa de rendimiento sin medición adicional. APK conservado en `mobile/build/recipes/20261204-091929-github-preflight/alertafood-recetas.apk`, SHA256 `2E012F0740ADD701F5EEAB57508C562B2CDB5AA046350C01D4D27044442D64E3`.
- `apk-inspection.json`: AAPT2/DEX/kernel verifican pantalla y catálogo de recetas presentes; paquete nativo diagnóstico, bootstrap manual y entrypoints de tests ausentes. Application diagnóstica ausente, inicializador normal de WorkManager conservado y sin permiso CAMERA. No equivale a prueba real de uso Android. Persisten avisos anteriores KGP/DSL/Gradle/acceso nativo; no se cambiaron paquetes ni herramientas para ocultarlos.

No se instaló ni probó esta función en un dispositivo real. El teléfono conserva la app anterior y el inventario confirmado; no se usó como fixture. No commit, push ni PR; publicación sujeta a revisión y palabra exacta APROBADO.
