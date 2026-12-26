#!/usr/bin/env bash
# Publica una versión desde main, sin GitHub Actions. Uso: scripts/publicar.sh X.Y.Z
# Antes: subir la versión en juego/project.godot y juego/export_presets.cfg, y escribir su apartado en CHANGELOG.md.
set -euo pipefail
cd "$(dirname "$0")/.."
v="${1:-}"
[[ "$v" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Uso: scripts/publicar.sh X.Y.Z" >&2; exit 2; }
no() { echo "❌ $1" >&2; exit 1; }
[ "$(git branch --show-current)" = main ] || no "hay que estar en main"
[ -z "$(git status --porcelain)" ] || no "hay cambios sin guardar"
git fetch -q origin && [ "$(git rev-parse HEAD)" = "$(git rev-parse origin/main)" ] || no "main no está al día con GitHub"
grep -q "^config/version=\"$v\"" juego/project.godot || no "project.godot no dice $v"
grep -q "^version/name=\"$v\"" juego/export_presets.cfg || no "export_presets.cfg no dice $v"
git rev-parse -q --verify "refs/tags/v$v" > /dev/null && no "v$v ya existe"
notas="$(awk -v v="$v" '$0 ~ "^## \\[" v "\\]" {si=1; next} /^## \[/ {si=0} si' CHANGELOG.md)"
[ -n "$notas" ] || no "CHANGELOG.md no tiene el apartado [$v]"
[ "$(cat verificacion/verde 2>/dev/null)" = "$(git rev-parse HEAD)" ] || scripts/verificar.sh || no "la verificación no está en verde"
scripts/compilar.sh
apk="publicacion/SalYObsidiana-$v.apk"
# Se publica con datos móviles: cada megabyte cuenta, al subir y en cada móvil que lo baje.
tope="${TOPE_MB:-30}"; mb=$(( ($(stat -c %s "$apk") + 1048575) / 1048576 ))
[ "$mb" -le "$tope" ] || no "el APK ocupa $mb MB y el tope son $tope (TOPE_MB=$mb para aceptarlo)"
echo "Se subirán $mb MB"
(cd publicacion && sha256sum "SalYObsidiana-$v.apk" > "SalYObsidiana-$v.apk.sha256")
git tag -a "v$v" -m "Sal y Obsidiana $v"
git push -q origin "refs/tags/v$v"
gh release create "v$v" "$apk" "$apk.sha256" --title "Sal y Obsidiana $v" --notes "$notas" --verify-tag
