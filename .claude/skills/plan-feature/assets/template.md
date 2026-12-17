# {{TITULO}}

## Metadatos

| Campo | Valor |
| --- | --- |
| Plan | `{{NOMBRE_PLAN}}` |
| Rama | `{{RAMA}}` |
| Issue | {{ISSUE}} |
| Tipo | {{TIPO}} |
| Paquetes afectados | {{PAQUETES}} |
| Plan en la issue | {{URL del comentario, tras publicarlo}} |
| Fecha | {{FECHA}} |
| Estado | Borrador |
| Estimación total | {{ESTIMACION}} |

## Tarea

{{Qué hay que hacer y por qué, en 2-4 frases. Para un bug: comportamiento actual, comportamiento esperado y cómo reproducirlo.}}

## Contexto

{{Lo que hace falta saber del código para implementarlo: ficheros y capas implicados, patrones existentes que hay que seguir, entidades y roles afectados, documentación relevante de `docs/`. Cita rutas concretas (`ruta/fichero.ts:línea`). Para un bug: causa raíz encontrada o hipótesis.}}

## Alcance

### Incluido

- {{Lo que sí entra en este plan}}

### Fuera de alcance

- {{Lo que no se va a hacer aquí, aunque esté relacionado}}

## Estrategia de implementación

{{Una sola aplicación: «Secuencial, un único worktree». Varias aplicaciones: «Paralela con subagentes, un worktree por grupo más uno de integración», con la tabla de oleadas y grupos.}}

| Oleada | Grupo (aplicación) | Depende de | Tareas |
| --- | --- | --- | --- |
| 1 | {{api}} | — | T1–T4 |
| 2 | {{web-admin}} | {{api}} | T5–T7 |
| 2 | {{web-empleados}} | {{api}} | T8–T10 |

Los grupos de una misma oleada son independientes y no tocan los mismos ficheros.

## Tareas

Cada tarea dura entre 5 y 10 minutos y se hace con TDD: primero el test (que falla), luego el código que lo hace pasar. Al terminarla, el proyecto compila, los tests están en verde y se hace un commit con el test y el código.

### Grupo: {{paquete, p. ej. api}}

- [ ] **T1** — {{Acción concreta}}.
  - Test: {{qué comprueba}}. Fichero: `{{ruta}}.test.ts`.
  - Código: `{{ruta}}`.
- [ ] **T2** — {{…}}

### Grupo: {{otro paquete; solo si el plan afecta a varias aplicaciones}}

- [ ] **T3** — {{…}}

### Verificación final (integración)

- [ ] **TN** — Ejecutar `npm test` y comprobar que todo pasa.
- [ ] **TN+1** — Probar a mano el flujo completo: {{pasos}}.

## Criterios de aceptación

- [ ] **CA1** — {{Comportamiento observable y verificable, p. ej. «Dado…, cuando…, entonces…»}}
- [ ] **CA2** — {{…}}
- [ ] **CA3** — Los tests nuevos y los existentes pasan (`npm test`).

## Dudas y decisiones

### Dudas para el usuario

Hay que resolverlas antes de empezar a implementar.

- [ ] **D1** — {{Pregunta}}
  - Opciones: {{A / B}}
  - Recomendación: {{opción y motivo}}
  - Respuesta: _pendiente_

### Decisiones tomadas por el agente

Decisiones que el agente ha tomado por su cuenta; el usuario puede revertirlas.

- **DA1** — {{Decisión}}. Motivo: {{por qué}}. Alternativa descartada: {{cuál}}.
