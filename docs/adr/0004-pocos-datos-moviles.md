# 0004. Publicar gastando pocos datos móviles

**Decisión.** Desde la 0.1.1 el APK lleva solo código de 64 bits (`arm64-v8a`): baja de 50,5 a 27 MB. `scripts/publicar.sh` no sube nada que pase de 30 MB. Las versiones agrupan cambios.

**Por qué.** Se publica y se descarga con datos móviles. Casi todo el APK es el motor, y venía dos veces.

**Consecuencia.** No se instala en móviles de solo 32 bits. Si hiciera falta para alguien, se compila aparte activando `armeabi-v7a` en `juego/export_presets.cfg`, y se le pasa por cable.
