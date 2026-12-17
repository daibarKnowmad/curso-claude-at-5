# Gestión de mesas

## Metadatos

| Campo | Valor |
| --- | --- |
| Plan | `20261217-6-gestion-mesas` |
| Rama | `6-gestion-mesas` |
| Issue | [#6 Gestión de mesas](https://github.com/daibarKnowmad/curso-claude-at-5/issues/6) |
| Tipo | feature |
| Paquetes afectados | `api`, `web-admin`, `web-empleados`, `web-clientes` (y documentación en `docs/`) |
| Plan en la issue | https://github.com/daibarKnowmad/curso-claude-at-5/issues/6#issuecomment-7805187832 |
| Fecha | 2026-12-17 |
| Estado | Borrador |
| Estimación total | ~4 h de trabajo (~1 h 30 en paralelo con 5 subagentes) |

## Tarea

Añadir la gestión de mesas de un restaurante. El administrador hace el CRUD de mesas (id, número, descripción, capacidad y estado: `libre`, `ocupada`, `reservada`). Los empleados ven el estado de las mesas, lo cambian y ven el estado de los pedidos de las mesas ocupadas. El cliente, al elegir restaurante, indica el número de personas, ve las mesas libres con capacidad suficiente, elige una y al continuar la mesa pasa a `ocupada`; después va a la carta y envía su pedido a cocina y barra, que queda asociado a esa mesa.

## Contexto

**Estado actual.** No existe el concepto de mesa. Solo hay un `table_id TEXT` suelto en `orders` (`packages/api/src/config/database.ts:148-155`, documentado en `docs/dominio/modelo-datos.md:74` y `:193`), que `web-clientes` envía siempre a `null` (`packages/web-clientes/src/app/core/services/order.service.ts:20`) y que el seed rellena con `'5'` (`packages/api/src/scripts/seed.ts:190-192`).

**API (estilo por capas, como `ingredient`/`dish`).** Hay que seguir `CLAUDE.md` y `docs/arquitectura/arquitectura-api.md`:
- Modelo plano con tipo unión y función `normalizeX()`: ejemplo `models/ingredient.model.ts:1-27` y `models/order.model.ts:3-35`.
- Servicio con DTOs y `buildX()` privado que valida: `services/ingredient.service.ts:20-104`.
- Repositorio con interfaz + `Sqlite*` en el mismo fichero, alias SQL a camelCase, `save()` UPDATE-o-INSERT: `repositories/ingredient.repository.ts:15-72`.
- Controlador con `toJSON()` y `next(error)`: `controllers/ingredient.controller.ts`.
- Rutas con `Router({ mergeParams: true })` y composición repo → service → controller en el propio fichero: `routes/ingredient.routes.ts:8-20`. Montaje en `app.ts:19-27`. Rutas públicas sin autenticar: `routes/dish.public.routes.ts`.
- Errores en `errors/DomainErrors.ts`; el código HTTP lo decide `contexts/shared/infrastructure/http/errorHandler.ts:4-23` por el nombre de la clase (404 y 401 en listas; el resto, 400).
- El token JWT lleva `id`, `role` y `restaurantId` (`LoginUseCase.ts:40-44`). **Las rutas actuales no comprueban que el `restaurantId` de la URL sea el del empleado** (p. ej. `ingredient.routes.ts:15`); en las mesas sí se hará.
- Tests: mocks de repositorio en `repositories/mocks/` (`MockIngredientRepository.ts`), tests de servicio con vitest (`services/ingredient.service.test.ts`), tests de repositorio con SQLite en memoria (`repositories/ingredient.repository.test.ts`), Supertest disponible para HTTP.
- Las tablas nuevas se crean con `CREATE TABLE IF NOT EXISTS` en `runInitialMigrations()` (`database.ts:89-172`); crear una tabla nueva sí funciona sobre una base de datos ya existente.
- Las rutas de pedidos devuelven `tableId` sin nombre de mesa (`models/order.model.ts:18-27`, `repositories/order.repository.ts:58-141`).

**Frontends.**
- `web-admin` y `web-empleados`: feature-based con patrón Store (`features/<f>/{models,pages,services,store}`). Ejemplo a imitar en admin: `features/ingredients/*` (rutas `ingredients.routes.ts`, store `ingredient.store.ts:6-55`, enganche en `app.routes.ts:35-38`, tarjeta de acceso en `features/restaurants/pages/restaurant-dashboard/restaurant-dashboard.component.html:11-15`). En empleados: `OrderStore` con polling cada 30 s (`features/orders/store/order.store.ts:186-198`), rutas en `app.routes.ts:16-33` y navegación por roles en `core/layout/shell.component.ts:61-71` y `shell.component.html:62-81`.
- `web-clientes`: modelos y servicios en `core/`, los componentes llaman a los services directamente; único store local `CartStore` (`core/store/cart.store.ts`). Flujo actual: `restaurant-list.component.ts:29` enlaza a `/restaurants/:id` (carta) y `cart.component.ts:198-213` crea el pedido con `OrderService.createOrder` (`tableId: null`).
- Los frontends no tienen tests: se verifican con `npm run build -w @resttek/<paquete>` y prueba manual.

**Roles** (`CLAUDE.md`): admin, manager, camarero, cocinero, cliente. El JWT de un empleado trae su `restaurantId`; el de admin y cliente, `null`.

### Contrato HTTP (fijo; es lo único que comparten los grupos)

Ruta base `/api/v1`. Mesa (`Table`):

```json
{ "id": "uuid", "number": 5, "description": "Terraza, junto a la barra", "capacity": 4,
  "status": "libre", "restaurantId": "uuid", "createdAt": "ISO", "updatedAt": "ISO" }
```

`status` ∈ `libre | ocupada | reservada`. `number` y `capacity` son enteros ≥ 1; `number` es único por restaurante; `description` es opcional (cadena, puede ser vacía).

| Método y ruta | Roles | Descripción | Respuestas |
| --- | --- | --- | --- |
| `POST /restaurants/:restaurantId/tables` | admin | Crea mesa. Body `{ number, description?, capacity, status? }` (por defecto `libre`) | 201 `Table`; 400 validación; 409 número duplicado |
| `GET /restaurants/:restaurantId/tables` | admin, manager, camarero, cocinero (empleados: solo su restaurante) | Lista las mesas ordenadas por número | 200 `Table[]` |
| `GET /restaurants/:restaurantId/tables/:id` | ídem | Detalle | 200 `Table`; 404 |
| `PUT /restaurants/:restaurantId/tables/:id` | admin | Actualiza `{ number, description?, capacity, status }` | 200 `Table`; 400; 404; 409 |
| `DELETE /restaurants/:restaurantId/tables/:id` | admin | Elimina; no se puede si está `ocupada` | 204; 404; 409 |
| `PATCH /restaurants/:restaurantId/tables/:id/status` | admin, manager, camarero (empleados: solo su restaurante) | Cambia el estado. Body `{ status }` | 200 `Table`; 400; 404 |
| `GET /public/restaurants/:restaurantId/tables/available?people=N` | público | Mesas `libre` con `capacity >= N`, ordenadas por capacidad y número. Solo `{ id, number, description, capacity }` | 200; 400 si `people` no es entero ≥ 1 |
| `POST /restaurants/:restaurantId/tables/:id/occupy` | cliente | Body `{ people }`. Pasa la mesa a `ocupada` de forma atómica solo si está `libre` y `capacity >= people` | 200 `Table`; 400; 404; 409 si ya no está disponible |

Los pedidos (`GET /orders/active`, `/orders/mine`, `/orders/:id`) añaden `tableNumber: number | null` junto al `tableId` ya existente. `POST /orders` sigue aceptando `tableId` (ahora el `id` de una mesa).

## Alcance

### Incluido

- Tabla `tables`, modelo, repositorio, servicio, controlador y rutas de mesas en la API, con permisos por rol y restricción al restaurante del empleado.
- Ocupación atómica de mesa por el cliente y consulta pública de mesas disponibles por número de personas.
- `tableNumber` en los pedidos y datos de prueba del seed con mesas.
- `web-admin`: CRUD de mesas por restaurante.
- `web-empleados`: pantalla «Mesas» con estados editables y pedidos activos de las mesas ocupadas.
- `web-clientes`: paso previo de número de personas y elección de mesa antes de la carta; el pedido se envía con la mesa elegida.
- Actualización de `docs/` (modelo de datos, arquitectura de la API, glosario).

### Fuera de alcance

- Liberar la mesa automáticamente al entregar todo el pedido o al pagar (la libera un empleado a mano).
- Reservas con fecha y hora, y flujo de reserva por parte del cliente (`reservada` es solo un estado que fijan admin y empleados).
- Tiempo real (websockets): se usa polling, como en el resto de la app.
- Validar en `POST /orders` que `tableId` exista y esté ocupada (el flujo del cliente ya lo garantiza).
- Persistir la mesa elegida del cliente al recargar la página (se pierde y vuelve a elegir mesa).
- Cambios en `web-shared` y restricción de restaurante en las rutas existentes (ingredientes, platos…), que es un hallazgo aparte de seguridad.

## Estrategia de implementación

Paralela con subagentes, un worktree por grupo más uno de integración. Los cuatro grupos de aplicación y el de documentación tocan paquetes distintos y comparten solo el **contrato HTTP** de la sección Contexto, que no cambia durante la implementación; por eso van todos en la misma oleada. La integración final prueba el flujo completo contra la API real.

| Oleada | Grupo (aplicación) | Depende de | Tareas |
| --- | --- | --- | --- |
| 1 | api | — | T1–T12 |
| 1 | web-admin | contrato HTTP | T13–T17 |
| 1 | web-empleados | contrato HTTP | T18–T21 |
| 1 | web-clientes | contrato HTTP | T22–T26 |
| 1 | docs | contrato HTTP | T27–T29 |

Los grupos de una misma oleada son independientes y no tocan los mismos ficheros. Si algún grupo necesita cambiar el contrato, para y lo comunica al orquestador.

## Tareas

Cada tarea dura entre 5 y 10 minutos y se hace con TDD: primero el test (que falla), luego el código que lo hace pasar. Al terminarla, el proyecto compila, los tests están en verde y se hace un commit con el test y el código.

### Grupo: api

- [ ] **T1** — Modelo de mesa y normalización del estado.
  - Test: `normalizeTableStatus` acepta `libre`/`ocupada`/`reservada` (con espacios y mayúsculas) y lanza `InvalidTableStatusError` con otro valor o vacío. Fichero: `packages/api/src/models/table.model.test.ts`.
  - Código: crear `packages/api/src/models/table.model.ts` (interfaz `Table`, tipo `TableStatusType`, `normalizeTableStatus`) y añadir `InvalidTableStatusError` en `packages/api/src/errors/DomainErrors.ts`.
- [ ] **T2** — Errores de mesa y su código HTTP.
  - Test: `errorHandler` responde 404 para `TableNotFoundError`, 409 para `DuplicatedTableNumberError` y `TableNotAvailableError` y 400 para `InvalidTableNumberError`/`InvalidCapacityError`. Fichero: `packages/api/src/contexts/shared/infrastructure/http/errorHandler.test.ts` (nuevo; llama al handler con `req`/`res` simulados).
  - Código: añadir `TableNotFoundError`, `DuplicatedTableNumberError`, `TableNotAvailableError`, `InvalidTableNumberError`, `InvalidCapacityError` a `errors/DomainErrors.ts` y una lista `CONFLICT_ERRORS` (409) en `errorHandler.ts`; añadir `TableNotFoundError` a `NOT_FOUND_ERRORS`.
- [ ] **T3** — Tabla `tables` y repositorio básico (guardar, buscar por id, listar y borrar).
  - Test: con SQLite en memoria, `save` inserta, `save` de nuevo actualiza, `findById`, `findByRestaurantId` (ordenado por número) y `delete`. Fichero: `packages/api/src/repositories/table.repository.test.ts` (patrón de `ingredient.repository.test.ts`).
  - Código: `CREATE TABLE IF NOT EXISTS tables (id, number INTEGER, description TEXT, capacity INTEGER, status TEXT, restaurant_id, created_at, updated_at, FOREIGN KEY(restaurant_id) …, UNIQUE(restaurant_id, number))` en `config/database.ts`; crear `packages/api/src/repositories/table.repository.ts` con la interfaz `TableRepository` y `SqliteTableRepository`.
- [ ] **T4** — Consultas de disponibilidad y ocupación atómica en el repositorio.
  - Test: `findByRestaurantIdAndNumber`; `findAvailable(restaurantId, people)` devuelve solo mesas `libre` con capacidad suficiente, ordenadas por capacidad y número; `occupyIfAvailable(id, people)` devuelve `true` y deja `ocupada` si está libre y cabe, y `false` (sin cambios) si está ocupada, reservada o no cabe. Fichero: `repositories/table.repository.test.ts`.
  - Código: añadir esos métodos a `TableRepository`/`SqliteTableRepository` (el último con `UPDATE tables SET status='ocupada', updated_at=? WHERE id=? AND status='libre' AND capacity>=?` y comprobando `changes`).
- [ ] **T5** — Servicio: crear y actualizar mesas con validaciones.
  - Test: crea con estado `libre` por defecto; rechaza número no entero o < 1, capacidad no entera o < 1, estado inválido, `restaurantId` vacío; rechaza número duplicado en el mismo restaurante (y lo permite en otro); `update` conserva `restaurantId` y `createdAt`, lanza `TableNotFoundError` si no existe y permite conservar el propio número. Fichero: `packages/api/src/services/table.service.test.ts`.
  - Código: crear `packages/api/src/repositories/mocks/MockTableRepository.ts` y `packages/api/src/services/table.service.ts` (`TableService.create`, `update` y `buildTable` privado, DTOs `CreateTableDTO`/`UpdateTableDTO`).
- [ ] **T6** — Servicio: leer, listar, eliminar y cambiar estado.
  - Test: `findById`, `findByRestaurantId`, `delete` (404 si no existe; `TableNotAvailableError` si la mesa está `ocupada`) y `changeStatus` (normaliza el estado; error si es inválido o la mesa no existe). Fichero: `services/table.service.test.ts`.
  - Código: añadir `findById`, `findByRestaurantId`, `delete`, `changeStatus` a `services/table.service.ts`.
- [ ] **T7** — Servicio: mesas disponibles y ocupación por el cliente.
  - Test: `listAvailable(restaurantId, people)` valida `people` entero ≥ 1 y devuelve las mesas adecuadas; `occupy(restaurantId, id, people)` devuelve la mesa `ocupada`; lanza `TableNotFoundError` si no existe o es de otro restaurante y `TableNotAvailableError` si no está libre o no cabe; dos ocupaciones seguidas de la misma mesa: la segunda falla. Fichero: `services/table.service.test.ts`.
  - Código: añadir `listAvailable` y `occupy` a `services/table.service.ts`; reflejar en `MockTableRepository` la misma semántica atómica.
- [ ] **T8** — Controlador y rutas de administración, montadas en la app.
  - Test (Supertest, `NODE_ENV=test`, BD en memoria, JWT firmado con el secreto por defecto): admin crea (201), lista, obtiene, actualiza y elimina; un `cocinero` recibe 403 al crear; sin token, 401; cuerpo inválido, 400. Fichero: `packages/api/src/routes/table.routes.test.ts` (nuevo).
  - Código: crear `packages/api/src/controllers/table.controller.ts` (con `toJSON`) y `packages/api/src/routes/table.routes.ts` (`POST /`, `GET /`, `GET /:id`, `PUT /:id`, `DELETE /:id`, composición repo → service → controller); montar `/api/v1/restaurants/:restaurantId/tables` en `app.ts`.
- [ ] **T9** — Restricción al restaurante del empleado y cambio de estado.
  - Test: nuevo middleware `authorizeRestaurantScope`: admin pasa siempre; un empleado con otro `restaurantId` recibe 403; con el suyo pasa. Con Supertest: `PATCH /:id/status` lo permiten admin, manager y camarero de su restaurante (200), lo rechaza el cocinero (403) y un camarero de otro restaurante (403); `GET /` lo permite el cocinero de su restaurante y no el de otro. Ficheros: `packages/api/src/contexts/shared/infrastructure/http/middlewares.test.ts` (nuevo) y `routes/table.routes.test.ts`.
  - Código: añadir `authorizeRestaurantScope` a `contexts/shared/infrastructure/http/middlewares.ts`; usarlo en las rutas de lectura y `PATCH /:id/status` de `routes/table.routes.ts`; añadir `changeStatus` a `controllers/table.controller.ts`.
- [ ] **T10** — Rutas del cliente: mesas disponibles (público) y ocupar mesa.
  - Test (Supertest): `GET /api/v1/public/restaurants/:id/tables/available?people=3` sin token devuelve solo libres con capacidad ≥ 3 y solo `id, number, description, capacity`; `people=0` o ausente, 400; `POST …/tables/:id/occupy` con token de cliente devuelve 200 y la mesa `ocupada`; repetirlo, 409; con token de camarero, 403. Fichero: `routes/table.routes.test.ts`.
  - Código: crear `packages/api/src/routes/table.public.routes.ts` y montarlo en `app.ts`; añadir `getAvailable` y `occupy` a `controllers/table.controller.ts` y la ruta `POST /:id/occupy` (rol `cliente`) a `routes/table.routes.ts`.
- [ ] **T11** — Los pedidos devuelven el número de mesa.
  - Test: con SQLite en memoria, un pedido con `tableId` de una mesa existente devuelve `tableNumber` en `findById`, `findActiveByRestaurant` y `findByClientId`; sin mesa, `null`. Fichero: `packages/api/src/repositories/order.repository.test.ts` (nuevo).
  - Código: `tableNumber?: number | null` en `models/order.model.ts`; `LEFT JOIN tables t ON o.table_id = t.id` y `t.number AS table_number` en las tres consultas de `repositories/order.repository.ts` (`findById`, `findActiveByRestaurant`, `findByClientId`).
- [ ] **T12** — El seed crea mesas y las usa en el pedido de ejemplo.
  - Test: el seed corre con `NODE_ENV=test` (BD en memoria) sin errores. No hay test automático porque `seed.ts` se ejecuta al importarse (ver «Decisiones»); se verifica ejecutando `NODE_ENV=test npm run seed -w @resttek/api` y comprobando en la salida que se crean las mesas.
  - Código: en `packages/api/src/scripts/seed.ts` añadir `'tables'` a `TABLES_TO_CLEAR` antes de `'restaurants'`, crear mesas para `rest-1` (con una `ocupada`) y `rest-2`, y usar el `id` de una mesa ocupada como `table_id` del pedido de ejemplo en vez de `'5'`.

### Grupo: web-admin

- [ ] **T13** — Modelo y servicio HTTP de mesas.
  - Test: no hay tests en el paquete; se verifica con `npm run build -w @resttek/web-admin`.
  - Código: crear `packages/web-admin/src/app/features/tables/models/table.model.ts` (`Table`, `TableStatus`, `CreateTableDto`, `UpdateTableDto`) y `features/tables/services/table.service.ts` (`getAll`, `create`, `update`, `delete`; imitar `features/ingredients/services/ingredient.service.ts`).
- [ ] **T14** — Store de mesas.
  - Test: build del paquete.
  - Código: crear `features/tables/store/table.store.ts` con signals privadas (`tables`, `loading`, `error`), `loadByRestaurant`, `create`, `update`, `delete` (imitar `ingredient.store.ts`).
- [ ] **T15** — Página de listado de mesas.
  - Test: build y prueba manual (listado con número, descripción, capacidad y estado en `badge`; botón eliminar con confirmación y mensaje si la API devuelve 409).
  - Código: crear `features/tables/pages/table-list/table-list.component.{ts,html,css}` (imitar `ingredient-list`).
- [ ] **T16** — Formulario de alta y edición de mesas.
  - Test: build y prueba manual (campos número, descripción, capacidad y estado; errores de validación y de número duplicado visibles).
  - Código: crear `features/tables/pages/table-form/table-form.component.{ts,html,css}` (imitar `ingredient-form`).
- [ ] **T17** — Rutas y acceso desde el panel del restaurante.
  - Test: build y prueba manual (la tarjeta «Mesas» lleva al listado y `…/tables/new` y `…/tables/:id/edit` cargan).
  - Código: crear `features/tables/tables.routes.ts` (`TABLE_ROUTES`), añadir la ruta `tables` en `packages/web-admin/src/app/app.routes.ts` y la tarjeta «Mesas» en `features/restaurants/pages/restaurant-dashboard/restaurant-dashboard.component.html`.

### Grupo: web-empleados

- [ ] **T18** — Modelo y servicio de mesas; el pedido incluye el número de mesa.
  - Test: build del paquete (`npm run build -w @resttek/web-empleados`).
  - Código: crear `packages/web-empleados/src/app/features/tables/models/table.model.ts` y `features/tables/services/table.service.ts` (`getAll(restaurantId)`, `updateStatus(restaurantId, id, status)`); añadir `tableNumber?: number | null` a `features/orders/models/order.model.ts`.
- [ ] **T19** — Store de mesas con polling.
  - Test: build del paquete.
  - Código: crear `features/tables/store/table.store.ts` (signals `tables`/`loading`/`error`, `loadTables`, `updateStatus`, `startPolling`/`stopPolling` cada 30 s, igual que `OrderStore`).
- [ ] **T20** — Página «Mesas».
  - Test: build y prueba manual (tarjetas por mesa con estado y selector para cambiarlo; en las mesas ocupadas se listan los platos de sus pedidos activos con su estado, agrupando `OrderStore.orders()` por `tableId`).
  - Código: crear `features/tables/pages/mesas/mesas.component.{ts,html,css}` (arranca y para el polling de `TableStore` y `OrderStore` en `ngOnInit`/`ngOnDestroy`).
- [ ] **T21** — Ruta y navegación de «Mesas».
  - Test: build y prueba manual (camarero y manager ven el enlace; el cocinero también, solo lectura, según D1).
  - Código: ruta `mesas` en `packages/web-empleados/src/app/app.routes.ts`; `canSeeMesas` en `core/layout/shell.component.ts` y enlace con icono en `core/layout/shell.component.html`.

### Grupo: web-clientes

- [ ] **T22** — Modelo y servicio de mesas.
  - Test: build del paquete (`npm run build -w @resttek/web-clientes`).
  - Código: crear `packages/web-clientes/src/app/core/models/table.model.ts` y `core/services/table.service.ts` (`getAvailable(restaurantId, people)` y `occupy(restaurantId, tableId, people)`, con `API_URL`); añadir `tableNumber?: number | null` a `core/models/order.model.ts`.
- [ ] **T23** — `CartStore` guarda la mesa elegida.
  - Test: build y prueba manual en la UI de T25 (no hay tests; es un store local).
  - Código: en `core/store/cart.store.ts` añadir signal `table` (`{ id, number, restaurantId }`), `setTable()` y `clearTable()`; `addItem` y `clear` no deben conservar una mesa de otro restaurante.
- [ ] **T24** — Página de selección de mesa.
  - Test: build y prueba manual (campo «número de personas» ≥ 1; al cambiarlo se listan las mesas disponibles con número, descripción y capacidad; sin mesas, mensaje; botón «Continuar» deshabilitado hasta elegir una; si la API responde 409, aviso «la mesa ya no está disponible» y se recarga la lista).
  - Código: crear `features/tables/table-select.component.ts` (standalone; al continuar llama a `occupy`, guarda la mesa en `CartStore` y navega a `/restaurants/:id`).
- [ ] **T25** — Rutas y guard: la carta exige haber elegido mesa.
  - Test: build y prueba manual (entrar a un restaurante lleva primero a la selección de mesa; abrir directamente `/restaurants/:id` sin mesa redirige a ella).
  - Código: crear `core/guards/table-selected.guard.ts` (funcional); en `app.routes.ts` añadir `restaurants/:id/mesas` y aplicar el guard a `restaurants/:id`; en `features/restaurants/restaurant-list.component.ts:29` enlazar a `['/restaurants', restaurant.id, 'mesas']`.
- [ ] **T26** — El pedido se envía con la mesa y se muestra.
  - Test: build y prueba manual (el pedido creado lleva `tableId` de la mesa elegida; el detalle muestra «Mesa N»).
  - Código: `OrderService.createOrder` recibe `tableId` y lo envía (`core/services/order.service.ts`); `features/cart/cart.component.ts:198-213` lo toma de `CartStore.table()`; mostrar «Mesa N» (con `tableNumber`) en `features/orders/order-detail.component.ts` y en el carrito.

### Grupo: docs

- [ ] **T27** — Modelo de datos.
  - Test: revisión de coherencia con `packages/api/src/config/database.ts` y `models/table.model.ts` (no hay test automático); además lo comprobará el check de CI «Coherencia con la documentación».
  - Código: en `docs/dominio/modelo-datos.md` añadir la entidad `tables` (diagrama, columnas, estados, unicidad `(restaurant_id, number)`) y actualizar `orders.table_id` (ahora referencia lógica a `tables.id`).
- [ ] **T28** — Arquitectura de la API.
  - Test: revisión contra el contrato HTTP de este plan y las rutas reales.
  - Código: en `docs/arquitectura/arquitectura-api.md` documentar el dominio `table` (capas por capas), el nuevo `normalizeTableStatus`, los endpoints con sus roles, el middleware `authorizeRestaurantScope` y los errores 404/409.
- [ ] **T29** — Glosario y arquitectura de frontends.
  - Test: revisión de términos con los usados en el código.
  - Código: en `docs/dominio/glosario.md` añadir «Mesa» y sus estados (`libre`, `ocupada`, `reservada`); en `docs/arquitectura/arquitectura-frontend.md` anotar la feature `tables` de admin y empleados y el paso de selección de mesa en clientes.

### Verificación final (integración)

- [ ] **T30** — Ejecutar `npm test` desde la raíz y comprobar que todo pasa.
- [ ] **T31** — Compilar los tres frontends: `npm run build -w @resttek/web-admin`, `-w @resttek/web-empleados` y `-w @resttek/web-clientes`.
- [ ] **T32** — Probar a mano el flujo completo (API en :3000 con `npm run seed` previo, y los tres frontends): 1) admin crea, edita y borra mesas de un restaurante; 2) un cliente elige restaurante, indica personas, ve solo mesas libres con capacidad suficiente, elige una y continúa; la mesa aparece `ocupada` en empleados; 3) el cliente envía el pedido y el camarero lo ve en «Mesas» y en cocina/barra con su número de mesa; 4) el camarero libera la mesa; 5) dos clientes compitiendo por la misma mesa: el segundo recibe el aviso.
- [ ] **T33** — Repasar que `docs/` coincide con lo implementado (contrato, roles, estados) antes de abrir la PR.

## Criterios de aceptación

- [ ] **CA1** — Dado un admin, cuando crea una mesa con número, descripción, capacidad y estado, entonces se guarda con un `id` y aparece en el listado del restaurante; puede editarla y eliminarla.
- [ ] **CA2** — Dado un restaurante con la mesa 5, cuando se intenta crear o renombrar otra mesa al número 5 del mismo restaurante, entonces la API responde 409; en otro restaurante sí se permite.
- [ ] **CA3** — Dado un número o una capacidad no entera o menor que 1, o un estado distinto de `libre`/`ocupada`/`reservada`, cuando se guarda la mesa, entonces la API responde 400 con un mensaje claro.
- [ ] **CA4** — Dada una mesa `ocupada`, cuando el admin intenta eliminarla, entonces la API responde 409 y la mesa se conserva.
- [ ] **CA5** — Dado un cliente que indica N personas, cuando consulta las mesas disponibles, entonces solo ve mesas `libre` con capacidad ≥ N del restaurante elegido, sin datos internos; con N inválido recibe 400.
- [ ] **CA6** — Dado un cliente que elige una mesa disponible y pulsa continuar, cuando la ocupación tiene éxito, entonces la mesa pasa a `ocupada` y el cliente llega a la carta.
- [ ] **CA7** — Dadas dos peticiones simultáneas para ocupar la misma mesa libre, cuando se procesan, entonces solo una tiene éxito y la otra recibe 409 y un aviso en la UI.
- [ ] **CA8** — Dado un cliente sin mesa elegida, cuando abre la carta de un restaurante, entonces se le redirige a la selección de mesa.
- [ ] **CA9** — Dado un cliente con mesa elegida, cuando envía su pedido, entonces el pedido queda asociado a la mesa (`tableId`) y los pedidos muestran su `tableNumber` (cliente y empleados).
- [ ] **CA10** — Dado un empleado (camarero, manager o cocinero) de un restaurante, cuando abre «Mesas», entonces ve las mesas de su restaurante con su estado; camarero y manager pueden cambiarlo, el cocinero no (D1, resuelta).
- [ ] **CA11** — Dado un empleado, cuando consulta o modifica mesas de otro restaurante, entonces la API responde 403.
- [ ] **CA12** — Dada una mesa ocupada con pedidos activos, cuando un empleado ve «Mesas», entonces ve los platos de esa mesa con su estado actual (refresco por polling).
- [ ] **CA13** — Dados un cliente en endpoints de administración, o un usuario sin token, cuando los llama, entonces recibe 403 o 401 respectivamente.
- [ ] **CA14** — Los tests nuevos y los existentes pasan (`npm test`) y los tres frontends compilan.
- [ ] **CA15** — `docs/` describe las mesas (modelo, endpoints, roles, estados) de forma coherente con el código.

## Dudas y decisiones

### Dudas para el usuario

Hay que resolverlas antes de empezar a implementar.

- [x] **D1** — ¿El cocinero puede cambiar el estado de las mesas o solo verlas? La issue dice «los empleados pueden ver los estados de las mesas y cambiarlos».
  - Opciones: A) todos los empleados (incluido cocinero) las ven y las cambian / B) las ven todos, las cambian camarero y manager.
  - Recomendación: B. El cocinero trabaja en cocina y no atiende sala; es lo que reflejan este plan y el contrato. Si se elige A, solo cambia el rol en `PATCH /:id/status` y la pantalla de empleados.
  - Respuesta: B. Las ven todos los empleados; solo camarero y manager (y admin) las cambian. El plan ya lo recoge, sin cambios en tareas.
- [x] **D2** — ¿Quién libera la mesa cuando los clientes se van?
  - Opciones: A) un empleado la libera a mano desde «Mesas» / B) se libera sola cuando todos los platos del pedido están `entregado`.
  - Recomendación: A. B no cubre pedidos adicionales ni el pago, y la issue no lo pide.
  - Respuesta: A. La libera un empleado a mano desde «Mesas». El plan ya lo recoge (liberación automática fuera de alcance).

### Decisiones tomadas por el agente

Decisiones que el agente ha tomado por su cuenta; el usuario puede revertirlas.

- **DA1** — Una sola oleada con los cuatro grupos de aplicación y el de docs en paralelo, apoyados en un contrato HTTP fijo. Motivo: los frontends no tienen tests y solo necesitan el contrato; ahorra tiempo. Alternativa descartada: API primero y frontends después.
- **DA2** — Tabla nueva `tables` (no `restaurant_tables`) y `orders.table_id` sin clave foránea. Motivo: SQLite no permite añadir una FK a una columna existente sin migrar, y las bases ya creadas no se migran (`docs/dominio/modelo-datos.md:239`). Alternativa descartada: reconstruir `orders` con FK.
- **DA3** — La ocupación es un `UPDATE … WHERE status='libre' AND capacity>=?` atómico y devuelve 409 si no se aplica. Motivo: evita que dos clientes tomen la misma mesa. Alternativa descartada: leer y luego escribir.
- **DA4** — Se añade el middleware `authorizeRestaurantScope` para que los empleados solo accedan a las mesas de su restaurante. Motivo: el token ya trae `restaurantId` y las rutas existentes no lo comprueban (hallazgo de seguridad); aquí no lo repetimos. Alternativa descartada: copiar el patrón actual sin comprobación.
- **DA5** — La consulta de mesas disponibles es pública y solo expone `id`, `number`, `description` y `capacity`, igual que las rutas públicas de restaurantes y platos. Alternativa descartada: exigir token de cliente.
- **DA6** — No se valida el `tableId` en `POST /orders`. Motivo: mantener el alcance y los tests existentes de `OrderService` sin cambios; el flujo del cliente ya lo garantiza. Alternativa descartada: inyectar `TableRepository` en `OrderService`.
- **DA7** — Los códigos 409 (conflicto) son nuevos en el `errorHandler`; hasta ahora todos los errores de dominio sin lista devolvían 400. Motivo: distinguir «ya no está disponible» de «datos inválidos».
- **DA8** — Se elimina la mesa solo si no está `ocupada` (409 en caso contrario). Alternativa descartada: permitir borrar siempre y dejar pedidos huérfanos.
- **DA9** — La mesa elegida por el cliente vive solo en `CartStore` (memoria); recargar la página obliga a elegir de nuevo. Motivo: simplicidad. Consecuencia: la mesa anterior queda `ocupada` hasta que un empleado la libere (D2).
- **DA10** — Los frontends no tienen tests: cada tarea se verifica con `npm run build -w @resttek/<paquete>` y prueba manual (T32).
- **DA11** — T12 (seed) no tiene test automático porque `seed.ts` ejecuta `seed()` al importarse, y refactorizarlo es otro trabajo (issue #5). Se verifica ejecutándolo con `NODE_ENV=test`.
