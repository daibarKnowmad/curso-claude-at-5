#!/usr/bin/env bash
# Hook PreToolUse (Bash): cuando Claude ejecuta los tests, reescribe el comando para que su salida
# pase por filter-test-output.sh. Así al agente solo le llegan los bloques de errores y el resumen,
# no el listado de todos los tests que pasan. Ahorra tokens.
#
# Solo actúa con comandos de tests "simples" (sin ; && || ni tuberías), para no aprobar
# automáticamente comandos compuestos.

input="$(cat)"

hooks_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -W 2>/dev/null || pwd)"
filter="${hooks_dir//\\//}/filter-test-output.sh"

printf '%s' "$input" | FILTER="$filter" node -e '
  let d = ""
  process.stdin.on("data", c => d += c).on("end", () => {
    let data
    try { data = JSON.parse(d) } catch { return }
    const toolInput = data.tool_input || {}
    const command = (toolInput.command || "").trim()

    // Ya filtrado, o comando compuesto: no se toca.
    if (!command || command.includes("filter-test-output.sh") || /[;&|`]|\$\(/.test(command)) return

    // npm test, npm run test, npm test -w <paquete>, npx vitest run ..., vitest run ...
    // No se tocan los modos watch (npm run test:watch, vitest sin run, --watch), que no terminan.
    const isTest =
      /^npm\s+(run\s+)?test(\s|$)/.test(command) ||
      /^(npx\s+)?vitest\s+run(\s|$)/.test(command)
    if (!isTest || /--watch/.test(command)) return

    const filter = process.env.FILTER
    const wrapped = `set -o pipefail; { ${command} ; } 2>&1 | bash "${filter}"`

    process.stdout.write(JSON.stringify({
      hookSpecificOutput: {
        hookEventName: "PreToolUse",
        permissionDecision: "allow",
        permissionDecisionReason: "Tests: la salida se filtra para mostrar solo los errores y el resumen.",
        updatedInput: { ...toolInput, command: wrapped }
      }
    }))
  })
'

exit 0
