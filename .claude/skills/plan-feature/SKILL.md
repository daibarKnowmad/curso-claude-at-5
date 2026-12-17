---
name: plan-feature
description: Genera un plan de implementación en Markdown (en la carpeta plans/ de la raíz) para una nueva funcionalidad, un bug, un refactor o una issue, a partir de la plantilla assets/template.md, y avisa en el canal de Slack #curso-cc5 al terminar. Usar cuando el usuario pida planificar, preparar o desglosar una tarea, feature, bug o issue antes de implementarla. No implementa nada.
argument-hint: "<num_issue o descripción de la tarea>"
---

# plan-feature

Genera un plan de implementación y lo guarda en `plans/` en la raíz del proyecto. Al terminar avisa en el canal de Slack #curso-cc5. **Esta skill solo planifica: no modifica código, no crea ramas ni hace commits.** Para implementar el plan después, usa la skill `implement-plan`.

Entrada del usuario: $ARGUMENTS

## 1. Entender la tarea

1. Identifica qué se pide y el número de issue.
   - Si la entrada incluye un número de issue y `gh` está disponible, lee la issue con `gh issue view <num>` (título, cuerpo, etiquetas). Si no, busca la issue en `scripts/issues.json` por título.
   - Si no hay número de issue, pregúntalo al usuario. Si confirma que no existe, usa `sin-issue` en su lugar y anótalo en «Decisiones tomadas por el agente».
2. Clasifica el tipo: `feature`, `bug`, `refactor`, `docs`, `test` o `chore`.
3. Si la descripción es tan ambigua que no se puede ni explorar el código, pregunta antes de seguir. Las dudas de detalle no bloquean: van a la sección de dudas del plan.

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

1. **Metadatos**: nombre del plan, rama, issue (con enlace si hay remoto en GitHub), tipo, paquetes afectados, fecha (`yyyy-MM-dd`), estado `Borrador` y estimación total (suma de las tareas).
2. **Tarea**: qué y por qué. Para un bug: actual vs. esperado y pasos para reproducirlo.
3. **Contexto**: lo que has aprendido en el paso 2 y que necesita quien implemente.
4. **Alcance**: qué entra y, explícitamente, qué queda fuera.
5. **Tareas**:
   - Checkboxes `- [ ]`, numeradas `T1`, `T2`… y agrupadas en fases si ayuda.
   - Cada tarea dura **entre 5 y 10 minutos**. Si una tarea es mayor, divídela; si es trivial, únela a otra.
   - Cada tarea es una acción concreta e indica los ficheros que toca.
   - **TDD: cada tarea incluye su test y su código.** Primero se escribe el test, que debe fallar. Después va el código mínimo que lo hace pasar. Indica en la tarea el fichero de test, el fichero de código y qué comprueba el test. No hagas tareas de «solo test» ni dejes los tests para el final.
   - Para un bug, el test de la primera tarea reproduce el fallo.
   - **Al terminar cada tarea se hace un commit con su test, su código y el plan actualizado.** Por eso cada tarea tiene que ser un cambio coherente que se pueda commitear solo.
   - Si el paquete no tiene tests configurados (hoy, los frontends), la tarea indica cómo se verifica: build, prueba manual o script de Playwright. Anótalo en «Decisiones tomadas por el agente».
   - Ordénalas para que tras cada una el proyecto compile y los tests pasen.
   - Termina con tareas de verificación: suite de tests completa y prueba manual del flujo.
6. **Criterios de aceptación**: checkboxes `- [ ]`, numerados `CA1`, `CA2`…, observables y verificables (preferiblemente «Dado…, cuando…, entonces…»). Incluye los casos de error y de permisos/roles si aplican.
7. **Dudas y decisiones**:
   - **Dudas para el usuario**: checkboxes con la pregunta, las opciones, tu recomendación y `Respuesta: _pendiente_`.
   - **Decisiones tomadas por el agente**: todo lo que hayas decidido sin preguntar (nombres, enfoque, valores por defecto, qué queda fuera…), con su motivo y la alternativa descartada.
   - Si no hay dudas o decisiones, escribe «Ninguna» en lugar de borrar la sección.

Elimina de la plantilla los textos de ayuda entre llaves; no dejes ningún `{{` en el fichero final.

## 5. Avisar en Slack

Cuando el plan esté guardado, avisa en el canal de Slack **#curso-cc5** con la herramienta `slack_post_message` del servidor MCP `slack` (`@modelcontextprotocol/server-slack`, configurado en `.mcp.json`). Esa herramienta necesita el ID del canal: búscalo antes por su nombre con `slack_list_channels`.

Mensaje (en español, breve):

```
:memo: Plan listo: <título del plan>
• Plan: plans/<nombre del plan>.md
• Rama: <rama>
• Issue: <issue>
• Tareas: <n> (~<estimación total>)
• Dudas pendientes: <n> (o «ninguna»)
```

Si el servidor de Slack no está disponible, no está autorizado o el envío falla, **no bloquees la skill**: termina igualmente y di en tu respuesta que no se ha podido avisar y por qué (por ejemplo, «autoriza Slack con /mcp»).

## 6. Informar

Al terminar, responde con:

- La ruta del plan y el nombre de la rama.
- Un resumen de 2-3 líneas del enfoque y el número de tareas con la estimación total.
- Las dudas para el usuario, listadas, para que pueda contestarlas directamente. Cuando las responda, actualiza el plan: marca la duda, anota la respuesta y ajusta tareas y criterios si cambian.
