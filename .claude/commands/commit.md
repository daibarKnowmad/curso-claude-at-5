---
description: Crea un commit siguiendo la especificación Conventional Commits
argument-hint: "[pista opcional sobre el cambio o el scope]"
allowed-tools: Bash(git status:*), Bash(git diff:*), Bash(git log:*), Bash(git add:*), Bash(git commit:*)
---

Crea un commit de los cambios actuales siguiendo [Conventional Commits 1.0.0](https://www.conventionalcommits.org/es/v1.0.0/).

Indicaciones adicionales del usuario (pueden estar vacías): $ARGUMENTS

## Contexto

- Estado: !`git status --short`
- Cambios preparados (staged): !`git diff --cached --stat`
- Cambios sin preparar: !`git diff --stat`
- Últimos commits (para mantener el estilo): !`git log --oneline -10`

## Pasos

1. Si no hay nada en staging, revisa los cambios sin preparar y añade con `git add <ficheros>` solo los relacionados con el cambio. No uses `git add -A` ni `git add .`. No añadas ficheros con secretos (`.env`, credenciales), bases de datos (`*.db`) ni artefactos (`.angular/`, `dist/`, `node_modules/`).
2. Lee el diff preparado (`git diff --cached`) para entender qué cambia y por qué.
3. Si los cambios mezclan propósitos distintos (por ejemplo, un fix y una feature), no los juntes: propón dividirlos en varios commits y pregunta antes de seguir.
4. Redacta el mensaje con el formato de abajo y haz el commit con un heredoc para respetar los saltos de línea.
5. Muestra el resultado con `git log -1 --stat`.

Si el directorio no es un repositorio git, dilo y para: no ejecutes `git init` sin que el usuario lo pida.

## Formato del mensaje

```
<tipo>(<scope>)!: <descripción>

<cuerpo opcional>

<footers opcionales>
```

**Tipos permitidos:**

| Tipo | Cuándo usarlo |
| --- | --- |
| `feat` | Nueva funcionalidad |
| `fix` | Corrección de un bug |
| `docs` | Solo documentación |
| `style` | Formato, sin cambio de lógica |
| `refactor` | Cambio de código que no añade funcionalidad ni corrige bugs |
| `perf` | Mejora de rendimiento |
| `test` | Añadir o corregir tests |
| `build` | Dependencias, `package.json`, configuración de build |
| `ci` | Integración continua |
| `chore` | Mantenimiento que no toca `src` ni tests |
| `revert` | Revertir un commit anterior |

**Scope:** el paquete del monorepo afectado: `api`, `web-admin`, `web-empleados`, `web-clientes`, `web-shared`, `docs` o `scripts`. Si el cambio toca varios paquetes, usa el principal u omite el scope. Dentro de `api` puedes afinar con el dominio si ayuda (por ejemplo `api` y mencionar `order` en la descripción).

**Reglas:**

- Descripción en español, en imperativo y en minúscula ("añade", "corrige"), sin punto final y con un máximo de unos 72 caracteres en la primera línea.
- Cuerpo separado por una línea en blanco. Explica el qué y el porqué, no el cómo. Omítelo si la descripción basta.
- Cambio incompatible: añade `!` tras el tipo/scope **y** un footer `BREAKING CHANGE: <explicación>` (por ejemplo, cambios de contrato en endpoints de `/api/v1`).
- Footers con formato `Token: valor` (por ejemplo `Refs: #12`). Si las indicaciones del usuario mencionan una issue, referénciala.
- Termina el mensaje con el footer `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

**Ejemplos:**

```
feat(web-clientes): añade filtro por categoría en la carta
```

```
fix(api): impide crear pedidos con platos de otro restaurante

El servicio de pedidos no comprobaba que todos los platos pertenecieran
al restaurante del pedido.

Refs: #8
```

```
refactor(api)!: renombra el campo status de los pedidos a state

BREAKING CHANGE: los clientes deben leer `state` en lugar de `status`
en las respuestas de /api/v1/orders.
```

No hagas `git push`, no uses `--amend` y no uses `--no-verify` salvo que el usuario lo pida. Si falla un hook de pre-commit, corrige el problema y crea un commit nuevo.
