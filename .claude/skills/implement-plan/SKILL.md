---
name: implement-plan
description: Implementa el plan de una issue de GitHub que indica el usuario, tarea a tarea y con TDD, en git worktrees (un worktree de integración y, si el plan tiene varios grupos por aplicación, un worktree y un subagente por grupo en paralelo). Exige que el plan exista (comentario de la issue / plans/); si no existe, no implementa nada. Al terminar deja la PR lista para revisar y avisa en el canal de Slack #curso-cc5. Usar cuando el usuario pida implementar, ejecutar o llevar a cabo una issue que ya tiene plan.
argument-hint: "<num_issue>"
---

# implement-plan

Implementa el plan de una issue siguiendo sus tareas, en **git worktrees**, y deja una **pull request lista para revisar**. El plan es la fuente de verdad: se va actualizando a medida que se avanza.

Entrada del usuario: $ARGUMENTS

## 1. Localizar la issue y el plan

**El usuario tiene que indicar la issue a implementar** (número o URL). No elijas una tú. Hasta que la indique, no se toca nada: ni ramas, ni worktrees, ni código, ni el plan.

1. Comprueba que `gh` funciona (`gh auth status`). Si no, para y dilo.
2. Lee la issue: `gh issue view <num> --json number,title,state,url,comments`. Si no existe o está cerrada, para e informa (si está cerrada, pregunta si se sigue).
3. **El plan tiene que existir.** Se considera que existe si hay en la issue un comentario cuyo texto empieza por `<!-- resttek-plan -->` (el que sube `plan-feature`):
   - Obtén el último con `gh api "repos/{owner}/{repo}/issues/<num>/comments" --jq '[.[] | select(.body | startswith("<!-- resttek-plan -->"))] | last | .body'`.
   - Busca el fichero local `plans/*-<num>-*.md`.
   - Si hay comentario y no hay fichero local, crea `plans/<nombre>.md` con el contenido del comentario (sin la línea del marcador). Esto no es implementar: solo restaurar el plan. El nombre del plan está en la tabla de metadatos del comentario.
   - Si hay ambos y difieren, para y pregunta cuál es el bueno.
   - **Si no hay comentario con el plan en la issue, NO IMPLEMENTES NADA.** No crees ramas ni worktrees ni escribas código. Dile al usuario que la issue no tiene plan y que primero debe ejecutar `/plan-feature <num>`. Aquí termina la skill.

## 2. Comprobar que se puede empezar

Para si se da alguna de estas situaciones y explica qué falta:

- **Dudas sin responder**: alguna duda de «Dudas para el usuario» sigue con `Respuesta: _pendiente_`. Muéstralas y pide las respuestas. Cuando el usuario conteste, anótalas en el plan, marca la duda con `[x]`, ajusta tareas y criterios y vuelve a sincronizar el comentario de la issue (`gh api "repos/{owner}/{repo}/issues/comments/<id>" -X PATCH -F body=@<fichero con marcador + plan>`) antes de seguir.
- **Estado del plan** `Implementado`: pregunta si de verdad hay que volver a implementarlo.
- **Cambios sin commitear** en el árbol de trabajo principal (`git status`): pregunta si se commitean, se apartan con `git stash` o se para. (Los worktrees parten de commits, no de cambios sin commitear.)

## 3. Preparar los worktrees

Todo el trabajo se hace en worktrees, **nunca** en el árbol de trabajo principal. Se crean fuera del repositorio, en la carpeta hermana `../resttek-worktrees/` (`<rama>` con `/` sustituidos por `-` si los hubiera).

**Rama base**: `development`. Si no existe, créala desde `main` o `master` (la que exista) con `git branch development main`; si no existe ninguna de las dos, para y pregunta. Si `origin` tiene `development`, comprueba que la local no está por detrás (`git fetch origin development`).

**Rama del plan** (campo **Rama** de los metadatos, p. ej. `5-gestion-mesas`): créala desde `development` si no existe (`git branch <rama> development`). Si ya existe, se reutiliza y se continúa desde la primera tarea sin marcar.

### Worktree de integración (siempre)

```bash
git worktree add ../resttek-worktrees/<rama> <rama>
cd ../resttek-worktrees/<rama> && npm install
```

Es el worktree donde vive la rama del plan. Cada worktree necesita su propio `npm install` (no comparten `node_modules`). Si la rama ya está sacada en otro worktree, reutilízalo (`git worktree list`).

En el worktree de integración, cambia el **Estado** del plan a `En curso` y haz un commit (`docs: marca en curso el plan de la issue #<num>`).

### Elegir el modo según el plan

Lee «Estrategia de implementación» del plan:

- **Un solo grupo** → modo secuencial: trabaja directamente en el worktree de integración (apartado 4A). No hacen falta más worktrees.
- **Varios grupos por aplicación** → modo paralelo (apartado 4B): además del de integración, **un worktree por grupo**, cada uno con su rama, para que cada subagente trabaje de forma independiente.

## 4A. Modo secuencial (un solo grupo)

En el worktree de integración, aplica el ciclo de tarea (apartado 5) a cada tarea sin marcar, en orden. Después, ve al apartado 6.

## 4B. Modo paralelo (varios grupos)

Por cada **oleada** del plan, en orden:

1. **Crea un worktree por grupo de la oleada**, con una rama propia que sale de la rama de integración tal y como esté en ese momento (así cada oleada ve el código de las anteriores):

   ```bash
   git worktree add -b <rama>--<grupo> ../resttek-worktrees/<rama>--<grupo> <rama>
   cd ../resttek-worktrees/<rama>--<grupo> && npm install
   ```

   Ejemplo: `5-gestion-mesas--api`, `5-gestion-mesas--web-admin`.

2. **Lanza un subagente por grupo, todos en la misma respuesta** (una sola llamada con varias invocaciones de `Agent`, para que corran a la vez; tipo `general-purpose`). Cada prompt tiene que ser autosuficiente e incluir:
   - La ruta **absoluta** de su worktree: trabaja solo allí y no toca ningún otro worktree ni el árbol principal.
   - La ruta del plan, el grupo que le toca y las tareas exactas (`T<n>`–`T<m>`). Solo hace esas tareas y solo edita ficheros de su aplicación.
   - Que lea `CLAUDE.md` y la sección «Contexto» del plan, y que aplique el ciclo de tarea del apartado 5 (TDD estricto, comprobación, commit por tarea).
   - **No edita el plan** (el checkbox lo marca el orquestador al integrar; así no hay conflictos en el fichero) y **no hace push, merge ni borra ramas**.
   - Que si se atasca o descubre que el plan está mal, pare y lo cuente en su informe sin improvisar.
   - Que su informe final liste los commits creados, el resultado de tests/build y cualquier problema.

3. **Espera a que terminen todos los subagentes de la oleada.** Si alguno falla o queda a medias, no lances la siguiente oleada: informa al usuario y pregunta.

4. **Integra** en el worktree de integración, un grupo tras otro:

   ```bash
   cd ../resttek-worktrees/<rama>
   git merge --no-ff <rama>--<grupo> -m "merge: integra el grupo <grupo> de la issue #<num>"
   ```

   Resuelve los conflictos si los hay (no deberían: los grupos tocan ficheros distintos; si el conflicto indica que el plan agrupó mal, anótalo en «Notas de implementación»). Tras integrar toda la oleada, ejecuta los tests y los builds afectados en el worktree de integración; si fallan, arréglalo allí.

5. **Marca en el plan** (en el worktree de integración) las tareas completadas de los grupos integrados y haz un commit (`docs: marca las tareas de <grupos> en el plan de la issue #<num>`).

6. Cuando una oleada está integrada, **retira sus worktrees de grupo** (`git worktree remove ../resttek-worktrees/<rama>--<grupo>`) y borra sus ramas ya mergeadas (`git branch -d <rama>--<grupo>`). Pasa a la oleada siguiente (paso 1).

Después de la última oleada, ejecuta las tareas de **Verificación final** en el worktree de integración y ve al apartado 6.

## 5. Ciclo de tarea, con TDD estricto

Antes de empezar, lee `CLAUDE.md` y los ficheros citados en la sección **Contexto** del plan. Para cada tarea sin marcar (`- [ ]`), de una en una y en orden, en el worktree que te corresponda:

1. **Rojo.** Escribe primero el test de la tarea. Ejecútalo y comprueba que **falla**, y que falla por el motivo esperado, no por un error de compilación o de import. Si pasa sin tocar el código, el test no prueba nada: corrígelo.
2. **Verde.** Escribe el código mínimo para que el test pase. Haz **solo** lo que dice la tarea, en los ficheros que indica, siguiendo los patrones del proyecto que cita el plan.
3. **Refactor.** Limpia el código si hace falta, sin cambiar el comportamiento.
4. **Comprueba** que todo sigue en verde:
   - API: `npm test`, o un test concreto con `npx vitest run <fichero>` desde `packages/api`.
   - Frontend: `npm run build -w @resttek/<paquete>`. Los frontends no tienen tests configurados: verifica como indique la tarea (build, prueba manual o Playwright) y anótalo en «Notas de implementación».
5. **Marca** la tarea en el plan: `- [ ]` → `- [x]`. *(En modo paralelo, los subagentes no tocan el plan: lo hace el orquestador, apartado 4B.5.)*
6. **Commit** de la tarea con su test, su código y, en modo secuencial, el plan actualizado. Sigue el comando `/commit` (`.claude/commands/commit.md`): Conventional Commits, en español, con `Refs: #<issue>`. **No preguntes al usuario por el mensaje**, para no bloquear el desarrollo.

Si no consigues completar una tarea o descubres que el plan está mal, **para y pregunta**. No improvises cambios fuera del alcance. Anota el problema en una sección `## Notas de implementación` al final del plan.

## 6. Verificar los criterios de aceptación

Cuando todas las tareas estén marcadas, en el worktree de integración:

- Recorre los **Criterios de aceptación** uno a uno y marca con `[x]` los que hayas comprobado, con tests o ejecutando la aplicación.
- Deja sin marcar los que necesiten una comprobación manual que no hayas podido hacer y lístalos para el usuario.
- Ejecuta la suite completa (`npm test`) y compila los frontends afectados.
- Cambia el **Estado** del plan a `Implementado`. Si quedan criterios sin verificar, usa `Implementado (pendiente de verificar)`.
- Haz el commit final con el plan actualizado.
- Sincroniza el comentario del plan en la issue con el fichero final (mismo método que en `plan-feature`).

## 7. Dejar la PR lista para revisar

Desde el worktree de integración:

1. Sube la rama: `git push -u origin <rama>`. (Es el único push que hace la skill, y solo de la rama del plan; nunca se empuja `development` ni `main`.)
2. Crea la PR contra `development`, **lista para revisar (no draft)**:

   ```bash
   gh pr create --base development --head <rama> --title "<tipo>: <título de la issue>" --body-file <fichero temporal con el cuerpo>
   ```

   Cuerpo de la PR (en español):
   - `Closes #<num>` (la issue se cerrará al mergear).
   - **Resumen** de 2-4 líneas de lo implementado.
   - **Cambios por aplicación** (un punto por grupo/paquete).
   - **Plan**: enlace al comentario del plan en la issue.
   - **Cómo probar**: pasos manuales, tomados de la verificación final del plan.
   - **Criterios de aceptación**: lista con su estado (`- [x]` / `- [ ]`); los pendientes con el motivo.
   - **Tests**: resultado de `npm test` y de los builds.
   - Termina con la línea de atribución que corresponda a las PR.
3. Si ya existe una PR abierta para esa rama (`gh pr list --head <rama>`), no crees otra: actualiza su descripción con `gh pr edit`.
4. Etiqueta la PR con las etiquetas de la issue si existen (`gh pr edit --add-label`); no falles por ello.
5. Comprueba con `gh pr view <rama> --json url,isDraft,mergeable,statusCheckRollup` que está abierta, no es draft y se puede mergear; anota la URL.

**No mergees la PR**, ni a `development` ni a `main`, y no borres la rama: eso lo decide el usuario tras revisarla.

## 8. Limpiar los worktrees

Con la PR creada, retira los worktrees que ya no hacen falta: el de integración (`git worktree remove ../resttek-worktrees/<rama>`) y los de grupo que queden. La rama y los commits permanecen. Si algún worktree tiene cambios sin commitear o la retirada falla, no uses `--force`: déjalo e indícalo al usuario. Ejecuta `git worktree prune` al final.

## 9. Avisar en Slack

Avisa en el canal de Slack **#curso-cc5** con la herramienta `slack_post_message` del servidor MCP `slack` (`@modelcontextprotocol/server-slack`, configurado en `.mcp.json`). Esa herramienta necesita el ID del canal: búscalo antes por su nombre con `slack_list_channels`.

Mensaje (en español, breve):

```
:white_check_mark: Implementación terminada: <título del plan>
• PR lista para revisar: <URL de la PR>
• Rama: <rama> (<n> commits)
• Modo: <secuencial | paralelo con <n> subagentes: grupos>
• Tareas: <hechas>/<total>
• Criterios de aceptación verificados: <n>/<total>
• Tests: <resultado de npm test>
• Pendiente: <criterios sin verificar o «nada»>
```

Si la implementación se ha parado a medias, avisa igualmente indicando en qué tarea o grupo se ha parado y por qué (y sin PR, o con la rama sin empujar).

Si el servidor de Slack no está disponible, no está autorizado o el envío falla, **no bloquees la skill**: termina igualmente y di en tu respuesta que no se ha podido avisar y por qué (por ejemplo, «autoriza Slack con /mcp»).

## 10. Informar

Responde con un **resumen breve**:

- La URL de la PR (lista para revisar) y la rama, con la lista de commits (`git log --oneline development..<rama>`).
- El modo usado (secuencial o paralelo, con los grupos y subagentes) y los worktrees creados y retirados.
- Las tareas y los criterios de aceptación completados, y los que quedan pendientes con su motivo.
- El resultado de los tests y de los builds.
- Si se ha podido avisar en Slack.
- El siguiente paso que le toca al usuario: revisar la PR, probar a mano lo pendiente y mergearla.
