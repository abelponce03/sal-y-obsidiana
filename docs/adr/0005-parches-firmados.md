# 0005. Actualizar con parches firmados

**Decisión.** El APK se publica rara vez. Las demás versiones son un parche de Godot (`--export-patch`) con solo los archivos cambiados. Se obtiene de otro móvil por la wifi o de GitHub si se pide.

**Por qué.** De los 27 MB, unos 23 son el motor y no cambian. Un ensayo con un cambio de texto y versión ocupó 14 KB.

**Seguridad.** Un parche es código. `arranque.gd`, que va en el APK y ningún parche puede cambiar, exige una firma RSA nuestra, el tamaño y el SHA-256, tanto al recibirlo como en cada arranque. No admite volver a versiones anteriores.

**Si un parche sale mal.** Tras dos arranques sin llegar al menú se descarta y el juego vuelve al APK.

**Consecuencia.** `arranque.gd` y `project.godot` solo cambian con un APK nuevo y otra `BASE`; `publicar.sh` lo comprueba.
