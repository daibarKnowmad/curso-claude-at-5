# Auditoría OWASP Top 10:2025 — `packages/api`

| Campo | Valor |
| --- | --- |
| Alcance | `packages/api/src` (sin tests) y dependencias (`npm audit`) |
| Fecha | 2026-12-17 |
| Método | Revisión estática de código, de solo lectura, hecha por dos agentes en paralelo (A01–A05 y A06–A10). Los hallazgos principales se han verificado a mano en el código. No se ha ejecutado la API ni se ha explotado nada. |
| Resultado | **20 hallazgos**: 2 críticos, 6 altos, 8 medios y 4 bajos |

## Resumen

| # | Severidad | Categoría | Hallazgo |
| --- | --- | --- | --- |
| 1 | Crítica | A04 · A07 | Secreto JWT fijado en el código y usado siempre (nada carga `dotenv`) |
| 2 | Crítica | A01 · A06 | Pedidos: cualquier usuario autenticado lee y cambia pedidos de cualquier restaurante |
| 3 | Alta | A06 · A10 | `quantity` sin límite en `POST /orders`: el proceso se cae por falta de memoria |
| 4 | Alta | A01 | Platos: un manager crea, edita y borra platos de otros restaurantes |
| 5 | Alta | A06 · A08 | Pedidos con platos de otro restaurante o no disponibles |
| 6 | Alta | A10 | Escrituras sin transacción: pedidos parciales y recetas borradas |
| 7 | Alta | A07 | Sin rate limiting: fuerza bruta en el login y registros masivos |
| 8 | Alta | A03 | Dependencias con vulnerabilidades conocidas (`body-parser`, `qs`, `sqlite3`…) |
| 9 | Media | A07 | Enumeración de usuarios en el login y en el registro |
| 10 | Media | A01 | Datos personales de los propietarios expuestos sin autenticación |
| 11 | Media | A01 | Ingredientes: lectura del inventario de otros restaurantes |
| 12 | Media | A02 · A10 | `OrderController` devuelve mensajes internos (SQLite, TypeError) |
| 13 | Media | A07 · A04 | Tokens de 8 h sin revocación; el rol se toma del token sin comprobarlo |
| 14 | Media | A07 | Sin política de contraseñas |
| 15 | Media | A09 | Sin registro de eventos de seguridad ni auditoría |
| 16 | Media | A08 | El precio no se guarda en el pedido: los importes históricos cambian |
| 17 | Baja | A02 | CORS abierto, sin `helmet` y con `X-Powered-By` |
| 18 | Baja | A08 | Validación de tipos débil en precio, stock, cantidad y `available` |
| 19 | Baja | A10 | Un JSON malformado o un tipo inesperado devuelve 500 en vez de 400 |
| 20 | Baja | A05 | `logoUrl` acepta `javascript:` (defensa en profundidad) |

---

## Hallazgos

### 1. Secreto JWT fijado en el código y usado siempre — **Crítica**

**Categoría:** A04 Fallos criptográficos · A07 Fallos de autenticación

**Dónde:**
- `src/contexts/shared/infrastructure/http/middlewares.ts:4`
- `src/contexts/employee/infrastructure/BcryptAuthService.ts:5`

```ts
const JWT_SECRET = process.env.JWT_SECRET || 'super-secret-resttek-key'
```

`dotenv` aparece en `package.json:14`, pero no se importa en ningún sitio, y el script `dev` no usa `--env-file`. Por tanto, salvo que `JWT_SECRET` esté exportada en la shell, **siempre se usa la clave del código**.

El fallo es grave porque `authorize` confía en el `role` y en el `restaurantId` del token sin consultar la base de datos.

**Explotación:**
1. El atacante firma `{"id":"x","role":"admin","restaurantId":null}` con HS256 y la clave `super-secret-resttek-key`.
2. Envía `POST /api/v1/employees` con `Authorization: Bearer <token>` y el cuerpo `{"firstName":"a","lastName":"b","email":"evil@x.com","password":"p","role":"admin"}`.
3. Queda creado un admin persistente y el atacante tiene el control total.

**Corrección:**
- Un único módulo `@config` lee `JWT_SECRET`, **sin valor por defecto**, y aborta el arranque si falta o tiene menos de 32 bytes aleatorios.
- Cargar `.env` con `import 'dotenv/config'` en `server.ts` o con `--env-file`.
- Eliminar la definición duplicada del secreto.
- En `jwt.verify`, fijar `algorithms: ['HS256']`, `issuer` y `audience`.

### 2. Pedidos sin autorización ni control del restaurante (IDOR) — **Crítica**

**Categoría:** A01 Control de acceso roto · A06 Diseño inseguro

**Dónde:**
- `src/routes/order.routes.ts:15-18`: solo usan `authenticate`, sin `authorize`.
- `src/controllers/order.controller.ts:30-36`: el `restaurantId` sale de la query.
- `src/services/order.service.ts:53-84`: no compara con `req.user.restaurantId` ni con `clientId`.
- No hay máquina de estados: `item.status = normalizedStatus` acepta cualquier transición.

```ts
router.get('/active', authenticate, ...)
router.get('/:id', authenticate, ...)
router.patch('/:orderId/items/:itemId/status', authenticate, ...)
```

**Explotación:** basta una cuenta de cliente autorregistrada.
1. `POST /api/v1/auth/register` devuelve un token de cliente.
2. `GET /api/v1/public/restaurants` devuelve los IDs de los restaurantes.
3. `GET /api/v1/orders/active?restaurantId=<id>` devuelve todos los pedidos activos con los IDs de sus ítems.
4. `PATCH /api/v1/orders/<orderId>/items/<itemId>/status` con `{"status":"entregado"}` hace desaparecer los pedidos de la cocina. También funciona al revés: un pedido `entregado` puede volver a `pendiente`.
5. `GET /api/v1/orders/<id>` permite leer el pedido de otro cliente.

**Corrección:**
- En `/active` y en el `PATCH`, añadir `authorize(['admin','manager','camarero','cocinero'])`.
- En el servicio, exigir `order.restaurantId === user.restaurantId` (salvo para el admin).
- En `GET /:id`, permitir el acceso solo al cliente propietario (`order.clientId === user.id`) o al personal del restaurante.
- Definir las transiciones válidas (`pendiente → preparando → listo → entregado`) y qué rol puede hacer cada una.

### 3. `quantity` sin límite en `POST /orders`: caída por falta de memoria — **Alta**

**Categoría:** A06 Diseño inseguro · A10 Condiciones excepcionales

**Dónde:** `src/services/order.service.ts:27-37`

```ts
for (const item of request.items) {
    for (let i = 0; i < item.quantity; i++) { items.push({ id: randomUUID(), ... }) }
}
```

No se valida el tipo, el rango ni el número de líneas.

**Explotación:**
- Un cliente envía `POST /api/v1/orders` con `{"restaurantId":"<id>","items":[{"dishId":"<id>","quantity":100000000}]}`. Se crean 10⁸ objetos y el event loop se bloquea o el proceso se queda sin memoria.
- Con valores menores, el ataque llena la base de datos: cada unidad es un `INSERT` en `order.repository.ts:50-55`.
- Con `quantity: 0`, `-1` o `"abc"`, o con `items: []`, se crean pedidos vacíos.

**Corrección:**
- Validar que `items` es un array no vacío y limitar su longitud.
- Exigir que `quantity` sea `Number.isInteger` y esté entre 1 y N (por ejemplo, 50).
- Limitar la longitud de `notes`.
- Guardar una fila por línea con su `quantity`, en lugar de una fila por unidad.

### 4. Platos: un manager actúa sobre otros restaurantes (IDOR) — **Alta**

**Categoría:** A01 Control de acceso roto

**Dónde:**
- `src/routes/dish.routes.ts:14-18`
- `src/controllers/dish.controller.ts:17`, `:28`, `:37`, `:49` y `:65`
- `src/services/dish.service.ts:48-78`: busca por `id` sin cruzarlo con `:restaurantId` ni con `req.user.restaurantId`.

**Explotación:** el manager del restaurante A puede:
- Borrar un plato de B con `DELETE /api/v1/restaurants/A/dishes/<idDeB>`. Los IDs salen de `GET /api/v1/public/restaurants/B/dishes`.
- Crear platos en B con `POST /api/v1/restaurants/B/dishes`.
- Cambiar los precios de B con un `PUT` y `"price":0.01`.

Además, `ingredients[].ingredientId` puede apuntar a ingredientes de otro restaurante.

**Corrección:**
- Crear un middleware `belongsToRestaurant` que exija `req.params.restaurantId === req.user.restaurantId` (salvo para el admin).
- Comprobar `dish.restaurantId === req.params.restaurantId` en `getById`, `update` y `delete`.
- Validar que los ingredientes pertenecen al mismo restaurante.

### 5. Pedidos con platos de otro restaurante o no disponibles — **Alta**

**Categoría:** A06 Diseño inseguro · A08 Integridad de datos

**Dónde:**
- `src/controllers/order.controller.ts:9` pasa `restaurantId`, `tableId` e `items` del body tal cual.
- `src/services/order.service.ts:21-46` no comprueba que el plato exista, que pertenezca a `restaurantId` ni que esté `available`. Tampoco valida `tableId`.

**Explotación:** `POST /api/v1/orders` con `{"restaurantId":"<A>","items":[{"dishId":"<platoDeB o retirado>","quantity":1}]}`. La cocina de A recibe platos que no son suyos o que están fuera de carta.

**Corrección:** cargar los platos en el servicio y rechazar el pedido salvo que se cumpla `dish.restaurantId === restaurantId && dish.available`.

### 6. Escrituras sin transacción: estado inconsistente — **Alta**

**Categoría:** A10 Condiciones excepcionales

**Dónde:**
- `src/repositories/order.repository.ts:44-56` inserta el pedido y después cada ítem por separado. La base de datos tiene `foreign_keys = ON` (`config/database.ts:31`). Si un `dishId` no existe, el pedido queda **creado a medias**.
- `src/repositories/dish.repository.ts:56-78` hace un `UPDATE` del plato, después un `DELETE` de `dish_ingredients` y después los `INSERT` uno a uno. Si un `ingredientId` no existe, la petición devuelve 500, pero el plato ya está modificado y **su receta borrada**.

**Explotación:** un `PUT /api/v1/restaurants/<r>/dishes/<d>` con `"ingredients":[{"ingredientId":"noexiste","quantity":1}]` hace que el plato pierda la receta.

**Corrección:**
- Añadir un helper `transaction()` en `Database` (`BEGIN`/`COMMIT`/`ROLLBACK`) y usarlo en estas escrituras.
- Validar las referencias antes de escribir.

### 7. Sin rate limiting en ningún endpoint — **Alta**

**Categoría:** A07 Fallos de autenticación · A06 Diseño inseguro

**Dónde:** `src/app.ts:16-17`, que solo registra `cors()` y `express.json()`. `express-rate-limit` está en `node_modules` (como dependencia transitiva), pero no se usa.

**Explotación:**
- Fuerza bruta o credential stuffing en `POST /api/v1/auth/login`. Las contraseñas del seed coinciden con el email.
- Creación masiva de cuentas con `POST /auth/register`.
- Spam de pedidos, que agrava el hallazgo 3.

**Corrección:**
- Limitar por IP y por cuenta en `/auth/*`, con backoff o bloqueo temporal.
- Poner un límite general en `POST /orders`.

### 8. Dependencias con vulnerabilidades conocidas — **Alta**

**Categoría:** A03 Fallos en la cadena de suministro

`npm audit` devuelve 26 avisos: 5 críticos, 11 altos, 7 moderados y 3 bajos.

| Paquete | Origen | Problema | Impacto |
| --- | --- | --- | --- |
| `body-parser` 2.2.2 | express 5.2.1 | DoS con cuerpos comprimidos (GHSA-27r3-jxmh-p828) | **Alto**: cualquier endpoint JSON, sin autenticación |
| `qs` | express | Varios DoS | Moderado |
| `proxy-addr` | express | Crítico según npm | Solo con `trust proxy`, que no está configurado |
| `sqlite3` 5.1.7 | directa | Arrastra `tar`, `node-gyp`, `cacache`… | Solo afecta a la instalación o la compilación |
| `vitest` 3.x, `vite`, `tinypool`, `esbuild` | desarrollo | Prototype pollution o RCE en las herramientas | Bajo en producción |

**Corrección:**
- Ejecutar `npm audit fix`.
- Actualizar express para que traiga `body-parser` ≥ 2.4.0.
- Migrar a `sqlite3@6` y `vitest@>=4.1.12`.
- Añadir `npm audit --omit=dev` al CI.

### 9. Enumeración de usuarios en el login y el registro — **Media**

**Categoría:** A07 Fallos de autenticación

**Dónde:**
- **Login** (`src/contexts/employee/application/LoginUseCase.ts:29-38`). Si el email no existe, devuelve un 401 sin ejecutar bcrypt (unos 0 ms). Si existe, la comparación tarda unos 60 ms. Si existe y falta `password`, `bcrypt.compare(undefined, hash)` lanza una excepción y la respuesta es **500** (`errorHandler.ts:32`).
- **Registro** (`RegisterClientUseCase.ts:33-36`). Responde `"Email is already in use"`. Empleados y clientes comparten la tabla `employees`, así que esto revela los emails del personal.

**Explotación:** `POST /api/v1/auth/login` con `{"email":"gerente1@resttek.com"}` devuelve 500 si la cuenta existe y 401 si no.

**Corrección:**
- Validar que `email` y `password` son strings no vacíos.
- Comparar con un hash ficticio cuando el usuario no existe, para igualar los tiempos.
- Dar una respuesta genérica en el registro, o verificar por email.

### 10. Datos personales de los propietarios sin autenticación — **Media**

**Categoría:** A01 Control de acceso roto

**Dónde:**
- `src/routes/restaurant.public.routes.ts:13-14` reutiliza `getAllPublic` y `getById`. Su `toJSON` (`restaurant.controller.ts:80-92`) incluye `ownerFirstName`, `ownerLastName`, `email` y `phone`.
- `GET /api/v1/restaurants/:id` (`restaurant.routes.ts:16`) no tiene `authorize`. Cualquier rol lee cualquier restaurante, lo que contradice la regla de `GET /restaurants`.

**Explotación:** `curl http://host/api/v1/public/restaurants` devuelve el listado con los datos personales.

**Corrección:**
- Crear un DTO público con solo `id`, `name`, `address` y `logoUrl`.
- En `GET /restaurants/:id`, aplicar la misma regla que en el listado: solo el admin o el propio restaurante.

### 11. Ingredientes: lectura del inventario de otros restaurantes — **Media**

**Categoría:** A01 Control de acceso roto

**Dónde:**
- `src/routes/ingredient.routes.ts:15-16`
- `src/controllers/ingredient.controller.ts:25` y `:34`: usan `findById(req.params.id)` sin filtrar por restaurante.

La escritura está reservada al admin, así que el riesgo se limita a la fuga de información.

**Explotación:** un cocinero de A puede pedir `GET /api/v1/restaurants/B/ingredients`.

**Corrección:** la misma comprobación de pertenencia al restaurante que en el hallazgo 4.

### 12. `OrderController` devuelve mensajes de error internos — **Media**

**Categoría:** A02 Configuración insegura · A10 Condiciones excepcionales

**Dónde:** `src/controllers/order.controller.ts:20-21`, y los `catch` de `:38-40`, `:52-54`, `:64-66` y `:81-83`.

```ts
if (error instanceof Error) { res.status(400).json({ error: error.message }) }
```

**Explotación:**
- Un `dishId` inexistente devuelve `SQLITE_CONSTRAINT: FOREIGN KEY constraint failed`.
- `"items":1` devuelve `request.items is not iterable`.

Así se revelan el motor de base de datos, el esquema y detalles de la implementación.

**Corrección:** usar `next(error)` y el `errorHandler` común, como hacen el resto de controladores, y devolver el mensaje solo para los `AppError`.

### 13. Tokens de 8 h sin revocación — **Media**

**Categoría:** A07 Fallos de autenticación · A04 Fallos criptográficos

**Dónde:**
- `BcryptAuthService.ts:18` firma los tokens con `expiresIn: '8h'`.
- `middlewares.ts:25-27` confía en el payload sin consultar la base de datos.
- No hay logout ni `tokenVersion`, así que un empleado borrado o degradado conserva sus permisos hasta 8 h.

Además, `jwt.verify` no fija el algoritmo y se usa `SALT_ROUNDS = 10`.

**Corrección:**
- Usar un token de acceso corto (unos 15 min) más un refresh token revocable, o guardar un `tokenVersion` en la base de datos y comprobarlo en `authenticate`.
- Fijar `algorithms: ['HS256']`.
- Subir `SALT_ROUNDS` a 12.

### 14. Sin política de contraseñas — **Media**

**Categoría:** A07 Fallos de autenticación

**Dónde:** `RegisterClientUseCase.ts:38` y `CreateEmployeeUseCase.ts:28` hashean cualquier valor, incluso `""` o `"1"`. Además, bcrypt trunca las contraseñas a 72 bytes.

**Explotación:** `POST /api/v1/auth/register` con `"password":""` crea la cuenta.

**Corrección:**
- Exigir un mínimo de 8 a 12 caracteres.
- Limitar el máximo a 72 bytes.
- Rechazar las contraseñas de listas de filtraciones.

### 15. Sin registro de eventos de seguridad ni auditoría — **Media**

**Categoría:** A09 Fallos de registro y alertas

**Dónde:**
- `errorHandler.ts:32` se traga los errores no controlados sin registrarlos.
- Los `catch` de `order.controller.ts` tampoco registran nada.
- Los 401 y 403 (`middlewares.ts:13`, `:20`, `:29` y `:36`) y los logins fallidos (`LoginUseCase.ts:31-38`) no dejan rastro.
- No queda registro de quién cambia el estado de un pedido (no hay `updated_by`), quién crea empleados o quién cambia precios.
- El único logging existente es el del seed (`seed.ts:233-243`), que imprime las credenciales de prueba en claro.

**Corrección:**
- Usar un logger estructurado (por ejemplo, pino) que registre:
  - logins correctos y fallidos, sin la contraseña
  - las respuestas 401 y 403
  - los errores 500, con la stack solo en el servidor
- Añadir una auditoría con `userId` de las operaciones sensibles.

### 16. El precio no se guarda en el pedido — **Media**

**Categoría:** A08 Integridad de datos

**Dónde:**
- La tabla `order_items` no tiene columna de precio (`config/database.ts:157-166`).
- El precio sale de un `JOIN` en la lectura (`order.repository.ts:145`).

Si un manager cambia el precio con `PUT /dishes/:id`, cambian retroactivamente los pedidos ya servidos. Si se borra el plato, el precio pasa a `null`.

**Corrección:** guardar `unit_price`, y también el nombre del plato, en `order_items` al crear el pedido.

### 17. CORS abierto, sin `helmet` y con `X-Powered-By` — **Baja**

**Categoría:** A02 Configuración insegura

**Dónde:** `src/app.ts:16`. `cors()` equivale a `Access-Control-Allow-Origin: *`.

El riesgo es bajo porque la autenticación usa Bearer y no cookies.

**Corrección:**
- Usar `cors({ origin: <lista de orígenes desde la configuración> })`.
- Añadir `app.use(helmet())`.
- Añadir `app.disable('x-powered-by')`.

### 18. Validación de tipos débil — **Baja**

**Categoría:** A08 Integridad de datos

Solo afecta a los roles admin y manager.

**Dónde:**
- `dish.service.ts:103` (`price`), `ingredient.service.ts:87` (`currentStock`) y `dish.model.ts:37` (`quantity`) aceptan strings, porque `"gratis" <= 0` es `false`.
- `dish.controller.ts:16` y `:54`: `available: "false"` se guarda como 1. Un `PUT` sin `available` oculta el plato sin avisar.
- `dish.model.ts:35` y `:38` lanzan `Error` genérico, así que el cliente recibe un 500 en vez de un 400.

**Corrección:**
- Comprobar `typeof === 'number' && Number.isFinite` y exigir booleanos estrictos.
- Lanzar errores de dominio en vez de `Error` genérico.
- Lo ideal: validar con un esquema (zod).

### 19. JSON malformado y tipos inesperados devuelven 500 — **Baja**

**Categoría:** A10 Condiciones excepcionales

**Dónde:**
- El `SyntaxError` de `express.json()` (`app.ts:17`) no es un `AppError`, así que `errorHandler.ts:32` lo convierte en un 500.
- Lo mismo pasa cuando se llama a `.trim()` o `.toLowerCase()` sobre valores que no son strings (`order.service.ts:22`, `restaurant.service.ts:105`).

Esto confunde los errores del cliente con fallos del servidor y oculta los ataques en la monitorización.

**Corrección:**
- En el `errorHandler`, respetar `err.status` y devolver 400 cuando `err.type === 'entity.parse.failed'`.
- Validar los tipos de la entrada.

### 20. `logoUrl` acepta `javascript:` — **Baja**

**Categoría:** A05 Inyección

La API no valida `logoUrl`, `notes` ni `description`. Solo el admin puede escribir `logoUrl`, y Angular sanea `[src]` y la interpolación (no hay `innerHTML` ni `bypassSecurityTrust*`), así que hoy no es explotable.

**Corrección:** como defensa en profundidad, exigir `https?://` en `logoUrl` y limitar la longitud de los textos libres.

---

## Revisado sin hallazgos

- **Inyección SQL (A05):** todas las consultas usan placeholders `?`. La única concatenación (`SqliteEmployeeRepository.ts:26-36`) une fragmentos constantes.
- **Inyección de comandos y SSRF (A05, A01):** no hay `child_process`, `eval` ni peticiones HTTP salientes.
- **Asignación masiva (A08):** ningún controlador expande `req.body`. No hay riesgo de prototype pollution en el código propio.
- **Registro (A01, A06):** `RegisterClientUseCase.ts:46-47` fija `role: 'cliente'` y `restaurantId: null`. El `clientId` del pedido sale del token y el precio no lo envía el cliente.
- **Empleados (A01):** las rutas exigen admin y las respuestas nunca incluyen `passwordHash`.
- **Restaurantes (A01):** `POST` y `PUT` exigen admin, y `GET /restaurants` filtra por rol.
- **Contraseñas (A04):** se guardan con bcrypt.
- **JWT (A04):** jsonwebtoken 9 con secreto de tipo string rechaza `alg: none`.
- **Errores (A02, A10):**
  - El `errorHandler` global no expone la stack.
  - Express 5 propaga los rechazos de los handlers async.
  - `express.json()` mantiene el límite de 100 kB.
  - `server.ts` sale si la base de datos falla.

## Orden recomendado de corrección

1. **Hoy:**
   - Secreto JWT obligatorio, cargado desde el entorno (hallazgo 1).
   - `authorize` y control del restaurante en pedidos, platos e ingredientes (hallazgos 2, 4 y 11).
   - Validar `quantity` (hallazgo 3).
2. **Esta semana:**
   - Validar los platos del pedido (hallazgo 5).
   - Usar transacciones (hallazgo 6).
   - Rate limiting (hallazgo 7).
   - Actualizar las dependencias (hallazgo 8).
   - Quitar los datos personales de la API pública (hallazgo 10).
   - Usar el `errorHandler` en `OrderController` (hallazgo 12).
3. **Después:**
   - Autenticación: enumeración de usuarios, tokens y política de contraseñas (hallazgos 9, 13 y 14).
   - Logging y auditoría (hallazgo 15).
   - Guardar el precio en el pedido (hallazgo 16).
   - Endurecimiento y validación de tipos (hallazgos 17 a 20).
