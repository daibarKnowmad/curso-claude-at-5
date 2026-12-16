---
name: implement-plan
description: Implementa un plan de la carpeta plans/ (generado con plan-feature) tarea a tarea, en su propia rama de git, marcando las tareas y los criterios de aceptación a medida que se completan, y avisa en el canal de Slack #curso-cc5 al terminar. Usar cuando el usuario pida implementar, ejecutar o llevar a cabo un plan, una issue o una tarea que ya tiene plan.
argument-hint: "<ruta o nombre del plan, o número de issue>"
---

# implement-plan

Implementa un plan de `plans/` siguiendo sus tareas en orden. El plan es la fuente de verdad: se va actualizando a medida que avanzas, para que cualquiera pueda ver en qué punto está.

Entrada del usuario: $ARGUMENTS

## 1. Localizar el plan

- Si la entrada es una ruta o un nombre, abre `plans/<nombre>.md`.
- Si es un número de issue, busca en `plans/` el fichero `*-<num>-*.md`.
- Si no hay entrada o hay varias coincidencias, lista los planes de `plans/` con su estado y pregunta cuál.

## 2. Comprobar que se puede empezar

Para si se da alguna de estas situaciones y explica qué falta:

- **Dudas sin responder**: alguna duda de «Dudas para el usuario» sigue con `Respuesta: _pendiente_`. Muéstralas y pide las respuestas. Cuando el usuario conteste, anótalas en el plan, marca la duda con `[x]` y ajusta tareas y criterios antes de seguir.
- **Estado del plan** `Implementado`: pregunta si de verdad hay que volver a implementarlo.
- **Cambios sin commitear** en el árbol de trabajo (`git status`): pregunta si se commitean antes, se apartan con `git stash` o se para.

## 3. Preparar la rama

- Usa el nombre del campo **Rama** de los metadatos del plan.
- Si la rama no existe, créala desde `main`: `git switch main` y `git switch -c <rama>`.
- Si ya existe, cámbiate a ella (`git switch <rama>`) y continúa desde la primera tarea sin marcar.
- Cambia el **Estado** del plan a `En curso`.

## 4. Implementar tarea a tarea

Antes de empezar, lee `CLAUDE.md` y los ficheros citados en la sección **Contexto** del plan.

Para cada tarea sin marcar (`- [ ]`), en orden:

1. Haz **solo** lo que dice la tarea, en los ficheros que indica, siguiendo los patrones del proyecto que cita el plan.
2. Comprueba que el proyecto sigue sano:
   - Si has tocado la API: `npm test`, o un test concreto con `npx vitest run <fichero>` desde `packages/api`.
   - Si has tocado un frontend: `npm run build -w @resttek/<paquete>`.
   - Si la tarea es un test, ejecútalo y comprueba que pasa. Si es un test que reproduce un bug, comprueba primero que **falla** antes del arreglo.
3. Si pasa, marca la tarea en el plan: `- [ ]` → `- [x]`.
4. Si no consigues completarla o descubres que el plan está mal, **para y pregunta**. No improvises cambios fuera del alcance. Anota el problema en una sección `## Notas de implementación` al final del plan.

Haz un commit al terminar cada fase, siguiendo las reglas de `.claude/commands/commit.md` (Conventional Commits, en español). Incluye el fichero del plan actualizado y añade `Refs: #<issue>` si el plan tiene issue.

No hagas `git push`, no hagas merge a `main` y no borres ramas: eso lo decide el usuario.

## 5. Verificar los criterios de aceptación

Cuando todas las tareas estén marcadas:

- Recorre los **Criterios de aceptación** uno a uno y marca con `[x]` los que hayas comprobado, con tests o ejecutando la aplicación.
- Deja sin marcar los que necesiten una comprobación manual que no hayas podido hacer y lístalos para el usuario.
- Ejecuta la suite completa (`npm test`) y compila los frontends afectados.
- Cambia el **Estado** del plan a `Implementado`. Si quedan criterios sin verificar, usa `Implementado (pendiente de verificar)`.
- Haz el commit final con el plan actualizado.

## 6. Avisar en Slack

Avisa en el canal de Slack **#curso-cc5** con la herramienta de enviar mensajes del servidor MCP `slack` (configurado en `.mcp.json`). Si necesitas el ID del canal, búscalo antes por su nombre con la herramienta de búsqueda de canales del mismo servidor.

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

- La rama y la lista de commits creados (`git log --oneline main..HEAD`).
- Las tareas y los criterios de aceptación completados, y los que quedan pendientes con su motivo.
- El resultado de los tests y de los builds.
- Si se ha podido avisar en Slack.
- El siguiente paso que le toca al usuario: revisar, probar a mano y mergear a `main`.
