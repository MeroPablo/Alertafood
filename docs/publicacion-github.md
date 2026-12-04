# Preparación de publicación inicial en GitHub

## Destino solicitado

El usuario indicó `https://github.com/MeroPablo/Alertafood.git` y confirmó que es público. Después de revisar los resultados y el flujo, respondió exactamente **APROBADO**, autorizando la configuración del remoto, identidad noreply, commits y subida en rama/PR, sin fusión automática.

Estado inicial observado mediante operaciones de solo lectura, antes de esa aprobación:

- Repositorio Git local existente, rama main sin commits y sin remoto configurado. No se inicializó un repositorio nuevo ni se configuró origin.
- `git ls-remote --heads --tags` sobre el destino terminó correctamente sin ramas ni tags anunciados.
- Identidad de autor Git configurada, pero su correo no es un noreply de GitHub. El correo de autor sería público en commits; no se imprime ni se cambia sin autorización.
- Propuesta de identidad pública para esta importación: nombre `MeroPablo` y correo `189271210+MeroPablo@users.noreply.github.com`, formado con el ID/login de su perfil público verificado. Evita exponer el correo personal y no requiere cambiar configuración global. Pendiente de aprobación antes de configurar la identidad local.
- CLI `gh` no disponible. No se instaló ni se inspeccionaron/exportaron credenciales.

## Qué se pretende publicar

Código Flutter/Dart/Android, tests, herramientas de diagnóstico, pubspec.lock, documentación y perfiles `.opencode/agents/`. Los Word originales se mantienen sin modificar por las instrucciones del proyecto.

Se excluyen bases de datos/inventario, `.env`, claves de firma, configuración local, cachés, build, APK/AAB y archivos temporales. Se amplió `.gitignore` de `~$*.docx` a `~$*`: Word también creó un archivo de bloqueo para Markdown; no se borró ni leyó su contenido. Es una regla de exclusión, no una eliminación.

Primer barrido, antes de añadir estos informes:174 archivos/~1,24MB, sin archivos candidatos de credenciales/inventario ni archivos mayores de10MiB entre los no ignorados. No se detectaron patrones de claves privadas, tokens GitHub, AWS o OpenAI en los archivos de texto examinados. **Es un barrido limitado de patrones, no una garantía exhaustiva de ausencia de información personal o secretos.** Repetir el inventario y revisar el contenido definitivo antes de staging/publicación; no subir el árbol completo sin filtros.

## Verificaciones y límites

La función R-01 de recetas quedó con formato comprobado, análisis limpio y212 pruebas Flutter aprobadas. Build normal offline e inspección AAPT2/DEX/kernel aprobados, APK2E012F... conservado localmente, sin instalar. Los diagnósticos F2-09 están opt-in y T-02 sigue pendiente; no describir los recordatorios automáticos como terminados. Recetas no incluye cámara ni reconocimiento de fotografías. Los binarios locales no forman parte de la importación Git.

## Flujo autorizado y avance

1. Build/inspección terminados y documentación actualizada; presentar cambios, resultados y limitaciones al usuario.
2. Aprobar la identidad noreply propuesta y resolver autenticación/PR con las herramientas disponibles. La ausencia de gh no autoriza instalarlo; usar Git/autenticación segura existente y, si no hay vía disponible para el PR, informar el bloqueo. No pedir tokens ni contraseñas por el chat ni instalar herramientas sin permiso.
3. Aprobación exacta **APROBADO** recibida, incluido permiso para configurar el remoto indicado y el arranque inicial de ramas.
4. Como el destino no anuncia rama base, preparar una base mínima main antes del PR, conservando una rama independiente de trabajo. Propuesta: primer commit con `.gitignore` en rama de preparación, publicar ese mismo commit como base main; luego crear `feature/importacion-inicial`, incorporar aplicación/tests/docs y abrir PR contra main.
5. Solicitar revisión a **luis149**. Si GitHub no permite pedirla por falta de acceso del revisor, informar y pedir al propietario habilitarlo; no omitirla silenciosamente.
6. No fusionar el PR sin autorización explícita de luis149. Nuevas correcciones requieren volver a esperar APROBADO antes de publicarlas.

Tras APROBADO se revalidaron los176 archivos contra sus hashes revisados; no había staging ni cambios de usuario adicionales. Se configuraron origin y autor noreply **solo en el repositorio local**, se creó `chore/base-repositorio` con commit base `af3a1aa` (solo .gitignore), y se preparó `feature/importacion-inicial` con los175 archivos restantes. No hubo instalación global, modificación de configuración Git global ni credenciales en archivos. La revisión de whitespace conserva los dos saltos Markdown explícitos de `docs/informe-avance.md:3–4` sin modificar ese documento histórico; los otros archivos pasan diff --check.

En el momento de guardar este avance todavía faltan commit de importación, push, autenticación de escritura y PR/revisión de luis149. La disponibilidad pública en una rama/PR no es una entrega release ni una publicación en Play Store. El resultado remoto debe comprobarse, no inferirse del commit local.

## Resultado de la publicación autorizada

- Base mínima `main`: commit `af3a1aae46f37bf4e6c7bbce48fc596247f3f6cd`, solo .gitignore.
- Importación: commit `90efe47d14875aa70498b2446c7e4a33bc4e484d`,175 archivos adicionales, en `feature/importacion-inicial`. Ambos refs se subieron con push atómico, sin force.
- Aplicación completa: https://github.com/MeroPablo/Alertafood/tree/feature/importacion-inicial
- PR abierto contra main: https://github.com/MeroPablo/Alertafood/pull/1 . **No fusionado**.
- Autor configurado con noreply solo en Git local. Se usó la autenticación existente de Git para push y API; no se instaló gh ni se escribieron credenciales en archivos.
- GitHub rechazó la solicitud de revisión a `luis149` con HTTP422: el revisor debe ser colaborador. **La revisión no quedó asignada.** El propietario debe habilitar su acceso en Settings → Collaborators; no se envió invitación ni se amplió ningún permiso automáticamente.
- El primer reporte local de API contenía un número PR0 inválido por tratar una lista vacía como un elemento en PowerShell. La consulta pública independiente confirmó que no existía PR; se corrigió el tratamiento de la lista y se verificó el PR1 real. El reporte inválido se conserva como evidencia histórica, no como prueba de creación.

La revisión de código y la autorización explícita de luis149 siguen siendo necesarias antes de fusionar. El contenido de main permanecerá mínimo mientras no se apruebe esa fusión; para consultar el código usar la rama o el PR indicados. Los212 tests/build/inspección corresponden al código importado; esta actualización solo documenta el resultado, sin cambios de aplicación ni nuevas pruebas Android.
