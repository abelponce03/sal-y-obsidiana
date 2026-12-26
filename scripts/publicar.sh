#!/usr/bin/env bash
# Publica una versión desde main, sin GitHub Actions. Uso: scripts/publicar.sh X.Y.Z
# Si ya hay un APK publicado con la misma BASE, sube solo un parche; si no, el APK entero. Ver docs/publicar.md.
set -euo pipefail
cd "$(dirname "$0")/.."
v="${1:-}"
[[ "$v" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Uso: scripts/publicar.sh X.Y.Z" >&2; exit 2; }
no() { echo "❌ $1" >&2; exit 1; }
[ "$(git branch --show-current)" = main ] || no "hay que estar en main"
[ -z "$(git status --porcelain)" ] || no "hay cambios sin guardar"
git fetch -q origin && [ "$(git rev-parse HEAD)" = "$(git rev-parse origin/main)" ] || no "main no está al día con GitHub"
grep -q "^const NOMBRE := \"$v\"" juego/version.gd || no "version.gd no dice $v"
. scripts/entorno.sh
bases="$(dirname "$FIRMA")/bases"; base="$(sed -n 's/^const BASE := //p' juego/arranque.gd)"
ligera=; [ -f "$bases/base-$base.pck" ] && ligera=1
if [ -n "$ligera" ]; then
  tag_base="$(cat "$bases/base-$base.tag")"
  # Lo que vive en el APK no llega con un parche: si cambió, hace falta un APK con otra BASE.
  git diff --quiet "$tag_base" -- juego/arranque.gd || no "arranque.gd cambió desde $tag_base: sube BASE y version/code"
  diff <(git show "$tag_base:juego/project.godot" | grep -v '^config/version') <(grep -v '^config/version' juego/project.godot) > /dev/null || no "project.godot cambió desde $tag_base: sube BASE y version/code"
fi
grep -q "^config/version=\"$v\"" juego/project.godot || no "project.godot no dice $v"
[ -n "$ligera" ] || grep -q "^version/name=\"$v\"" juego/export_presets.cfg || no "export_presets.cfg no dice $v"
git rev-parse -q --verify "refs/tags/v$v" > /dev/null && no "v$v ya existe"
notas="$(awk -v v="$v" '$0 ~ "^## \\[" v "\\]" {si=1; next} /^## \[/ {si=0} si' CHANGELOG.md)"
[ -n "$notas" ] || no "CHANGELOG.md no tiene el apartado [$v]"
[ "$(cat verificacion/verde 2>/dev/null)" = "$(git rev-parse HEAD)" ] || scripts/verificar.sh || no "la verificación no está en verde"
if [ -n "$ligera" ]; then
  scripts/parche.sh
  archivos=(publicacion/parche.pck publicacion/parche.json)
  notas+=$'\n\n**Si ya tienes el juego:** Ajustes → Buscar versión nueva, o entra en la partida de quien ya la tenga. **Si no lo tienes:** instala el APK de la '"[$tag_base](https://github.com/abelponce03/sal-y-obsidiana/releases/tag/$tag_base) y actualízalo."
else
  scripts/compilar.sh
  apk="publicacion/SalYObsidiana-$v.apk"
  # Se publica con datos móviles: cada megabyte cuenta, al subir y en cada móvil que lo baje.
  tope="${TOPE_MB:-30}"; mb=$(( ($(stat -c %s "$apk") + 1048575) / 1048576 ))
  [ "$mb" -le "$tope" ] || no "el APK ocupa $mb MB y el tope son $tope (TOPE_MB=$mb para aceptarlo)"
  timeout 200 "$GODOT" --headless --path juego --export-pack Android "$PWD/publicacion/base.pck" > publicacion/base.log 2>&1 || true
  [ -s publicacion/base.pck ] || no "no se pudo guardar la base para los parches"
  (cd publicacion && sha256sum "SalYObsidiana-$v.apk" > "SalYObsidiana-$v.apk.sha256")
  archivos=("$apk" "$apk.sha256")
fi
echo "Se subirán $(du -ch --apparent-size "${archivos[@]}" | tail -1 | cut -f1)"
git tag -a "v$v" -m "Sal y Obsidiana $v"
git push -q origin "refs/tags/v$v"
gh release create "v$v" "${archivos[@]}" --title "Sal y Obsidiana $v" --notes "$notas" --verify-tag
if [ -z "$ligera" ]; then
  mkdir -p "$bases"; mv publicacion/base.pck "$bases/base-$base.pck"; echo "v$v" > "$bases/base-$base.tag"
fi
