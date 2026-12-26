# 0002. Godot 4.8 y arte generado desde el repositorio

**Decisión.** El juego usa Godot 4.8 con el render de compatibilidad (OpenGL ES 3). Los modelos se describen en texto (`arte/modelos/*.sculta`) y los iconos y sonidos los escriben los scripts de `scripts/`. `scripts/hornear.gd` deja en `juego/horneado` lo que sería lento calcular en el móvil.

**Por qué.** Exporta el APK sin Gradle, trae 3D, sonido y red, y todo el arte es propio y se regenera sin archivos binarios de origen.

**Consecuencia.** Tras cambiar un modelo, una forma de isla o los colores de jugador hay que ejecutar `scripts/generar_modelos.sh`.
