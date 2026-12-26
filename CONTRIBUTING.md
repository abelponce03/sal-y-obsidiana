# Cómo contribuir

## Preparar el equipo

- Godot 4.8 (editor) y la plantilla `android_release.apk` de la misma versión, en `~/.local/share/godot/export_templates/4.8.stable/`.
- JDK 17 y Android SDK. Godot 4.8 busca `build-tools/36.1.0` y `platforms/android-36`, pero solo usa `apksigner`: con versiones anteriores bastan enlaces con esos nombres en la carpeta del SDK que se le indique en sus ajustes.
- Python 3 con NumPy, para los sonidos; [Sculta](https://github.com/wrong-nebula/sculta) 0.5.1, para los modelos. Solo hacen falta si se cambia el arte.

## Forma de trabajo

1. Una rama por cambio: `feat/…`, `fix/…`, `docs/…`.
2. Commits convencionales (`feat:`, `fix:`, `docs:`, `test:`, `chore:`).
3. `scripts/verificar.sh` en verde antes del PR; el resumen va en su descripción. No hay flujos de GitHub Actions ([ADR-0001](docs/adr/0001-puerta-de-calidad-local.md)).
4. Las versiones salen de `main` con `scripts/publicar.sh X.Y.Z`.

## Reglas que no se negocian

- `juego/nucleo` no conoce ni la pantalla ni la red.
- Todo cambio de reglas lleva su prueba y se refleja en `docs/reglas.md`.
- Ningún móvil recibe información que su jugador no deba ver.
- Arte, textos y sonido originales o con licencia compatible y citada.
- Las claves de firma nunca entran en el repositorio.
