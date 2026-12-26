#!/usr/bin/env bash
# Compila el APK firmado en publicacion/. Uso: scripts/compilar.sh
set -euo pipefail
cd "$(dirname "$0")/.."
. scripts/entorno.sh
[ -f "$FIRMA" ] || { echo "Falta $FIRMA (ver docs/publicar.md)" >&2; exit 1; }
. "$FIRMA"
v="$(sed -n 's/^config\/version="\(.*\)"/\1/p' juego/project.godot)"
mkdir -p publicacion
apk="$PWD/publicacion/SalYObsidiana-$v.apk"
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$almacen" GODOT_ANDROID_KEYSTORE_RELEASE_USER="$alias" GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$clave"
rm -f "$apk"
timeout 400 "$GODOT" --headless --path juego --export-release Android "$apk" > publicacion/compilar.log 2>&1 || true
[ -f "$apk" ] || { echo "No se generó el APK:"; grep -iE 'error|cannot|invalid' publicacion/compilar.log | head -20; exit 1; }
"$BT/apksigner" verify --print-certs "$apk" | grep -E 'SHA-256' | head -1
"$BT/aapt2" dump badging "$apk" | grep -E '^package|sdkVersion|targetSdk|native-code|uses-permission'
ls -lh "$apk" | awk '{print $5, $9}'
