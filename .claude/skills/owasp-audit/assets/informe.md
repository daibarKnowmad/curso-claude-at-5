# Auditoría OWASP Top 10:2025 — `{{paquete}}`

| Campo | Valor |
| --- | --- |
| Alcance | {{qué se ha revisado: carpetas, exclusiones, `npm audit`}} |
| Fecha | {{yyyy-MM-dd}} |
| Método | Revisión estática de solo lectura con dos subagentes `owasp-auditor` en paralelo (A01–A05 y A06–A10); hallazgos críticos y altos verificados a mano. No se ha explotado nada. |
| Resultado | **{{n}} hallazgos**: {{x}} críticos, {{y}} altos, {{z}} medios, {{w}} bajos |

## Resumen

| # | Severidad | Categoría | Hallazgo |
| --- | --- | --- | --- |
| 1 | {{Crítica}} | {{A0x · A0y}} | {{título}} |

---

## Hallazgos

{{Un bloque por hallazgo con la plantilla assets/hallazgo.md, de más a menos crítico, numerados igual que en el resumen.}}

---

## Revisado sin hallazgos

- **{{Ax}} {{tema}}:** {{qué se comprobó y por qué está bien}}

## Descartados en la verificación

{{Hallazgos de los subagentes que no se sostuvieron al revisarlos, con el motivo, o «Ninguno».}}

## Orden recomendado de corrección

1. **Inmediato:** {{hallazgos}}
2. **Corto plazo:** {{hallazgos}}
3. **Después:** {{hallazgos}}
