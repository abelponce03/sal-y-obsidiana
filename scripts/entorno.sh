# Rutas de las herramientas; se carga desde los demás scripts. Cada una se puede cambiar con su variable.
export ANDROID_HOME="${ANDROID_HOME:-$HOME/Android/Sdk}"
GODOT="${GODOT:-$HOME/dev-tools/godot/godot}"
PLANTILLA="${PLANTILLA:-$HOME/dev-tools/godot/android_release.apk}"
FIRMA="${SAL_FIRMA:-$HOME/.config/sal-y-obsidiana/firma.properties}"
BT="$(find "$ANDROID_HOME/build-tools" -mindepth 1 -maxdepth 1 | sort -V | tail -1)"
ADB=("$ANDROID_HOME/platform-tools/adb" -P "${ADB_PUERTO:-5037}")
