#!/usr/bin/env bash
# Fabrica publicacion/parche.pck (solo lo que cambió desde el APK base) y publicacion/parche.json (cabecera firmada).
set -euo pipefail
cd "$(dirname "$0")/.."
. scripts/entorno.sh
D="$(dirname "$FIRMA")"
base="$(sed -n 's/^const BASE := //p' juego/arranque.gd)"
numero="$(sed -n 's/^const NUMERO := //p' juego/version.gd)"
nombre="$(sed -n 's/^const NOMBRE := "\(.*\)"/\1/p' juego/version.gd)"
ref="$D/bases/base-$base.pck"
[ -f "$ref" ] || { echo "Falta $ref: el parche se hace contra el APK base $base" >&2; exit 1; }
mkdir -p publicacion; pck="$PWD/publicacion/parche.pck"; rm -f "$pck" publicacion/parche.json
timeout 200 "$GODOT" --headless --path juego --export-patch Android "$pck" --patches "$ref" > publicacion/parche.log 2>&1 || true
[ -s "$pck" ] || { echo "No se generó el parche:"; grep -iE 'error' publicacion/parche.log | head; exit 1; }
printf '{"numero":%d,"nombre":"%s","base":%d,"tam":%d,"sha256":"%s"}' "$numero" "$nombre" "$base" "$(stat -c %s "$pck")" \
  "$(sha256sum "$pck" | cut -d' ' -f1)" > publicacion/cabecera.tmp
firma="$(openssl dgst -sha256 -sign "$D/parches.pem" publicacion/cabecera.tmp | base64 -w0)"
python3 -c 'import json,sys; print(json.dumps({"cabecera": open("publicacion/cabecera.tmp").read(), "firma": sys.argv[1]}))' "$firma" > publicacion/parche.json
rm publicacion/cabecera.tmp
echo "Parche $nombre sobre la base $base: $(( ($(stat -c %s "$pck") + 1023) / 1024 )) KB"
