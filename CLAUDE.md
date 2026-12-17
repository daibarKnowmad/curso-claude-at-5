# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Qué es

Resttek: plataforma de gestión de restaurantes. Monorepo con **npm workspaces** (`packages/*`): una API Express 5 + TypeScript + SQLite y cuatro paquetes Angular 21 (`web-admin` :4200, `web-empleados` :4201, `web-clientes` :4202 y la librería `web-shared`). La documentación detallada está en `docs/` (arquitectura y dominio, en español); el código, los comentarios y los mensajes de usuario también van en español.

## Comandos

Todo se ejecuta desde la raíz:

```bash
npm install                # un solo install para todos los workspaces
npm run seed               # BORRA todos los datos y crea los de prueba; la contraseña de cada usuario es su email (ej. admin@resttek.com)
npm run dev:api            # API en :3000 (tsx watch); healthcheck: GET /health
npm run dev:admin | dev:empleados | dev:clientes   # frontends, con proxy /api -> :3000
npm test                   # solo corre los tests de la API (vitest)
```

Un test concreto (desde `packages/api`):

```bash
npx vitest run src/services/order.service.test.ts
npx vitest run -t "nombre del test"
npm run test:watch
```

No hay linter ni tests configurados para los frontends. Build de un frontend: `npm run build -w @resttek/web-admin` (idem para los otros).

## Arquitectura de la API (`packages/api`)

Conviven **dos estilos**; identifica cuál aplica antes de tocar código:

- **Hexagonal + DDD** solo en `src/contexts/employee` (domain / application / infrastructure). `Employee` es la única entidad de dominio real (constructor privado + `create()`); los casos de uso son clases con `execute()`; interfaces con prefijo `I` (`IEmployeeRepository`). `contexts/shared` contiene el VO `Email`, los middlewares (`authenticate`, `authorize`) y el `errorHandler`.
- **Por capas** para `restaurant`, `dish`, `ingredient`, `order`: carpetas transversales `models/ routes/ controllers/ services/ repositories/`, un fichero por dominio. Aquí las entidades son `interface` planas; la validación vive en los servicios y en funciones `normalizeX()` de los modelos. La interfaz del repositorio va sin prefijo `I` y en el mismo fichero que su implementación `Sqlite*`.

Convenciones que cruzan varios ficheros:

- La **composición de dependencias se hace en el fichero de rutas** (se instancian repo → service → controller). En `employee` se extrae a `infrastructure/http/dependencies.ts`.
- Routers bajo prefijos con parámetros (`/restaurants/:restaurantId/...`) requieren `Router({ mergeParams: true })`. El montaje de todos los routers está en `src/app.ts`; todo cuelga de `/api/v1` salvo `/health`.
- Imports con alias de `tsconfig` (`@employee/*`, `@shared/*`, `@services/*`, `@repositories/*`, `@models/*`, `@errors/*`, `@config/*`...) y extensión `.js` obligatoria (`module: nodenext`, ESM). Opciones estrictas: `noUncheckedIndexedAccess` y `exactOptionalPropertyTypes`.
- Errores de dominio en `src/errors/` (`AppError`, `DomainErrors`), traducidos a HTTP por `errorHandler`.
- SQLite: las tablas se crean al iniciar (`config/database.ts`); el fichero es `packages/api/resttek.db`. Con `NODE_ENV=test` usa `:memory:`. El mapeo `snake_case` -> `camelCase` se hace con alias en el SQL. Los repositorios implementan `save()` como UPDATE-o-INSERT.
- Los tests unitarios usan mocks de repositorio (`repositories/mocks/`, `employee/application/mocks/`); los de repositorio usan SQLite en memoria; Supertest está disponible para HTTP.
- Los permisos se controlan con `authenticate` + `authorize([...roles])` en las rutas. Roles: admin, manager, camarero, cocinero, cliente. `GET /restaurants` devuelve todos solo al admin; al resto, únicamente su `restaurantId`.

## Arquitectura de los frontends

Angular 21 con standalone components, **signals** y **zoneless** (sin `zone.js`), guards/interceptors funcionales, lucide-angular para iconos y RxJS solo para HTTP.

- `web-admin` y `web-empleados`: feature-based (`features/<f>/{models,pages,services,store}`). Patrón **Store**: servicio `providedIn: 'root'` con signals privadas expuestas con `asReadonly()` (`loading`/`error`/datos), que convierte el service con `firstValueFrom`; los componentes hablan solo con el store. `OrderStore` de empleados hace polling cada 30 s (no hay websockets).
- `web-clientes` es distinta: modelos y servicios centralizados en `core/`, los componentes consumen los services directamente y hacen polling con `setInterval` (5-10 s). El único store real es `CartStore` (local, sin HTTP).
- `@resttek/web-shared` (`main: src/index.ts`, sin compilar) aporta `API_URL` (InjectionToken), `AuthService/AuthStore/authGuard`, `auth.interceptor` (Bearer), `error.interceptor` (401 -> login) y los componentes de login/registro. **Los cambios en `web-shared` requieren reiniciar el dev server del frontend.**
- `web-shared/src/lib/styles/base.css` **no se importa** en ningún sitio: cada app tiene su propia copia duplicada en `src/styles.css`, que es la que carga Angular. Un cambio de estilos global hay que replicarlo en cada app.

## Flujo de trabajo con Claude Code

- `/plan-feature <issue o descripción>` genera un plan en `plans/<yyyyMMdd>-<issue>-<descripcion>.md` (rama: el mismo nombre sin la fecha). Cada tarea lleva su test y su código.
- `/implement-plan <plan>` lo implementa en esa rama, sacada de `development`, con TDD estricto y un commit por tarea.
- `/commit` hace commits con Conventional Commits y pide confirmación del mensaje, salvo cuando lo usa `implement-plan`.
- Las dos skills avisan al terminar en el canal de Slack #curso-cc5.
- MCP en `.mcp.json`: `context7` (documentación de librerías), `slack` y `playwright`. Las claves se leen de las variables de entorno `CONTEXT7_API_KEY`, `SLACK_BOT_TOKEN` y `SLACK_TEAM_ID`; nunca se escriben en el repo.
- Hooks en `.claude/settings.json` (scripts en `.claude/hooks/`):
  - Se bloquea leer ficheros `.env*`, salvo `.env.example`. También bloquea comandos que solo los mencionan.
  - `npm run seed` pide confirmación.
  - La salida de `npm test` / `vitest run` llega filtrada: solo errores y resumen.

## Otros

- `scripts/seed-issues.sh` crea issues de GitHub desde `scripts/issues.json` (requiere `gh` y `jq`); ver `scripts/README.md`.
- Ramas: `main` es la principal; las ramas de los planes salen de `development` y se mergean en ella.
