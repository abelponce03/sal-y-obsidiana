extends Node
## Una partida en pantalla: une el tablero 3D, la interfaz y la sesión.

const Partida := preload("res://nucleo/partida.gd")
const Tablero := preload("res://nucleo/tablero.gd")
const Cerebro := preload("res://ia/cerebro.gd")
const Isla := preload("res://escenas/isla.gd")
const Estilo := preload("res://interfaz/estilo.gd")
const Ventana := preload("res://interfaz/ventana.gd")
const Selector := preload("res://interfaz/selector_recursos.gd")
const Ayuda := preload("res://interfaz/ayuda.gd")

signal salir

var isla := Isla.new()
var p: Partida
var yo := 0

var _cola: Array = []
var _ocupada := false
var _modo := ""                  # sitio que se está eligiendo: "", sendero, aldea, faro
var _enviada := false            # hay una orden de camino: no se manda otra
var _capa := CanvasLayer.new()
var _raiz := Control.new()
var _aviso := Label.new()
var _panel_aviso := PanelContainer.new()
var _rivales := VBoxContainer.new()
var _mano := HBoxContainer.new()
var _acciones := VBoxContainer.new()
var _cartas_rec: Array = []      # [{panel, num}]
var _paneles := {}               # jugador -> panel
var _b_principal: Button
var _b_construir := {}
var _b_cartas: Button
var _b_comercio: Button
var _clima := Label.new()
var _ventana: Control
var _nota: Control


func _ready() -> void:
	add_child(isla)
	add_child(_capa)
	_raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	_raiz.theme = Estilo.tema()
	_raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_capa.add_child(_raiz)
	_montar_interfaz()
	isla.sitio_tocado.connect(_sitio)
	isla.recursos_volando.connect(_volar)
	Sesion.sucesos_recibidos.connect(_recibir)
	Sesion.orden_rechazada.connect(_rechazada)
	Sesion.sala_cambiada.connect(_refrescar)
	Sesion.conexion_cambiada.connect(_conexion)
	empezar()


func empezar() -> void:
	yo = Sesion.yo
	_cola.clear()
	isla.montar(Sesion.ultima_vista)
	p = isla.p
	_hacer_rivales()
	_refrescar()
	_preparar()


func ordenar(o: Dictionary) -> void:
	if _enviada:
		return
	_enviada = true
	_modo = ""
	isla.limpiar_marcas()
	Sesion.ordenar(o)


func _conexion(bien: bool) -> void:
	if bien:
		nota("Conexión recuperada")
		return
	var v := Ventana.new("Se cortó la wifi", 520)
	v.cuerpo.add_child(_centrado("Reconectando… Mientras tanto, la IA juega por ti."))
	v.botones([Estilo.boton("Salir", func() -> void: salir.emit(), Estilo.MAR2)])
	_abrir(v, "red")


func _rechazada(motivo: String) -> void:
	_enviada = false
	nota(motivo)
	Sonido.tocar("error")
	_preparar()


# ------------------------------------------------------------------ sucesos

func _recibir(sucesos: Array, vista: Dictionary) -> void:
	_cola.append([sucesos, vista])
	if not _ocupada:
		_vaciar()


func _vaciar() -> void:
	_ocupada = true
	isla.limpiar_marcas()
	while not _cola.is_empty():
		if _cola.size() > 8:
			# Se vuelve de una pausa larga: mejor ponerse al día de golpe.
			isla.montar(_cola[-1][1])
			_cola.clear()
			break
		var lote: Array = _cola.pop_front()
		var antes := isla.p.turno
		isla.p.de_dic(lote[1])
		_acciones.modulate.a = 0.5 if isla.p.turno != yo else 1.0
		for s: Dictionary in lote[0]:
			_contar_suceso(s)
			await isla.animar(s)
			if not is_inside_tree():
				return
		_refrescar()
		if antes != p.turno and p.turno == yo and p.fase != Partida.FIN:
			Sonido.tocar("turno")
	_ocupada = false
	_enviada = false
	_preparar()


func _nombre(j: int) -> String:
	return "Tú" if j == yo else str(p.jugadores[j].nombre)


func _verbo(j: int, tu: String, el: String) -> String:
	return "%s %s" % [_nombre(j), tu if j == yo else el]


static func lista_rec(r: Array) -> String:
	var t: Array = []
	for k in 5:
		if r[k] > 0:
			t.append("%d %s" % [r[k], Tablero.RECURSOS[k].to_lower()])
	return ", ".join(t)


func _contar_suceso(s: Dictionary) -> void:
	match s.t:
		"dados": decir("%s un %d" % [_verbo(s.j, "sacas", "saca"), s.a + s.b])
		"produccion":
			if s.reparto.is_empty() and s.total > 0:
				decir("Nadie produce con el %d" % s.total)
		"calor": decir("El volcán se calienta: %d de %d" % [s.calor, Partida.CALOR_ERUPCION])
		"erupcion": decir("¡Erupción! La ceniza fertiliza dos losetas")
		"deriva": decir("¡Dobles! La tormenta deriva con el viento")
		"tormenta": decir(_verbo(s.j, "llevas la tormenta", "lleva la tormenta"))
		"rescate":
			Sonido.tocar("carta")
			var que: String = "un recurso" if not s.has("rec") else Tablero.RECURSOS[s.rec].to_lower()
			if s.de == yo:
				nota("%s te quita %s" % [_nombre(s.j), que])
			else:
				decir("%s %s a %s" % [_verbo(s.j, "rescatas", "rescata"), que, p.jugadores[s.de].nombre])
		"descarte": decir("%s %d" % [_verbo(s.j, "descartas", "descarta"), s.n])
		"sendero": decir(_verbo(s.j, "abres un sendero", "abre un sendero"))
		"aldea": decir(_verbo(s.j, "levantas una aldea", "levanta una aldea"))
		"faro": decir(_verbo(s.j, "enciendes un faro", "enciende un faro"))
		"hallazgo":
			Sonido.tocar("carta")
			if s.has("carta"):
				nota("Hallazgo: %s" % Partida.CARTAS[s.carta])
			else:
				decir("%s compra un hallazgo" % _nombre(s.j))
		"carta":
			Sonido.tocar("carta")
			_ensenar_carta(s)
		"marea": decir("%s %s" % [_verbo(s.j, "tomas", "toma"), lista_rec(s.rec)])
		"tributo": decir("%s %d de %s" % [_verbo(s.j, "recibes", "recibe"), s.pagan.size(), Tablero.RECURSOS[s.rec].to_lower()])
		"mercado":
			Sonido.tocar("trato")
			decir("%s %d de %s por 1 de %s" % [_verbo(s.j, "cambias", "cambia"), s.n, Tablero.RECURSOS[s.da].to_lower(), Tablero.RECURSOS[s.pide].to_lower()])
		"trato":
			Sonido.tocar("trato")
			decir("Trato: %s da %s y %s da %s" % [_nombre(s.j), lista_rec(s.da), _nombre(s.con), lista_rec(s.pide)])
		"ruta":
			if s.j >= 0:
				nota("%s la Gran Ruta (%d)" % [_verbo(s.j, "consigues", "consigue"), s.n])
		"cartografia":
			if s.j >= 0:
				nota("%s el honor de Cartografía (%d losetas)" % [_verbo(s.j, "consigues", "consigue"), s.n])


func _ensenar_carta(s: Dictionary) -> void:
	decir("%s «%s»" % [_verbo(s.j, "juegas", "juega"), Partida.CARTAS[s.carta]])
	var c := _carta_grande(s.carta)
	_raiz.add_child(c)
	c.position = (_raiz.size - c.custom_minimum_size) / 2.0
	c.pivot_offset = c.custom_minimum_size / 2.0
	c.scale = Vector2(0.1, 1.0)
	var tw := create_tween()
	tw.tween_property(c, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.9)
	tw.tween_property(c, "modulate:a", 0.0, 0.25)
	tw.tween_callback(c.queue_free)


func _carta_grande(carta: int) -> PanelContainer:
	var c := PanelContainer.new()
	c.custom_minimum_size = Vector2(210, 270)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_theme_stylebox_override("panel", Estilo.caja(Estilo.PAPEL, 18, 14, Estilo.ORO, 5))
	var t := Estilo.texto(Partida.CARTAS[carta], 23, Estilo.TINTA, 800)
	var d := Estilo.texto(Estilo.TEXTO_CARTA[carta], 18, Estilo.TINTA, 500)
	for l: Label in [t, d]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 176
	c.add_child(Estilo.columna([t, Estilo.imagen(Estilo.ICONO_CARTA[carta], 96), d], 8))
	return c


# ------------------------------------------------------------------ interfaz fija

func _montar_interfaz() -> void:
	var m := Estilo.margen_seguro(get_viewport())
	var marco := MarginContainer.new()
	marco.set_anchors_preset(Control.PRESET_FULL_RECT)
	marco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marco.add_theme_constant_override("margin_left", int(m.x))
	marco.add_theme_constant_override("margin_top", int(m.y))
	marco.add_theme_constant_override("margin_right", int(m.z))
	marco.add_theme_constant_override("margin_bottom", int(m.w))
	_raiz.add_child(marco)
	var zona := Control.new()
	zona.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marco.add_child(zona)

	_rivales.add_theme_constant_override("separation", 8)
	zona.add_child(_rivales)

	_panel_aviso.add_theme_stylebox_override("panel", Estilo.caja(Color(Estilo.MAR, 0.88), 20, 10))
	_panel_aviso.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_aviso.add_theme_font_override("font", Estilo.fuente(700))
	_aviso.add_theme_font_size_override("font_size", 26)
	_aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_aviso.custom_minimum_size.x = 380
	_panel_aviso.add_child(_aviso)
	_anclar(_panel_aviso, Control.PRESET_CENTER_TOP, zona)

	var sup := Estilo.fila([_mini("ayuda", func() -> void: _abrir(Ayuda.new())), _mini("centrar", isla.recentrar), _mini("menu", _menu)], 8)
	_anclar(sup, Control.PRESET_TOP_RIGHT, zona)

	_clima.add_theme_font_size_override("font_size", 20)
	var clima := PanelContainer.new()
	clima.add_theme_stylebox_override("panel", Estilo.caja(Color(Estilo.MAR, 0.80), 14, 8))
	clima.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clima.add_child(Estilo.fila([Estilo.imagen("volcan", 30), _clima], 6))
	_anclar(clima, Control.PRESET_BOTTOM_LEFT, zona)

	_mano.add_theme_constant_override("separation", 8)
	for k in 5:
		var pan := PanelContainer.new()
		pan.add_theme_stylebox_override("panel", Estilo.caja(Estilo.PAPEL, 14, 6, Estilo.PAPEL2, 3))
		pan.custom_minimum_size = Vector2(76, 94)
		var num := Estilo.texto("0", 28, Estilo.TINTA, 800)
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pan.add_child(Estilo.columna([Estilo.imagen(Estilo.ICONO_REC[k], 46), num], 0))
		pan.tooltip_text = Tablero.RECURSOS[k]
		_mano.add_child(pan)
		_cartas_rec.append({"panel": pan, "num": num})
	_b_cartas = Estilo.boton("0", _ver_cartas, Estilo.TURQUESA, "hallazgo")
	_b_cartas.custom_minimum_size = Vector2(96, 94)
	_mano.add_child(_b_cartas)
	_anclar(_mano, Control.PRESET_CENTER_BOTTOM, zona)

	_acciones.add_theme_constant_override("separation", 8)
	_acciones.alignment = BoxContainer.ALIGNMENT_END
	for x: Array in [["sendero", "Sendero", Partida.COSTE_SENDERO], ["aldea", "Aldea", Partida.COSTE_ALDEA],
			["faro", "Faro", Partida.COSTE_FARO], ["hallazgo", "Hallazgo", Partida.COSTE_HALLAZGO]]:
		var b := _boton_construir(x[0], x[1], x[2])
		_b_construir[x[0]] = {"b": b, "coste": x[2]}
		_acciones.add_child(b)
	_b_comercio = Estilo.boton("Comerciar", _comerciar, Estilo.TURQUESA, "comercio")
	_acciones.add_child(_b_comercio)
	_b_principal = Estilo.boton("Lanzar", _principal, Estilo.CORAL, "dado")
	_b_principal.custom_minimum_size = Vector2(216, 84)
	_b_principal.add_theme_font_size_override("font_size", 28)
	_acciones.add_child(_b_principal)
	_anclar(_acciones, Control.PRESET_BOTTOM_RIGHT, zona)


func _anclar(c: Control, donde: Control.LayoutPreset, padre: Control) -> void:
	padre.add_child(c)
	c.set_anchors_and_offsets_preset(donde)
	c.grow_horizontal = {Control.PRESET_CENTER_TOP: Control.GROW_DIRECTION_BOTH, Control.PRESET_CENTER_BOTTOM: Control.GROW_DIRECTION_BOTH,
		Control.PRESET_BOTTOM_LEFT: Control.GROW_DIRECTION_END}.get(donde, Control.GROW_DIRECTION_BEGIN)
	c.grow_vertical = Control.GROW_DIRECTION_END if donde in [Control.PRESET_CENTER_TOP, Control.PRESET_TOP_RIGHT] else Control.GROW_DIRECTION_BEGIN


func _mini(ic: String, f: Callable) -> Button:
	var b := Estilo.boton("", f, Estilo.MAR2, ic)
	b.custom_minimum_size = Vector2(66, 62)
	b.add_theme_constant_override("icon_max_width", 28)
	return b


func _boton_construir(clase: String, titulo: String, coste: Array) -> Button:
	var b := Estilo.boton("", _construir.bind(clase), Estilo.PAPEL)
	b.custom_minimum_size = Vector2(216, 68)
	var costes := HBoxContainer.new()
	costes.add_theme_constant_override("separation", 1)
	for k in 5:
		for n: int in coste[k]:
			costes.add_child(Estilo.imagen(Estilo.ICONO_REC[k], 25))
	var f := Estilo.fila([Estilo.imagen(clase, 42), Estilo.columna([Estilo.texto(titulo, 21, Estilo.TINTA, 700), costes], 0)], 10)
	f.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	f.offset_left = 12
	f.offset_bottom = -5
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for h in f.get_children():
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_child(f)
	return b


func _hacer_rivales() -> void:
	for h in _rivales.get_children():
		h.queue_free()
	_paneles = {}
	# En orden de juego, empezando por mí.
	for i in p.jugadores.size():
		var j := (yo + i) % p.jugadores.size()
		var pan := PanelContainer.new()
		pan.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pan.custom_minimum_size.x = 236
		_rivales.add_child(pan)
		_paneles[j] = pan


func _pintar_jugador(j: int) -> void:
	var pan: PanelContainer = _paneles[j]
	for h in pan.get_children():
		pan.remove_child(h)
		h.queue_free()
	var le_toca := j in p.pendientes()
	pan.add_theme_stylebox_override("panel", Estilo.caja(Color(Estilo.MAR, 0.92), 16, 9, Estilo.ORO if le_toca else Estilo.JUGADOR[j], 5 if le_toca else 3))
	var x: Dictionary = p.jugadores[j]
	var ficha := Panel.new()
	ficha.custom_minimum_size = Vector2(22, 22)
	ficha.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ficha.add_theme_stylebox_override("panel", Estilo.caja(Estilo.JUGADOR[j], 11, 0, Estilo.PAPEL, 2))
	var nombre := Estilo.texto(_nombre(j), 21, Estilo.PAPEL, 700)
	nombre.clip_text = true
	nombre.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nombre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pts := p.puntos(j) if j == yo or p.fase == Partida.FIN else p.puntos_publicos(j)
	var arriba := Estilo.fila([ficha, nombre, Estilo.imagen("punto", 24), Estilo.texto(str(pts), 25, Estilo.ORO, 800)], 6)
	var abajo := Estilo.fila([Estilo.imagen("mano", 25), Estilo.texto(str(x.n_rec), 19, Estilo.CORAL if x.n_rec > Partida.TOPE_MANO else Estilo.PAPEL),
		Estilo.imagen("hallazgo", 25), Estilo.texto(str(x.n_cartas), 19)], 5)
	if p.ruta == j:
		abajo.add_child(Estilo.imagen("ruta", 28))
	if p.cartografo == j:
		abajo.add_child(Estilo.imagen("mapa", 28))
	if j < Sesion.asientos.size() and Sesion.asientos[j].ausente:
		abajo.add_child(Estilo.texto("ausente", 17, Estilo.CORAL))
	pan.add_child(Estilo.columna([arriba, abajo], 2))


func _refrescar() -> void:
	if p == null or p.jugadores.is_empty():
		return
	for j: int in _paneles:
		_pintar_jugador(j)
	var mio: Dictionary = p.jugadores[yo]
	for k in 5:
		_cartas_rec[k].num.text = str(mio.rec[k])
		_cartas_rec[k].panel.modulate = Color.WHITE if mio.rec[k] > 0 else Color(0.72, 0.76, 0.76)
	_b_cartas.text = str(mio.n_cartas)
	_clima.text = "%d/%d" % [p.calor, Partida.CALOR_ERUPCION] if p.con_volcan else "en calma"
	var mi_turno := p.turno == yo and p.fase == Partida.TURNO and p.gratis == 0
	_acciones.modulate.a = 1.0
	for clase: String in _b_construir:
		var x: Dictionary = _b_construir[clase]
		x.b.visible = p.fase != Partida.COLOCAR
		x.b.modulate = Color.WHITE if mi_turno and _falta_para(clase) == "" else Color(0.60, 0.66, 0.68)
	_b_comercio.visible = p.fase != Partida.COLOCAR
	_b_comercio.disabled = not mi_turno
	var lanza := p.turno == yo and p.fase == Partida.LANZAR
	_b_principal.visible = p.fase != Partida.COLOCAR
	_b_principal.disabled = not (lanza or (p.turno == yo and p.fase == Partida.TURNO))
	_b_principal.text = "Terminar" if p.turno == yo and p.fase == Partida.TURNO else "Lanzar"
	_b_principal.icon = Estilo.icono("fin" if _b_principal.text == "Terminar" else "dado")


## Motivo por el que no se puede construir, o cadena vacía.
func _falta_para(clase: String) -> String:
	var coste: Array = _b_construir[clase].coste
	if clase == "hallazgo" and p.n_mazo == 0:
		return "No quedan hallazgos"
	if clase == "sendero" and p.senderos_posibles(yo).is_empty():
		return "No tienes dónde poner otro sendero"
	if clase == "aldea" and p.cuantas(yo, 1) >= Partida.MAX_ALDEAS:
		return "Ya tienes %d aldeas: convierte alguna en faro" % Partida.MAX_ALDEAS
	if clase == "aldea" and p.aldeas_posibles(yo).is_empty():
		return "Alarga tus senderos hasta un cruce libre"
	if clase == "faro" and p.faros_posibles(yo).is_empty():
		return "Un faro sustituye a una aldea tuya"
	var f := [0, 0, 0, 0, 0]
	for k in 5:
		f[k] = maxi(0, coste[k] - p.jugadores[yo].rec[k])
	return "" if Partida.suma(f) == 0 else "Te falta %s" % lista_rec(f)


func decir(t: String) -> void:
	_aviso.text = t
	_panel_aviso.pivot_offset = _panel_aviso.size / 2.0
	_panel_aviso.scale = Vector2(1.06, 1.06)
	create_tween().tween_property(_panel_aviso, "scale", Vector2.ONE, 0.18)


## Mensaje breve en el centro, para lo que no debe pasar desapercibido.
func nota(t: String) -> void:
	if is_instance_valid(_nota):
		_nota.queue_free()
	var pan := PanelContainer.new()
	pan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pan.add_theme_stylebox_override("panel", Estilo.caja(Estilo.ORO, 18, 14))
	pan.add_child(Estilo.texto(t, 25, Estilo.TINTA, 700))
	_nota = pan
	_raiz.add_child(pan)
	pan.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	pan.grow_horizontal = Control.GROW_DIRECTION_BOTH
	pan.position.y = 84
	var tw := pan.create_tween()
	tw.tween_interval(2.2)
	tw.tween_property(pan, "modulate:a", 0.0, 0.4)
	tw.tween_callback(pan.queue_free)


func _volar(desde: Vector3, j: int, rec: int, n: int) -> void:
	var ini := isla.camara.unproject_position(desde)
	var destino: Control = _cartas_rec[rec].panel if j == yo else _paneles[j]
	var fin := destino.global_position + destino.size / 2.0 - Vector2(26, 26)
	for k in n:
		var i := Estilo.imagen(Estilo.ICONO_REC[rec], 52)
		i.position = ini - Vector2(26, 26)
		i.scale = Vector2.ZERO
		i.pivot_offset = Vector2(26, 26)
		_raiz.add_child(i)
		var tw := i.create_tween()
		tw.tween_interval(0.10 * k)
		tw.tween_property(i, "scale", Vector2.ONE * 1.15, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(i, "position", fin, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(i, "scale", Vector2.ZERO, 0.12)
		tw.tween_callback(i.queue_free)


# ------------------------------------------------------------------ qué me toca hacer

func _cerrar_ventana(clase := "") -> void:
	if is_instance_valid(_ventana) and (clase == "" or _ventana.clase == clase):
		_ventana.cerrar()
		_ventana = null


func _abrir(v: Control, clase := "") -> void:
	_cerrar_ventana()
	v.clase = clase
	_ventana = v
	_raiz.add_child(v)


func _preparar() -> void:
	if _ocupada:
		return
	isla.limpiar_marcas()
	_refrescar()
	if p.oferta.is_empty():
		_cerrar_ventana("oferta")
	if p.fase == Partida.FIN:
		_final()
		return
	if p.fase == Partida.DESCARTAR and p.por_descartar.has(yo):
		_descartar()
		return
	if not p.oferta.is_empty():
		_ver_oferta()
		return
	if p.turno != yo:
		var j: int = p.pendientes()[0]
		decir("%s está pensando…" % p.jugadores[j].nombre if p.fase != Partida.DESCARTAR else "%s tiene que descartar" % p.jugadores[j].nombre)
		return
	match p.fase:
		Partida.COLOCAR:
			if p.ultimo_cruce < 0:
				decir("Elige dónde levantar tu aldea")
				isla.marcar("cruce", p.aldeas_posibles(yo), Estilo.JUGADOR[yo])
			else:
				decir("Ahora, un sendero junto a ella")
				isla.marcar("borde", p.senderos_posibles(yo), Estilo.JUGADOR[yo])
		Partida.LANZAR:
			decir("Te toca: lanza los dados")
			_latir(_b_principal)
		Partida.TORMENTA:
			decir("Elige adónde llevar la tormenta")
			isla.marcar("loseta", range(p.tablero.losetas.size()).filter(func(l: int) -> bool: return l != p.tormenta), Estilo.ORO)
		Partida.TURNO:
			if p.gratis > 0:
				decir("Coloca un sendero gratis (%d)" % p.gratis)
				isla.marcar("borde", p.senderos_posibles(yo), Estilo.JUGADOR[yo])
			else:
				decir("Construye, comercia o termina")


func _latir(b: Control) -> void:
	b.pivot_offset = b.size / 2.0
	var tw := b.create_tween().set_loops(2)
	tw.tween_property(b, "scale", Vector2.ONE * 1.08, 0.18)
	tw.tween_property(b, "scale", Vector2.ONE, 0.22)


func _principal() -> void:
	if _ocupada:
		return
	if p.fase == Partida.LANZAR:
		ordenar({"t": "lanzar"})
	elif p.fase == Partida.TURNO:
		ordenar({"t": "terminar"})


func _construir(clase: String) -> void:
	if _ocupada or p.turno != yo or p.fase != Partida.TURNO:
		nota("Espera a tu turno" if p.turno != yo else "Lanza primero los dados")
		return
	if p.gratis > 0:
		nota("Coloca antes tus senderos gratis")
		return
	var falta := _falta_para(clase)
	if falta != "":
		nota(falta)
		return
	if clase == "hallazgo":
		ordenar({"t": "hallazgo"})
		return
	if _modo == clase:
		_modo = ""
		_preparar()
		return
	_modo = clase
	match clase:
		"sendero": isla.marcar("borde", p.senderos_posibles(yo), Estilo.JUGADOR[yo])
		"aldea": isla.marcar("cruce", p.aldeas_posibles(yo), Estilo.JUGADOR[yo])
		"faro": isla.marcar("faro", p.faros_posibles(yo), Estilo.ORO)
	decir("Toca un sitio marcado, o el botón otra vez para cancelar")


func _sitio(clase: String, i: int) -> void:
	if _ocupada:
		return
	match clase:
		"cruce": ordenar({"t": "aldea", "c": i})
		"faro": ordenar({"t": "faro", "c": i})
		"borde": ordenar({"t": "sendero", "e": i})
		"loseta":
			var v := p.victimas(yo, i)
			if v.size() < 2:
				ordenar({"t": "tormenta", "loseta": i, "de": v[0] if v.size() == 1 else -1})
				return
			var ven := Ventana.new("¿A quién le rescatas un recurso?")
			var lista: Array = []
			for j: int in v:
				var b := Estilo.boton("%s (%d)" % [p.jugadores[j].nombre, p.jugadores[j].n_rec], func() -> void:
					_cerrar_ventana()
					ordenar({"t": "tormenta", "loseta": i, "de": j}))
				lista.append(Estilo.pintar_boton(b, Estilo.JUGADOR[j], Estilo.TINTA if j == 2 else Estilo.PAPEL))
			ven.botones(lista)
			_abrir(ven)


# ------------------------------------------------------------------ ventanas

func _descartar() -> void:
	if is_instance_valid(_ventana) and _ventana.clase == "descartar":
		return
	var n: int = p.por_descartar[yo]
	var v := Ventana.new("Tienes demasiado: descarta %d" % n)
	var s := Selector.new()
	v.cuerpo.add_child(s.preparar(p.jugadores[yo].rec, n))
	var b := Estilo.boton("Descartar", func() -> void:
		_cerrar_ventana()
		ordenar({"t": "descartar", "rec": s.valor}), Estilo.CORAL)
	b.disabled = true
	s.cambiado.connect(func() -> void: b.disabled = s.total() != n)
	v.botones([b])
	_abrir(v, "descartar")


func _comerciar() -> void:
	if _ocupada or p.fase != Partida.TURNO or p.turno != yo:
		return
	var v := Ventana.new("Comerciar")
	var tasas := p.tasas(yo)
	var da := Selector.new()
	var pide := Selector.new()
	v.cuerpo.add_child(Estilo.texto("Das (debajo, lo que pide el mercado por 1)", 21, Estilo.ORO))
	v.cuerpo.add_child(da.preparar(p.jugadores[yo].rec, 99, tasas.map(func(t: int) -> String: return "%d por 1" % t)))
	v.cuerpo.add_child(Estilo.texto("Pides", 21, Estilo.ORO))
	v.cuerpo.add_child(pide.preparar([9, 9, 9, 9, 9]))
	var mercado := Estilo.boton("Al mercado", func() -> void:
		_cerrar_ventana()
		ordenar({"t": "mercado", "da": da.valor.find(da.valor.max()), "pide": pide.valor.find(1)}), Estilo.ORO)
	var todos := Estilo.boton("Proponer a los demás", func() -> void:
		_cerrar_ventana()
		ordenar({"t": "proponer", "da": da.valor, "pide": pide.valor}), Estilo.CORAL)
	var mirar := func() -> void:
		var k: int = da.valor.find(da.valor.max())
		var choca := range(5).any(func(i: int) -> bool: return da.valor[i] > 0 and pide.valor[i] > 0)
		mercado.disabled = choca or pide.total() != 1 or da.total() != tasas[k] or da.valor[k] != tasas[k]
		todos.disabled = choca or da.total() == 0 or pide.total() == 0 or p.ofertas_turno >= Partida.MAX_OFERTAS
	da.cambiado.connect(mirar)
	pide.cambiado.connect(mirar)
	mirar.call()
	v.botones([Estilo.boton("Cancelar", _cerrar_ventana, Estilo.MAR2), mercado, todos])
	_abrir(v)


func _fila_oferta(titulo: String, r: Array) -> Control:
	var f := Estilo.fila([Estilo.texto(titulo, 23, Estilo.TENUE)], 6)
	f.alignment = BoxContainer.ALIGNMENT_CENTER
	for k in 5:
		if r[k] > 0:
			f.add_child(Estilo.texto(str(r[k]), 30, Estilo.PAPEL, 800))
			f.add_child(Estilo.imagen(Estilo.ICONO_REC[k], 48))
	return f


func _ver_oferta() -> void:
	var mia := p.turno == yo
	var ya: bool = p.oferta.resp.has(yo)
	if not mia and ya:
		_cerrar_ventana("oferta")
		decir("Esperando a que %s decida" % p.jugadores[p.turno].nombre)
		return
	if not mia and not p.puede_pagar(yo, p.oferta.pide):
		# No hay nada que decidir: se contesta solo, sin interrumpir ni contar a los demás el motivo.
		decir("%s pide %s, y no tienes" % [p.jugadores[p.turno].nombre, lista_rec(p.oferta.pide)])
		_no_puedo()
		return
	var v := Ventana.new("Tu propuesta" if mia else "%s propone un cambio" % p.jugadores[p.turno].nombre, 460, 0.18)
	v.cuerpo.add_child(_fila_oferta("Das" if mia else "Recibes", p.oferta.da))
	v.cuerpo.add_child(_fila_oferta("Recibes" if mia else "Das", p.oferta.pide))
	if mia:
		for j in p.jugadores.size():
			if j == yo:
				continue
			var r: Variant = p.oferta.resp.get(j)
			if r == true:
				var b := Estilo.boton("Cerrar con %s" % p.jugadores[j].nombre, func() -> void: ordenar({"t": "cerrar", "con": j}), Estilo.JUGADOR[j], "si")
				v.cuerpo.add_child(Estilo.pintar_boton(b, Estilo.JUGADOR[j], Estilo.TINTA if j == 2 else Estilo.PAPEL))
			else:
				var l := Estilo.texto("%s %s" % [p.jugadores[j].nombre, "se lo piensa…" if r == null else "no quiere"], 22, Estilo.TENUE)
				l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				v.cuerpo.add_child(l)
		v.botones([Estilo.boton("Retirar", func() -> void: ordenar({"t": "retirar"}), Estilo.MAR2, "no")])
		decir("Esperando respuestas")
	else:
		var si := Estilo.boton("Acepto", func() -> void: ordenar({"t": "responder", "si": true}), Estilo.TURQUESA, "si")
		v.botones([Estilo.boton("No, gracias", func() -> void: ordenar({"t": "responder", "si": false}), Estilo.MAR2, "no"), si])
	_abrir(v, "oferta")


func _no_puedo() -> void:
	var de: Array = [p.turno, p.ofertas_turno]
	await isla.esperar(randf_range(0.9, 1.8))
	if is_inside_tree() and not _ocupada and not p.oferta.is_empty() and de == [p.turno, p.ofertas_turno] and not p.oferta.resp.has(yo):
		ordenar({"t": "responder", "si": false})


func _ver_cartas() -> void:
	var mio: Dictionary = p.jugadores[yo]
	var v := Ventana.new("Tus hallazgos")
	if mio.cartas.is_empty() and mio.nuevas.is_empty():
		v.cuerpo.add_child(Estilo.texto("Aún no tienes ninguno. Cuestan 2 de cacao y 1 de obsidiana.", 22, Estilo.TENUE))
	var f := HBoxContainer.new()
	f.alignment = BoxContainer.ALIGNMENT_CENTER
	for carta in 5:
		var n: int = mio.cartas.count(carta)
		var nuevas: int = mio.nuevas.count(carta)
		if n + nuevas == 0:
			continue
		var col := Estilo.columna([_carta_grande(carta)], 8)
		if carta == Partida.RELIQUIA:
			col.add_child(_centrado("Tienes %d" % (n + nuevas)))
		else:
			var vale: bool = n > 0 and not p.carta_jugada and p.turno == yo and not _ocupada and p.gratis == 0 \
				and (p.fase == Partida.TURNO or (p.fase == Partida.LANZAR and carta == Partida.VIENTO))
			var b := Estilo.boton("Jugar" if n < 2 else "Jugar (%d)" % n, _jugar_carta.bind(carta), Estilo.CORAL)
			b.disabled = not vale
			col.add_child(b)
			if nuevas > 0:
				col.add_child(_centrado("%d para el próximo turno" % nuevas))
		f.add_child(col)
	v.cuerpo.add_child(f)
	v.botones([Estilo.boton("Volver", _cerrar_ventana, Estilo.MAR2)])
	_abrir(v)


func _centrado(t: String) -> Label:
	var l := Estilo.texto(t, 18, Estilo.TENUE)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _jugar_carta(carta: int) -> void:
	_cerrar_ventana()
	match carta:
		Partida.MAREA:
			var v := Ventana.new("Buena marea: elige 2")
			var s := Selector.new()
			v.cuerpo.add_child(s.preparar([2, 2, 2, 2, 2], 2))
			var b := Estilo.boton("Tomar", func() -> void:
				_cerrar_ventana()
				ordenar({"t": "jugar", "carta": carta, "rec": s.valor}), Estilo.CORAL)
			b.disabled = true
			s.cambiado.connect(func() -> void: b.disabled = s.total() != 2)
			v.botones([Estilo.boton("Cancelar", _cerrar_ventana, Estilo.MAR2), b])
			_abrir(v)
		Partida.TRIBUTO:
			var v := Ventana.new("Tributo del mar: ¿qué pides?")
			var lista: Array = []
			for k in 5:
				lista.append(Estilo.boton(Tablero.RECURSOS[k], func() -> void:
					_cerrar_ventana()
					ordenar({"t": "jugar", "carta": carta, "pide": k}), Estilo.PAPEL, Estilo.ICONO_REC[k]))
			v.botones(lista)
			v.botones([Estilo.boton("Cancelar", _cerrar_ventana, Estilo.MAR2)])
			_abrir(v)
		_:
			ordenar({"t": "jugar", "carta": carta})


func _menu() -> void:
	var v := Ventana.new("Pausa", 420)
	v.cuerpo.add_child(Estilo.boton("Seguir jugando", _cerrar_ventana, Estilo.CORAL))
	for x: Array in [["Música", "musica"], ["Sonidos", "efectos"]]:
		var b := Estilo.boton("", func() -> void: pass, Estilo.MAR2)
		var pon := func() -> void: b.text = "%s: %s" % [x[0], "sí" if Ajustes.get(x[1]) else "no"]
		b.pressed.connect(func() -> void:
			Ajustes.set(x[1], not Ajustes.get(x[1]))
			Ajustes.guardar()
			Sonido.actualizar()
			pon.call())
		pon.call()
		v.cuerpo.add_child(b)
	v.cuerpo.add_child(Estilo.boton("Salir de la partida", func() -> void: salir.emit(), Estilo.MAR2))
	var t := _centrado("La partida queda guardada: podrás continuarla." if Sesion.anfitrion else "La IA jugará por ti hasta que vuelvas a entrar.")
	v.cuerpo.add_child(t)
	_abrir(v)


func _final() -> void:
	if is_instance_valid(_ventana) and _ventana.clase == "fin":
		return
	Sonido.tocar("victoria")
	isla.festejar(p.ganador)
	decir("%s la partida" % _verbo(p.ganador, "ganas", "gana"))
	await isla.esperar(1.6)
	if not is_inside_tree():
		return
	var v := Ventana.new("¡Has ganado!" if p.ganador == yo else "Gana %s" % p.jugadores[p.ganador].nombre, 620, 0.3)
	var orden := range(p.jugadores.size())
	orden.sort_custom(func(a: int, b: int) -> bool: return p.puntos(a) > p.puntos(b))
	for j: int in orden:
		var n := Estilo.texto(_nombre(j), 25, Estilo.JUGADOR[j].lerp(Color.WHITE, 0.45), 700)
		n.custom_minimum_size.x = 170
		var f := Estilo.fila([n, Estilo.imagen("aldea", 30), Estilo.texto(str(p.cuantas(j, 1))), Estilo.imagen("faro", 30),
			Estilo.texto(str(p.cuantas(j, 2))), Estilo.imagen("reliquia", 30),
			Estilo.texto(str(p.jugadores[j].cartas.count(Partida.RELIQUIA) + p.jugadores[j].nuevas.count(Partida.RELIQUIA)))], 8)
		if p.ruta == j:
			f.add_child(Estilo.imagen("ruta", 32))
		if p.cartografo == j:
			f.add_child(Estilo.imagen("mapa", 32))
		f.add_child(Estilo.aire())
		f.add_child(Estilo.imagen("punto", 32))
		f.add_child(Estilo.texto(str(p.puntos(j)), 31, Estilo.ORO, 800))
		v.cuerpo.add_child(f)
	var lista: Array = [Estilo.boton("Salir", func() -> void: salir.emit(), Estilo.MAR2)]
	if Sesion.anfitrion:
		lista.append(Estilo.boton("Otra partida", func() -> void: Sesion.empezar(), Estilo.CORAL))
	v.botones(lista)
	_abrir(v, "fin")


func revancha() -> void:
	_cerrar_ventana()
	_ocupada = false
	_enviada = false
	empezar()
