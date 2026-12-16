#!/usr/bin/env bash
# Hook PreToolUse: impide que Claude lea ficheros de entorno (.env, .env.development, .env.local...).
# Se permite .env.example, que no contiene secretos y sirve de plantilla.
#
# Entrada: JSON del hook por stdin. Salida: exit 2 + mensaje por stderr para bloquear.

input="$(cat)"

# Extrae un campo de tool_input con Node (no hay jq en todos los equipos).
tool_input_field() {
  printf '%s' "$input" | node -e '
    let d = ""
    process.stdin.on("data", c => d += c).on("end", () => {
      try {
        const v = (JSON.parse(d).tool_input || {})[process.argv[1]]
        process.stdout.write(typeof v === "string" ? v : "")
      } catch { }
    })
  ' "$1"
}

tool_name="$(printf '%s' "$input" | node -e '
  let d = ""
  process.stdin.on("data", c => d += c).on("end", () => {
    try { process.stdout.write(JSON.parse(d).tool_name || "") } catch { }
  })
')"

# Devuelve 0 si el texto menciona un fichero .env o .env.<algo> que no sea .env.example.
# El .env tiene que ir al principio o detrás de / \ espacio comilla o =, para no confundirlo
# con cosas como process.env.NODE_ENV, y terminar ahí, para no confundirlo con .envrc.
mentions_env_file() {
  printf '%s' "$1" \
    | grep -oE '(^|[/\\[:space:]"'"'"'=])\.env(\.[A-Za-z0-9_-]+)*([^A-Za-z0-9_-]|$)' \
    | sed -E 's/^[^.]*//; s/[^A-Za-z0-9_-]$//' \
    | grep -qvE '^\.env\.example$'
}

block() {
  echo "Bloqueado por el hook block-env-files: no se permite leer ficheros de entorno ($1)." \
       "Pueden contener secretos. Si necesitas saber qué variables hay, consulta .env.example o pregunta al usuario." >&2
  exit 2
}

case "$tool_name" in
  Read|Edit|MultiEdit)
    path="$(tool_input_field file_path)"
    mentions_env_file "$path" && block "$path"
    ;;
  Grep)
    target="$(tool_input_field path) $(tool_input_field glob)"
    mentions_env_file "$target" && block "$target"
    ;;
  Bash)
    command="$(tool_input_field command)"
    mentions_env_file "$command" && block "$command"
    ;;
esac

exit 0
