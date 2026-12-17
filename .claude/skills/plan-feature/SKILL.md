---
name: plan-feature
description: Genera un plan de implementación en Markdown (en plans/) para una issue de GitHub que indica el usuario, leída con GitHub CLI, a partir de la plantilla assets/template.md; si el plan afecta a varias aplicaciones, agrupa las tareas por aplicación para poder implementarlas en paralelo. Sube el plan como comentario de la issue y avisa en el canal de Slack #curso-cc5. Usar cuando el usuario pida planificar, preparar o desglosar una issue antes de implementarla. No implementa nada.
argument-hint: "<num_issue>"
---

# plan-feature

Genera un plan de implementación a partir de una issue de GitHub, lo guarda en `plans/` en la raíz del proyecto y lo **sube como comentario de la issue**. Al terminar avisa en el canal de Slack #curso-cc5. **Esta skill solo planifica: no modifica código, no crea ramas ni hace commits.** Para implementar el plan después, usa la skill `implement-plan`.

Entrada del usuario: $ARGUMENTS

## 1. Entender la tarea

1. **El usuario tiene que indicar la issue a planificar** (su número o la URL de la issue). No elijas tú una issue ni la busques por descripción. Si no la ha indicado, pídela y espera; no escribas nada hasta tenerla.
2. Lee la issue con GitHub CLI:
   - `gh issue view <num> --json number,title,body,labels,state,url,comments`
   - Si `gh` no está instalado o no está autenticado (`gh auth status`), para y dilo. Si la issue no existe, para e informa. Si está cerrada, avisa al usuario y pregunta si sigue adelante.
   - Lee también los comentarios: pueden aclarar el alcance o contener ya un plan (un comentario que empieza por `<!-- resttek-plan -->`). Si ya hay un plan en la issue, pregunta si se actualiza (se edita ese comentario, ver paso 5) o si se para.
3. Clasifica el tipo con las etiquetas de la issue y su contenido: `feature`, `bug`, `refactor`, `docs`, `test` o `chore`. Las etiquetas `proyecto:*` indican los paquetes afectados (orientativo: confírmalo al investigar el código).
4. Si la descripción es tan ambigua que no se puede ni explorar el código, pregunta antes de seguir. Las dudas de detalle no bloquean: van a la sección de dudas del plan.

## 2. Investigar el código

Antes de escribir el plan, lee lo necesario para que el plan sea concreto:

- `CLAUDE.md` y la documentación de `docs/` relacionada (arquitectura, dominio, glosario).
- Los ficheros y capas que habrá que tocar, y un ejemplo existente del mismo patrón que se deba imitar (p. ej. otro endpoint, store o componente parecido).
- Los tests existentes de esa zona, para saber dónde y cómo añadir los nuevos.
- Para un bug: reproduce el razonamiento hasta la causa raíz o, si no es posible, deja una hipótesis explícita.

Cita rutas concretas en el plan (`ruta/fichero.ts:línea`). No inventes ficheros, funciones ni comandos: si algo no existe todavía, dilo («crear `…`»).

## 3. Nombrar el plan

- Fecha de hoy en formato `yyyyMMdd`: obtenla del sistema (`date +%Y%m%d` en bash o `Get-Date -Format yyyyMMdd` en PowerShell), no la supongas.
- `breve_descripcion`: 2-5 palabras en kebab-case, minúsculas, sin tildes, sin «ñ» ni caracteres especiales (p. ej. `gestion-mesas`, `paginar-restaurantes`).
- **Nombre del plan**: `<yyyyMMdd>-<num_issue>-<breve_descripcion>`, p. ej. `20261215-5-gestion-mesas`.
- **Nombre de la rama**: el mismo nombre sin la fecha: `<num_issue>-<breve_descripcion>`, p. ej. `5-gestion-mesas`.
- Fichero: `plans/<nombre del plan>.md`. Crea la carpeta `plans/` si no existe. Si el fichero ya existe, no lo sobrescribas: pregunta si se actualiza o se crea otro.

## 4. Redactar el plan

Lee [assets/template.md](assets/template.md) y rellénalo completo, sustituyendo todos los `{{…}}` y respetando el orden y los títulos de las secciones:

1. **Metadatos**: nombre del plan, rama, issue (con enlace), tipo, paquetes afectados, fecha (`yyyy-MM-dd`), estado `Borrador` y estimación total (suma de las tareas). El campo «Plan en la issue» se rellena tras publicar el comentario (paso 5).
2. **Tarea**: qué y por qué. Para un bug: actual vs. esperado y pasos para reproducirlo.
3. **Contexto**: lo que has aprendido en el paso 2 y que necesita quien implemente.
4. **Alcance**: qué entra y, explícitamente, qué queda fuera.
5. **Estrategia de implementación**: secuencial (una aplicación) o paralela con subagentes (varias), con la tabla de oleadas y grupos.
6. **Tareas**:
   - **Agrupación por aplicación.** Determina qué aplicaciones (paquetes) toca el plan: `api`, `web-admin`, `web-empleados`, `web-clientes`, `web-shared`.
     - Si toca **una sola**, usa un único grupo.
     - Si toca **varias**, agrupa las tareas en un bloque por aplicación (`### Grupo: <paquete>`), de modo que cada grupo se pueda implementar de forma independiente y en paralelo por un subagente distinto. Un grupo no puede modificar ficheros de otro grupo.
     - Declara en «Estrategia de implementación» las **dependencias entre grupos** (p. ej. los frontends dependen del contrato de la API, y las apps dependen de `web-shared` si se modifica) y organízalos en **oleadas**: los grupos de una oleada son independientes entre sí y se lanzan a la vez; una oleada empieza cuando termina la anterior. Si no hay dependencias, todo va en una oleada.
     - Si un cambio común (modelo compartido, contrato de API) lo necesitan varios grupos, ponlo en un grupo propio en una oleada anterior.
   - Checkboxes `- [ ]`, con numeración única en todo el plan (`T1`, `T2`…, sin repetir entre grupos).
   - Cada tarea dura **entre 5 y 10 minutos**. Si una tarea es mayor, divídela; si es trivial, únela a otra.
   - Cada tarea es una acción concreta e indica los ficheros que toca.
   - **TDD: cada tarea incluye su test y su código.** Primero se escribe el test, que debe fallar. Después va el código mínimo que lo hace pasar. Indica en la tarea el fichero de test, el fichero de código y qué comprueba el test. No hagas tareas de «solo test» ni dejes los tests para el final.
   - Para un bug, el test de la primera tarea reproduce el fallo.
   - **Al terminar cada tarea se hace un commit con su test y su código.** Por eso cada tarea tiene que ser un cambio coherente que se pueda commitear solo.
   - Si el paquete no tiene tests configurados (hoy, los frontends), la tarea indica cómo se verifica: build, prueba manual o script de Playwright. Anótalo en «Decisiones tomadas por el agente».
   - Ordénalas, dentro de cada grupo, para que tras cada una el proyecto compile y los tests pasen.
   - Termina con una sección de **Verificación final** (fuera de los grupos; la hace la integración): suite de tests completa, build de los frontends afectados y prueba manual del flujo.
7. **Criterios de aceptación**: checkboxes `- [ ]`, numerados `CA1`, `CA2`…, observables y verificables (preferiblemente «Dado…, cuando…, entonces…»). Incluye los casos de error y de permisos/roles si aplican.
8. **Dudas y decisiones**:
   - **Dudas para el usuario**: checkboxes con la pregunta, las opciones, tu recomendación y `Respuesta: _pendiente_`.
   - **Decisiones tomadas por el agente**: todo lo que hayas decidido sin preguntar (nombres, enfoque, valores por defecto, qué queda fuera…), con su motivo y la alternativa descartada.
   - Si no hay dudas o decisiones, escribe «Ninguna» en lugar de borrar la sección.

Elimina de la plantilla los textos de ayuda entre llaves; no dejes ningún `{{` en el fichero final.

## 5. Subir el plan a la issue

Cuando el plan esté guardado, publícalo como **comentario de la issue** (el plan en la issue es lo que habilita `implement-plan`):

1. Crea un fichero temporal (en el directorio temporal de la sesión, no en el repo) cuya primera línea sea el marcador `<!-- resttek-plan -->`, seguida del contenido íntegro de `plans/<nombre del plan>.md`.
2. Publícalo: `gh issue comment <num> --body-file <fichero temporal>`.
3. Si ya existía un comentario con el marcador y el usuario ha elegido actualizarlo, edítalo en lugar de crear otro:
   - Obtén su id: `gh api "repos/{owner}/{repo}/issues/<num>/comments" --jq '.[] | select(.body | startswith("<!-- resttek-plan -->")) | .id'`
   - `gh api "repos/{owner}/{repo}/issues/comments/<id>" -X PATCH -F body=@<fichero temporal>`
4. Anota la URL del comentario (la devuelve `gh issue comment`) en el campo «Plan en la issue» del plan, y vuelve a sincronizar el comentario para que lo incluya.

Siempre que el plan cambie después (por ejemplo, al responder las dudas), **vuelve a sincronizar el comentario** de la issue con el fichero local.

Si no se puede publicar (sin permisos, sin red), el plan queda en `plans/`; dilo claramente en la respuesta, porque sin el comentario en la issue el plan no se considera listo.

## 6. Avisar en Slack

Cuando el plan esté en la issue, avisa en el canal de Slack **#curso-cc5** con la herramienta `slack_post_message` del servidor MCP `slack` (`@modelcontextprotocol/server-slack`, configurado en `.mcp.json`). Esa herramienta necesita el ID del canal: búscalo antes por su nombre con `slack_list_channels`.

Mensaje (en español, breve):

```
:memo: Plan listo: <título del plan>
• Plan: plans/<nombre del plan>.md
• Rama: <rama>
• Issue: <issue> (plan comentado: <URL del comentario>)
• Grupos: <aplicaciones y oleadas, o «una sola aplicación»>
• Tareas: <n> (~<estimación total>)
• Dudas pendientes: <n> (o «ninguna»)
```

Si el servidor de Slack no está disponible, no está autorizado o el envío falla, **no bloquees la skill**: termina igualmente y di en tu respuesta que no se ha podido avisar y por qué (por ejemplo, «autoriza Slack con /mcp»).

## 7. Informar

Al terminar, responde con:

- La ruta del plan, la URL del comentario de la issue y el nombre de la rama.
- Los grupos por aplicación y las oleadas, si hay más de una aplicación.
- Un resumen de 2-3 líneas del enfoque y el número de tareas con la estimación total.
- Las dudas para el usuario, listadas, para que pueda contestarlas directamente. Cuando las responda, actualiza el plan (y el comentario de la issue): marca la duda, anota la respuesta y ajusta tareas y criterios si cambian.
