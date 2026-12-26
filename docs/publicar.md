# Publicar una versión

Se publica con datos móviles, así que hay dos clases de versión y `scripts/publicar.sh X.Y.Z` elige sola:

| | Qué se sube | Cuándo |
|---|---|---|
| **Parche** | Solo lo que cambió: de unos KB a 1 o 2 MB | Casi siempre: reglas, textos, arte, interfaz, arreglos |
| **APK** | Todo, unos 27 MB | Cambia el motor, un permiso, el icono, `arranque.gd` o `project.godot` |

## Pasos

1. En una rama: sube `NUMERO` y `NOMBRE` en `juego/version.gd` y `config/version` en `juego/project.godot`, y escribe su apartado en `CHANGELOG.md`. Si toca APK, sube también `BASE` en `juego/arranque.gd` y `version/code` y `version/name` en `juego/export_presets.cfg`.
2. `scripts/verificar.sh` y PR a `main`.
3. Pruébalo por USB, que no gasta datos.
4. Desde `main` al día: `scripts/publicar.sh X.Y.Z`. Agrupa cambios: una versión, una subida.

## Cómo llega a los móviles

- **De móvil a móvil, sin datos.** Basta con que se actualice uno. Los demás tocan «Unirse» y, si quien creó la partida tiene un parche más nuevo, aparece «Actualizar desde…».
- **Por internet, solo si se pide.** Ajustes → Buscar versión nueva. Gasta unos KB en mirar y dice el tamaño antes de bajar nada.
- **El APK**, por cable (`adb install -r …`), Bluetooth o Quick Share.

## Las claves

En `~/.config/sal-y-obsidiana/`, fuera del repositorio:

- `sal.keystore` y `firma.properties`: firman el APK. Android solo actualiza si la firma es la misma.
- `parches.pem`: firma los parches. El juego rechaza los que no lleven esta firma.
- `bases/`: contenido de cada APK publicado; los parches se calculan contra él.

**Haz una copia de esa carpeta en un lugar seguro.** Si se pierde, habrá que desinstalar el juego para poner versiones nuevas.
