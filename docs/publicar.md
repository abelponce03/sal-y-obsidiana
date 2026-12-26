# Publicar una versión

1. En una rama, sube la versión en `juego/project.godot` (`config/version`) y en `juego/export_presets.cfg` (`version/name`, y `version/code` siempre mayor que el anterior), y escribe su apartado en `CHANGELOG.md`.
2. `scripts/verificar.sh` y PR a `main`.
3. Desde `main` al día: `scripts/publicar.sh X.Y.Z`.

## La firma

Android solo actualiza una aplicación si la versión nueva lleva la **misma firma**. La clave vive fuera del repositorio, en `~/.config/sal-y-obsidiana/`. **Haz una copia de esa carpeta en un lugar seguro:** si se pierde, habrá que desinstalar el juego para poner versiones nuevas.
