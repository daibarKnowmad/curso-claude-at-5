#!/usr/bin/env bash
# Hook PreToolUse (Bash): si el comando lanza el seed de la base de datos, pide confirmación
# al usuario antes de ejecutarlo, porque el seed borra todos los datos.

input="$(cat)"

command="$(printf '%s' "$input" | node -e '
  let d = ""
  process.stdin.on("data", c => d += c).on("end", () => {
    try { process.stdout.write((JSON.parse(d).tool_input || {}).command || "") } catch { }
  })
')"

# npm run seed (con o sin -w / --workspace), npm --prefix ... run seed, o el script directo.
if printf '%s' "$command" | grep -qE '(npm|pnpm|yarn)([[:space:]]+[^;&|]*)?[[:space:]]run[[:space:]]+seed([[:space:]]|$|;|&|\|)|scripts/seed\.ts'; then
  cat <<'JSON'
{
  "hookSpecificOutput": {
    "hookEventName": "PreToolUse",
    "permissionDecision": "ask",
    "permissionDecisionReason": "El seed BORRA todos los datos de la base de datos (restaurantes, empleados, ingredientes, platos y pedidos) y vuelve a crear los de prueba. ¿Quieres ejecutarlo?"
  }
}
JSON
fi

exit 0
