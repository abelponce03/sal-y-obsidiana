extends Node
## Preferencias de este dispositivo.

const RUTA := "user://ajustes.cfg"

var nombre := "Navegante"
var id := ""
var musica := true
var efectos := true
var calidad := 2          # ver Isla.aplicar_calidad
var calidad_auto := true  # se ajusta sola a lo que aguante el dispositivo
var _c := ConfigFile.new()


func _ready() -> void:
	_c.load(RUTA)
	nombre = _c.get_value("yo", "nombre", nombre)
	id = _c.get_value("yo", "id", "")
	musica = _c.get_value("sonido", "musica", true)
	efectos = _c.get_value("sonido", "efectos", true)
	calidad = _c.get_value("imagen", "nivel", 2)
	calidad_auto = _c.get_value("imagen", "auto", true)
	if id == "":
		id = Crypto.new().generate_random_bytes(12).hex_encode()
		guardar()


func guardar() -> void:
	_c.set_value("yo", "nombre", nombre)
	_c.set_value("yo", "id", id)
	_c.set_value("sonido", "musica", musica)
	_c.set_value("sonido", "efectos", efectos)
	_c.set_value("imagen", "nivel", calidad)
	_c.set_value("imagen", "auto", calidad_auto)
	_c.save(RUTA)
