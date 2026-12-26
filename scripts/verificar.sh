#!/usr/bin/env bash
# Puerta de calidad local: todo lo que hay que pasar antes de un PR. Los pasos independientes van a la vez.
set -uo pipefail
cd "$(dirname "$0")/.."
. scripts/entorno.sh
sal=verificacion; rm -rf "$sal"; mkdir -p "$sal"
# Cada prueba guarda sus datos aparte: a la vez y en la misma carpeta se pisarían.
g() { XDG_DATA_HOME="$PWD/$sal/datos/$BASHPID" timeout 170 "$GODOT" --headless --path juego "$@"; }
# Un error de script no cambia el código de salida de Godot: se busca en la salida.
limpio() { ! grep -qE 'SCRIPT ERROR|Parse Error|FALLO|^ERROR: (Failed|Cannot)' "$1"; }

g --import > "$sal/importar.log" 2>&1
limpio "$sal/importar.log" || { echo "❌ importar"; grep -E 'ERROR|Error' "$sal/importar.log" | head; exit 1; }

declare -A pid
paso() { local n="$1"; shift; ( "$@" > "$sal/$n.log" 2>&1 && limpio "$sal/$n.log" ) & pid[$n]=$!; }
paso reglas g -s pruebas/prueba_reglas.gd
paso parches g -s pruebas/prueba_parches.gd
paso red g -s pruebas/prueba_red.gd
paso interfaz g -s pruebas/prueba_interfaz.gd
for i in 0 1 2 3; do paso "simular_$i" g -s pruebas/simular.gd -- partidas=30 base=$((i * 1000)); done
fallo=0
for n in $(printf '%s\n' "${!pid[@]}" | sort); do
  if wait "${pid[$n]}"; then echo "✅ $n: $(grep -E 'casos|partidas' "$sal/$n.log" | head -1)"
  else echo "❌ $n"; grep -E 'ERROR|Error|FALLO|semilla' "$sal/$n.log" | head -12; fallo=1; fi
done
[ $fallo = 0 ] && git rev-parse HEAD > "$sal/verde" 2>/dev/null
exit $fallo
