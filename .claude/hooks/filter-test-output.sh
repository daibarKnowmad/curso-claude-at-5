#!/usr/bin/env bash
# Filtra la salida de los tests (vitest) que recibe por stdin y deja solo lo útil para el agente:
#   - Si hay fallos: los bloques de error de vitest (Failed Suites / Failed Tests / Unhandled Errors)
#     y el resumen final.
#   - Si todo pasa: solo el resumen (Test Files, Tests, Duration).
#   - Si la salida no es de vitest (p. ej. falla npm antes de arrancar): las últimas 60 líneas.
#
# Lo usa filter-test-command.sh; el código de salida de los tests se conserva con pipefail.

# Quita los códigos de color ANSI y los retornos de carro.
output="$(sed -E 's/\x1B\[[0-9;]*[A-Za-z]//g; s/\r$//')"

first_error_line="$(printf '%s\n' "$output" \
  | grep -n -m1 -E '⎯ (Failed (Tests|Suites)|Unhandled Error)' \
  | cut -d: -f1)"

if [ -n "$first_error_line" ]; then
  echo "[hook filter-test-output] Solo se muestran los errores y el resumen de los tests."
  echo
  printf '%s\n' "$output" | tail -n "+$first_error_line"
elif printf '%s\n' "$output" | grep -qE '^[[:space:]]*Test Files[[:space:]]'; then
  echo "[hook filter-test-output] Todos los tests han pasado. Resumen:"
  printf '%s\n' "$output" | grep -E '^[[:space:]]*(Test Files|Tests|Errors|Duration)[[:space:]]'
else
  echo "[hook filter-test-output] Salida no reconocida como vitest; últimas 60 líneas:"
  printf '%s\n' "$output" | tail -n 60
fi
