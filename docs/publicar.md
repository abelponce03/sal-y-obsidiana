# Publicar una versión

1. En una rama, sube la versión en `juego/project.godot` (`config/version`) y en `juego/export_presets.cfg` (`version/name`, y `version/code` siempre mayor que el anterior), y escribe su apartado en `CHANGELOG.md`.
2. `scripts/verificar.sh` y PR a `main`.
3. Desde `main` al día: `scripts/publicar.sh X.Y.Z`.

## Gastar pocos datos

El equipo publica con datos móviles ([ADR-0004](adr/0004-pocos-datos-moviles.md)):

- **Una versión, una subida.** Se agrupan los cambios; no se publica por cada arreglo ni se vuelve a subir un APK ya publicado.
- **Se prueba por USB** antes de publicar: `adb install -r publicacion/SalYObsidiana-X.Y.Z.apk` no gasta datos.
- **En casa, el APK se pasa por cable o de móvil a móvil** (Bluetooth o Quick Share), en vez de que cada cual lo baje.
- `scripts/publicar.sh` se detiene si el APK pasa de 30 MB.

## La firma

Android solo actualiza una aplicación si la versión nueva lleva la **misma firma**. La clave vive fuera del repositorio, en `~/.config/sal-y-obsidiana/`. **Haz una copia de esa carpeta en un lugar seguro:** si se pierde, habrá que desinstalar el juego para poner versiones nuevas.
