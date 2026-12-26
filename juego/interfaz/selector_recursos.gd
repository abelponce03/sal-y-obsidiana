extends HBoxContainer
## Cinco recursos con − y +. Sirve para descartar, comerciar y elegir.

const Estilo := preload("res://interfaz/estilo.gd")
signal cambiado

var valor := [0, 0, 0, 0, 0]
var tope := [99, 99, 99, 99, 99]
var total_max := 99
var _num: Array[Label] = []
var _mas: Array[Button] = []
var _menos: Array[Button] = []


func preparar(topes: Array, maximo := 99, notas: Array = []) -> Control:
	tope = topes
	total_max = maximo
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", 14)
	for k in 5:
		var n := Estilo.texto("0", 30, Estilo.PAPEL, 800)
		n.custom_minimum_size.x = 34
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_num.append(n)
		var menos := Estilo.boton("−", _sumar.bind(k, -1), Estilo.MAR2)
		var mas := Estilo.boton("+", _sumar.bind(k, 1), Estilo.TURQUESA)
		for b: Button in [menos, mas]:
			b.custom_minimum_size = Vector2(58, 58)
		_menos.append(menos)
		_mas.append(mas)
		var cab := Estilo.fila([Estilo.imagen(Estilo.ICONO_REC[k], 46), n], 4)
		cab.alignment = BoxContainer.ALIGNMENT_CENTER
		var col := Estilo.columna([cab, Estilo.fila([menos, mas], 6)], 6)
		if not notas.is_empty():
			var t := Estilo.texto(notas[k], 18, Estilo.TENUE)
			t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			col.add_child(t)
		add_child(col)
	_pintar()
	return self


func _sumar(k: int, d: int) -> void:
	valor[k] = clampi(valor[k] + d, 0, tope[k])
	_pintar()
	cambiado.emit()


func total() -> int:
	return valor[0] + valor[1] + valor[2] + valor[3] + valor[4]


func _pintar() -> void:
	for k in 5:
		_num[k].text = str(valor[k])
		_num[k].add_theme_color_override("font_color", Estilo.ORO if valor[k] > 0 else Estilo.TENUE)
		_menos[k].disabled = valor[k] == 0
		_mas[k].disabled = valor[k] >= tope[k] or total() >= total_max
