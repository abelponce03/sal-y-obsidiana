# 0001. Pruebas locales, sin GitHub Actions

**Decisión.** Todo se comprueba en el equipo de desarrollo con `scripts/verificar.sh`. El repositorio no tiene flujos de trabajo. Las versiones se publican con `scripts/publicar.sh`, que exige la verificación en verde, crea la etiqueta y sube el APK al Release.

**Consecuencia.** GitHub no muestra comprobaciones en los PR: cada PR indica en su descripción qué se ejecutó y con qué resultado.
