# {{TITULO}}

## Metadatos

| Campo | Valor |
| --- | --- |
| Plan | `{{NOMBRE_PLAN}}` |
| Rama | `{{RAMA}}` |
| Issue | {{ISSUE}} |
| Tipo | {{TIPO}} |
| Paquetes afectados | {{PAQUETES}} |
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

## Tareas

Cada tarea dura entre 5 y 10 minutos y se hace con TDD: primero el test (que falla), luego el código que lo hace pasar. Al terminarla, el proyecto compila, los tests están en verde y se hace un commit con el test, el código y este plan.

### Fase 1: {{nombre de la fase}}

- [ ] **T1** — {{Acción concreta}}.
  - Test: {{qué comprueba}}. Fichero: `{{ruta}}.test.ts`.
  - Código: `{{ruta}}`.
- [ ] **T2** — {{…}}

### Fase 2: {{nombre de la fase}}

- [ ] **T3** — {{…}}

### Verificación final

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
