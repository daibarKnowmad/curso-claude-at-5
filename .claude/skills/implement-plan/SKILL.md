---
name: implement-plan
description: Implementa un plan de la carpeta plans/ (generado con plan-feature) tarea a tarea, en su propia rama de git, marcando las tareas y los criterios de aceptación a medida que se completan, y avisa en el canal de Slack #curso-cc5 al terminar. Usar cuando el usuario pida implementar, ejecutar o llevar a cabo un plan, una issue o una tarea que ya tiene plan.
argument-hint: "<ruta o nombre del plan, o número de issue>"
---

# implement-plan

Implementa un plan de `plans/` siguiendo sus tareas en orden. El plan es la fuente de verdad: se va actualizando a medida que avanzas, para que cualquiera pueda ver en qué punto está.

Entrada del usuario: $ARGUMENTS

## 1. Localizar el plan

**El usuario tiene que indicar qué plan se implementa. Hasta que lo haga, no se toca nada**: ni ramas, ni código, ni el plan.

- Si la entrada es una ruta o un nombre, abre `plans/<nombre>.md`.
- Si es un número de issue, busca en `plans/` el fichero `*-<num>-*.md`.
- Si no hay entrada o hay varias coincidencias, lista los planes de `plans/` con su estado. Pregunta cuál implementar y espera la respuesta.

## 2. Comprobar que se puede empezar

Para si se da alguna de estas situaciones y explica qué falta:

- **Dudas sin responder**: alguna duda de «Dudas para el usuario» sigue con `Respuesta: _pendiente_`. Muéstralas y pide las respuestas. Cuando el usuario conteste, anótalas en el plan, marca la duda con `[x]` y ajusta tareas y criterios antes de seguir.
- **Estado del plan** `Implementado`: pregunta si de verdad hay que volver a implementarlo.
- **Cambios sin commitear** en el árbol de trabajo (`git status`): pregunta si se commitean antes, se apartan con `git stash` o se para.

## 3. Preparar la rama

- Usa el nombre del campo **Rama** de los metadatos del plan.
- La rama base es **`development`**:
  - Si `development` no existe, créala primero desde `main` o desde `master`, la que exista: `git switch -c development main`.
  - Si no existe ninguna de las dos, para y pregunta.
- Si la rama del plan no existe, créala desde `development`: `git switch development` y `git switch -c <rama>`.
- Si ya existe, cámbiate a ella (`git switch <rama>`) y continúa desde la primera tarea sin marcar.
- Cambia el **Estado** del plan a `En curso`.

## 4. Implementar tarea a tarea, con TDD estricto

Antes de empezar, lee `CLAUDE.md` y los ficheros citados en la sección **Contexto** del plan.

Para cada tarea sin marcar (`- [ ]`), de una en una y en orden:

1. **Rojo.** Escribe primero el test de la tarea. Ejecútalo y comprueba que **falla**, y que falla por el motivo esperado, no por un error de compilación o de import. Si pasa sin tocar el código, el test no prueba nada: corrígelo.
2. **Verde.** Escribe el código mínimo para que el test pase. Haz **solo** lo que dice la tarea, en los ficheros que indica, siguiendo los patrones del proyecto que cita el plan.
3. **Refactor.** Limpia el código si hace falta, sin cambiar el comportamiento.
4. **Comprueba** que todo sigue en verde:
   - API: `npm test`, o un test concreto con `npx vitest run <fichero>` desde `packages/api`.
   - Frontend: `npm run build -w @resttek/<paquete>`. Los frontends no tienen tests configurados: verifica como indique la tarea (build, prueba manual o Playwright) y anótalo en «Notas de implementación».
5. **Marca** la tarea en el plan: `- [ ]` → `- [x]`.
6. **Commit** de la tarea con su test, su código y el plan actualizado. Sigue el comando `/commit` (`.claude/commands/commit.md`): Conventional Commits, en español, con `Refs: #<issue>` si el plan tiene issue. **No preguntes al usuario por el mensaje**, para no bloquear el desarrollo.

Si no consigues completar una tarea o descubres que el plan está mal, **para y pregunta**. No improvises cambios fuera del alcance. Anota el problema en una sección `## Notas de implementación` al final del plan.

No hagas `git push`, no hagas merge a `development` ni a `main` y no borres ramas: eso lo decide el usuario.

## 5. Verificar los criterios de aceptación

Cuando todas las tareas estén marcadas:

- Recorre los **Criterios de aceptación** uno a uno y marca con `[x]` los que hayas comprobado, con tests o ejecutando la aplicación.
- Deja sin marcar los que necesiten una comprobación manual que no hayas podido hacer y lístalos para el usuario.
- Ejecuta la suite completa (`npm test`) y compila los frontends afectados.
- Cambia el **Estado** del plan a `Implementado`. Si quedan criterios sin verificar, usa `Implementado (pendiente de verificar)`.
- Haz el commit final con el plan actualizado.

## 6. Avisar en Slack

Avisa en el canal de Slack **#curso-cc5** con la herramienta `slack_post_message` del servidor MCP `slack` (`@modelcontextprotocol/server-slack`, configurado en `.mcp.json`). Esa herramienta necesita el ID del canal: búscalo antes por su nombre con `slack_list_channels`.

Mensaje (en español, breve):

```
:white_check_mark: Implementación terminada: <título del plan>
• Rama: <rama> (<n> commits, sin push)
• Tareas: <hechas>/<total>
• Criterios de aceptación verificados: <n>/<total>
• Tests: <resultado de npm test>
• Pendiente: <criterios sin verificar o «nada»>
```

Si la implementación se ha parado a medias, avisa igualmente indicando en qué tarea se ha parado y por qué.

Si el servidor de Slack no está disponible, no está autorizado o el envío falla, **no bloquees la skill**: termina igualmente y di en tu respuesta que no se ha podido avisar y por qué (por ejemplo, «autoriza Slack con /mcp»).

## 7. Informar

Responde con:

Un **resumen breve**:

- La rama y la lista de commits creados (`git log --oneline development..HEAD`).
- Las tareas y los criterios de aceptación completados, y los que quedan pendientes con su motivo.
- El resultado de los tests y de los builds.
- Si se ha podido avisar en Slack.
- El siguiente paso que le toca al usuario: revisar, probar a mano y mergear a `development`.
