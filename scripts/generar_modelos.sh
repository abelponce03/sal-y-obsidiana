#!/usr/bin/env bash
# Genera los .glb del juego a partir de arte/modelos/*.sculta. Uso: scripts/generar_modelos.sh [vistas]
set -euo pipefail
cd "$(dirname "$0")/.."
S="${SCULTA:-$HOME/dev-tools/sculta/bin/sculta}"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
fallos=0
for f in arte/modelos/[a-z]*.sculta; do
  n="$(basename "$f" .sculta)"
  cat arte/modelos/_comun.sculta "$f" > "$tmp/$n.sculta"
  extra=(); [ "${1:-}" = vistas ] && mkdir -p evidencia/modelos && extra=(--render "evidencia/modelos/$n.png" --view iso)
  "$S" eval --scene --out "juego/modelos/$n.glb" "${extra[@]}" "$tmp/$n.sculta" > "$tmp/$n.log" 2>&1 || { echo "FALLO $n"; head -c 700 "$tmp/$n.log"; echo; fallos=1; }
done
du -ch juego/modelos/*.glb | tail -1
[ $fallos = 0 ] || exit 1
. scripts/entorno.sh
"$GODOT" --headless --path juego --import > /dev/null 2>&1
"$GODOT" --headless --path juego -s ../scripts/hornear.gd
"$GODOT" --headless --path juego --import > /dev/null 2>&1
du -sh juego/horneado
