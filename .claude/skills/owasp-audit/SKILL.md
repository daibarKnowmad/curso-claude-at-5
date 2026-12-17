---
name: owasp-audit
description: Audita un paquete del monorepo (por defecto packages/api) contra el OWASP Top 10:2025. Lanza dos subagentes owasp-auditor en paralelo (A01–A05 y A06–A10), consolida sus hallazgos y genera owasptop10.md ordenado de más a menos crítico. También contiene el procedimiento, la checklist y la plantilla de hallazgo que usan los subagentes. Usar cuando se pida una auditoría de seguridad, OWASP o buscar vulnerabilidades.
argument-hint: "[paquete a auditar, por defecto packages/api]"
---

# owasp-audit

Esta skill tiene dos modos:

- **Modo coordinador**: lo sigue el agente principal cuando el usuario pide la auditoría.
- **Modo auditor**: lo siguen los subagentes `owasp-auditor` (`.claude/agents/owasp-auditor.md`), que tienen esta skill precargada.

Entrada del usuario: $ARGUMENTS

## Categorías: OWASP Top 10:2025

| Id | Categoría | Subagente |
| --- | --- | --- |
| A01 | Broken Access Control | 1 |
| A02 | Security Misconfiguration | 1 |
| A03 | Software Supply Chain Failures | 1 |
| A04 | Cryptographic Failures | 1 |
| A05 | Injection | 1 |
| A06 | Insecure Design | 2 |
| A07 | Authentication Failures | 2 |
| A08 | Software or Data Integrity Failures | 2 |
| A09 | Security Logging and Alerting Failures | 2 |
| A10 | Mishandling of Exceptional Conditions | 2 |

---

## Modo coordinador

1. **Alcance.** El paquete viene en la entrada; si no hay, usa `packages/api`. Lee `CLAUDE.md` para tener el contexto de la arquitectura y pásale a cada subagente lo relevante (estilos de la API, dónde están `authenticate`/`authorize`, roles, montaje de rutas en `src/app.ts`).
2. **Lanza dos subagentes `owasp-auditor` en paralelo**, en un único mensaje con dos llamadas a la herramienta `Agent` (`subagent_type: owasp-auditor`):
   - Subagente 1: categorías A01–A05.
   - Subagente 2: categorías A06–A10.
   En el prompt de cada uno indica el paquete, sus categorías y el contexto del paso 1. No les pases tus hipótesis.
3. **Espera** a que terminen los dos. No hagas tú la misma investigación mientras tanto.
4. **Verifica** los hallazgos críticos y altos abriendo las líneas citadas. Si alguno no se sostiene, descártalo o baja su severidad, y anótalo.
5. **Consolida.** Los dos informes se solapan (p. ej. el secreto JWT sale como A04 y como A07):
   - Une los duplicados en un solo hallazgo con todas sus categorías (`A04 · A07`) y la severidad más alta justificada.
   - Ordena de más a menos crítico (ver «Severidad»). A igual severidad, primero lo explotable sin autenticación y después lo que tiene más impacto.
   - Numera los hallazgos de forma correlativa.
6. **Genera `owasptop10.md`** en la raíz del repositorio con la plantilla [assets/informe.md](assets/informe.md). Si el fichero ya existe, pregunta si se sobrescribe o se crea `owasptop10-<yyyyMMdd>.md`.
7. **Informa** al usuario: número de hallazgos por severidad, los 3-5 más graves en una línea cada uno, qué se ha verificado a mano y que es una revisión estática (no se ha explotado nada). No hagas commit sin que lo pida.

---

## Modo auditor

### Procedimiento

1. **Mapa del paquete.** Lista los ficheros de `src/` (sin tests), localiza el montaje de rutas, los middlewares de autenticación/autorización, el manejo de errores, la configuración y el acceso a datos.
2. **Recorre la checklist** de tus categorías (abajo). Para cada punto, busca con `Grep` y confirma leyendo el código.
3. **Para cada vulnerabilidad**, construye el escenario de explotación concreto (la petición HTTP que enviaría un atacante, con el rol mínimo necesario) y comprueba que el código lo permite de verdad.
4. **Asigna severidad** según la tabla de abajo, con una línea de justificación.
5. **Redacta** cada hallazgo con la plantilla [assets/hallazgo.md](assets/hallazgo.md).
6. Anota también lo que has revisado y está bien: evita que se vuelva a revisar y da confianza al informe.

### Checklist por categoría

**A01 Broken Access Control**
- Cada ruta tiene `authenticate` y, si no es para cualquier rol, `authorize([...])`.
- Los servicios comprueban que el recurso pertenece al restaurante (`restaurantId`) o al usuario (`clientId`) del token: IDOR por `:id` o por `:restaurantId` en la URL o en la query.
- Rutas públicas que devuelven datos personales o internos.
- Escalada de rol en registro o en edición de usuarios. SSRF si el servidor descarga URLs.

**A02 Security Misconfiguration**
- CORS, `helmet`, `x-powered-by`, límites de `express.json()`.
- Mensajes de error internos o stack traces devueltos al cliente.
- Valores por defecto inseguros en configuración, modo debug, ficheros sensibles no ignorados.

**A03 Software Supply Chain Failures**
- `npm audit --json` (solo lectura) desde la raíz o con `--workspace`. Separa dependencias de runtime y de desarrollo.
- Versiones sin fijar, lockfile presente, dependencias instaladas que no se usan.

**A04 Cryptographic Failures**
- Secretos JWT o claves en el código o con valor por defecto; ¿se carga de verdad el entorno (`dotenv`)?
- Algoritmo fijado en `jwt.verify`, expiración, `issuer`/`audience`.
- Hash de contraseñas (algoritmo y coste). Datos sensibles en claro.

**A05 Injection**
- SQL construido con concatenación o template literals con entrada del usuario.
- `child_process`, `eval`, `new Function`, rutas de fichero con entrada del usuario.
- Datos que acaban en HTML (XSS almacenado): URLs (`javascript:`), textos libres.

**A06 Insecure Design**
- Lógica de negocio confiando en el cliente: precios, cantidades, estados, ids de otros recursos.
- Límites ausentes: tamaño de arrays, cantidades, bucles controlados por el usuario (DoS).
- Máquinas de estado sin transiciones válidas. Ausencia de rate limiting por diseño.

**A07 Authentication Failures**
- Fuerza bruta / rate limiting en login y registro.
- Enumeración de usuarios por mensaje, código HTTP o tiempo de respuesta.
- Política de contraseñas, vida y revocación de tokens, confianza en el payload sin recomprobar al usuario.

**A08 Software or Data Integrity Failures**
- Asignación masiva (`...req.body`, `Object.assign`), prototype pollution.
- Campos sensibles (`role`, `restaurantId`, `status`, `price`) tomados del cliente.
- Validación de tipos débil; datos históricos que cambian al editar otro recurso.

**A09 Security Logging and Alerting Failures**
- Se registran logins fallidos, 401/403 y errores 500 (sin contraseñas ni tokens).
- Auditoría de operaciones sensibles (quién cambia qué).
- Datos sensibles escritos en logs.

**A10 Mishandling of Exceptional Conditions**
- `errorHandler`: qué devuelve para errores no controlados; JSON malformado → ¿400 o 500?
- Escrituras múltiples sin transacción (estado inconsistente si falla a mitad).
- Lógica fail-open (un fallo deja pasar), promesas sin `await`, `catch` que se traga errores.

### Severidad

| Severidad | Criterio |
| --- | --- |
| **Crítica** | Explotable sin autenticación o con una cuenta autorregistrada, y da control total, acceso a datos de todos o deja caer el servicio de forma trivial. |
| **Alta** | Acceso o modificación de datos de otros, DoS con una petición, o pérdida de integridad, con un rol habitual. |
| **Media** | Fuga de información, debilidad que facilita otros ataques o que requiere un rol privilegiado. |
| **Baja** | Endurecimiento o defensa en profundidad; sin explotación directa demostrada. |

### Salida del auditor

```markdown
# Auditoría OWASP <categorías> — <paquete>

**Resumen:** <n> hallazgos (<x> críticos, <y> altos, <z> medios, <w> bajos). <1-2 frases con lo más grave.>

## Hallazgos

<un bloque por hallazgo con la plantilla assets/hallazgo.md, de más a menos grave>

## Revisado sin hallazgos

- **<Ax> <tema>:** <qué se comprobó y por qué está bien, con fichero:línea si aplica>

## Fuera de mi alcance

- <avisos breves de otras categorías, o «Nada»>
```
