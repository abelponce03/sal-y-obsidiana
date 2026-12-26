extends Node
## Lo primero que se ejecuta: carga el parche instalado, si es auténtico y encaja con este APK.
## Este archivo NO se puede cambiar con un parche. Debe seguir siendo pequeño y no depender de nada más.

## Número del APK. Un parche solo sirve para el APK contra el que se hizo.
const BASE := 2
const META := "user://parche.json"
const PCK := "user://parche.pck"
const INTENTOS := "user://parche.intentos"
const CLAVE := """-----BEGIN PUBLIC KEY-----
MIIBojANBgkqhkiG9w0BAQEFAAOCAY8AMIIBigKCAYEA0N++V+f393hvJBjO8RK1
Fy5YAlvFzjvvhwZ8mId6ukl+s0ZkPzmADuDAnAEL7hjeDefE5Gy8ysiE5iqt9xHT
uBSf8eUvhljq+y990lqLaALOP8C2sxNhbRj1GFDntsMvHNZxs9bAH4yMFxeHT2eA
1uuQfggE9/HIxY4BK4miwXJWx3ODF5T5G/QbmwQMkmsf5FyQ1pPHDc+zn6TrPf91
OHWvgwJLF6MESAKJpFabPsHNdvuexH08LKzBV57Zn7P1+fhThtC8HPOnBpmN5qJg
VmyhvrU5crUR0OQtQq8wmXbBglEqCID5CwdfYEbIMgj+QQeZO6ei99i2f3ZnU+RX
ESMx8ToER+P8gs3uveCrqPn8SDr3OEI3buk1OBsoVBAXLQqukATiuEfgPOgceXUW
1AioKhJWLxg5ZDy7ePAumvaftvVFJIy0kXrUWjQ4UXsJh0kCevIMCXvnBCGaifby
sPzp1QUmobL8FFUyp4WWBbqdS1VwrsAW42XvgNL3sJH3AgMBAAE=
-----END PUBLIC KEY-----
"""

var parche := {}   # cabecera del parche cargado; vacío si se ejecuta el APK tal cual


func _init() -> void:
	if OS.has_feature("editor") or not FileAccess.file_exists(META):
		return
	# Si el parche impide llegar al menú dos veces seguidas, se descarta y se vuelve al APK.
	var intentos := int(FileAccess.get_file_as_string(INTENTOS)) if FileAccess.file_exists(INTENTOS) else 0
	var m := leer_meta(FileAccess.get_file_as_string(META))
	if intentos >= 2 or m.is_empty() or int(m.base) != BASE or not pck_correcto(m, FileAccess.get_file_as_bytes(PCK)):
		descartar()
		return
	_anotar(intentos + 1)
	if ProjectSettings.load_resource_pack(PCK, true):
		parche = m


func _anotar(n: int) -> void:
	var f := FileAccess.open(INTENTOS, FileAccess.WRITE)
	if f:
		f.store_string(str(n))


## El menú ha llegado a verse: el parche funciona.
func confirmar() -> void:
	if FileAccess.file_exists(INTENTOS):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(INTENTOS))


static func descartar() -> void:
	for r: String in [META, PCK, INTENTOS]:
		if FileAccess.file_exists(r):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(r))


## Texto {cabecera, firma} -> cabecera {numero, nombre, base, tam, sha256}, o vacío si la firma no es nuestra.
static func leer_meta(texto: String, clave := CLAVE) -> Dictionary:
	var j := JSON.new()
	if texto.length() > 8192 or j.parse(texto) != OK or typeof(j.data) != TYPE_DICTIONARY:
		return {}
	var cab: Variant = j.data.get("cabecera")
	var firma: Variant = j.data.get("firma")
	if typeof(cab) != TYPE_STRING or typeof(firma) != TYPE_STRING:
		return {}
	var k := CryptoKey.new()
	if k.load_from_string(clave, true) != OK:
		return {}
	if not Crypto.new().verify(HashingContext.HASH_SHA256, cab.sha256_buffer(), Marshalls.base64_to_raw(firma), k):
		return {}
	var c := JSON.new()
	if c.parse(cab) != OK or typeof(c.data) != TYPE_DICTIONARY or not c.data.has_all(["numero", "nombre", "base", "tam", "sha256"]):
		return {}
	return c.data


static func pck_correcto(m: Dictionary, datos: PackedByteArray) -> bool:
	if datos.size() != int(m.tam) or datos.is_empty():
		return false
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(datos)
	return h.finish().hex_encode() == m.sha256
