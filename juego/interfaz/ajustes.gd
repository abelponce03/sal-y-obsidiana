extends Node
## Preferencias de este dispositivo.

const RUTA := "user://ajustes.cfg"

var nombre := "Navegante"
var id := ""
var musica := true
var efectos := true
var calidad := 1        # 0 ligera, 1 completa
var _c := ConfigFile.new()


func _ready() -> void:
	_c.load(RUTA)
	nombre = _c.get_value("yo", "nombre", nombre)
	id = _c.get_value("yo", "id", "")
	musica = _c.get_value("sonido", "musica", true)
	efectos = _c.get_value("sonido", "efectos", true)
	calidad = _c.get_value("imagen", "calidad", 1)
	if id == "":
		id = Crypto.new().generate_random_bytes(12).hex_encode()
		guardar()


func guardar() -> void:
	_c.set_value("yo", "nombre", nombre)
	_c.set_value("yo", "id", id)
	_c.set_value("sonido", "musica", musica)
	_c.set_value("sonido", "efectos", efectos)
	_c.set_value("imagen", "calidad", calidad)
	_c.save(RUTA)
