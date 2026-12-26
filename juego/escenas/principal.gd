extends Node
## Menú, sala y paso a la partida.

const Estilo := preload("res://interfaz/estilo.gd")
const Ventana := preload("res://interfaz/ventana.gd")
const Ayuda := preload("res://interfaz/ayuda.gd")
const Mesa := preload("res://escenas/mesa.gd")
const Isla := preload("res://escenas/isla.gd")
const Partida := preload("res://nucleo/partida.gd")
const Tablero := preload("res://nucleo/tablero.gd")
const Cerebro := preload("res://ia/cerebro.gd")
const Version := preload("res://version.gd")

var _fondo: Isla
var _capa := CanvasLayer.new()
var _raiz := Control.new()
var _panel: Control
var _mesa: Mesa
var _pantalla := ""
var _lista_red: VBoxContainer


func _ready() -> void:
	get_tree().set_auto_accept_quit(true)
	get_tree().quit_on_go_back = false
	add_child(_capa)
	_raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	_raiz.theme = Estilo.tema()
	_raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_capa.add_child(_raiz)
	Sesion.sala_cambiada.connect(func() -> void:
		if _mesa == null and Sesion.yo >= 0:
			_sala())
	Sesion.partida_empezada.connect(_jugar)
	Sesion.sesion_cerrada.connect(func(motivo: String) -> void:
		_volver()
		_avisar(motivo))
	Sesion.anfitriones_cambiados.connect(_pintar_red)
	_menu()


func _notification(que: int) -> void:
	if que == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _mesa:
			_mesa._menu()
		elif _pantalla == "menu":
			get_tree().quit()
		else:
			Sesion.cerrar()
			_menu()


## El menú aparece y responde al instante; la isla se monta en los fotogramas siguientes.
func _poner_fondo_luego() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	Arranque.confirmar()
	if _mesa == null:
		_poner_fondo()


func _poner_fondo() -> void:
	if _fondo:
		return
	_fondo = Isla.new()
	add_child(_fondo)
	move_child(_fondo, 0)
	_fondo.montar(FileAccess.open("res://horneado/menu.bin", FileAccess.READ).get_var())
	_fondo._dist *= 0.80
	_fondo._incl = 0.62
	_fondo._foco += Vector3(-2.4, 0, 0)
	_fondo.set_process_unhandled_input(false)


func _process(dt: float) -> void:
	if _fondo:
		_fondo._giro += dt * 0.04
		_fondo._foco = _fondo._medio + Vector3(-2.6, 0, 0).rotated(Vector3.UP, _fondo._giro)


func _cambiar(pantalla: String, contenido: Control, ancho := 520) -> void:
	_pantalla = pantalla
	if _panel:
		_raiz.remove_child(_panel)
		_panel.queue_free()
	var m := Estilo.margen_seguro(get_viewport())
	var marco := MarginContainer.new()
	marco.set_anchors_preset(Control.PRESET_FULL_RECT)
	marco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marco.add_theme_constant_override("margin_left", int(m.x) + 26)
	marco.add_theme_constant_override("margin_right", int(m.z) + 26)
	marco.add_theme_constant_override("margin_top", 18)
	marco.add_theme_constant_override("margin_bottom", 18)
	var pan := PanelContainer.new()
	pan.custom_minimum_size.x = ancho
	pan.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	pan.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pan.add_theme_stylebox_override("panel", Estilo.caja(Color(Estilo.MAR, 0.90), 28, 26))
	pan.add_child(contenido)
	marco.add_child(pan)
	_panel = marco
	_raiz.add_child(marco)


func _menu() -> void:
	Sesion.buscar(false)
	_poner_fondo_luego()
	var titulo := Estilo.texto("Sal y Obsidiana", 58, Estilo.PAPEL, 900)
	var nombre := LineEdit.new()
	nombre.text = Ajustes.nombre
	nombre.max_length = 12
	nombre.placeholder_text = "Tu nombre"
	nombre.custom_minimum_size.y = 60
	nombre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nombre.text_changed.connect(func(t: String) -> void:
		Ajustes.nombre = t.strip_edges() if t.strip_edges() != "" else "Navegante"
		Ajustes.guardar())
	var col := Estilo.columna([titulo, Estilo.texto("Una isla, una tormenta y tu familia", 23, Estilo.TENUE, 500),
		Estilo.fila([Estilo.texto("Te llamas", 23), nombre])], 14)
	if Sesion.hay_guardada():
		col.add_child(Estilo.boton("Continuar la última partida", func() -> void:
			var e := Sesion.continuar()
			if e != "":
				_avisar(e)
				_menu(), Estilo.ORO))
	col.add_child(Estilo.boton("Jugar contra la IA", _crear.bind(false), Estilo.CORAL, "aldea"))
	col.add_child(Estilo.fila([_ancho(Estilo.boton("Crear en la wifi", _crear.bind(true), Estilo.TURQUESA)),
		_ancho(Estilo.boton("Unirse", _unirse, Estilo.TURQUESA))]))
	col.add_child(Estilo.fila([_ancho(Estilo.boton("Cómo se juega", func() -> void: _raiz.add_child(Ayuda.new()), Estilo.MAR2)),
		_ancho(Estilo.boton("Ajustes", _ajustes, Estilo.MAR2))]))
	_cambiar("menu", col)


func _ancho(b: Control) -> Control:
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return b


func _crear(en_red: bool) -> void:
	var e := Sesion.crear_sala(en_red)
	if e != "":
		_avisar(e)
		return
	if not en_red:
		Sesion.agregar_ia(Cerebro.NORMAL)
		Sesion.agregar_ia(Cerebro.NORMAL)
	_sala()


func _sala() -> void:
	var col := VBoxContainer.new()
	var en_red := multiplayer.multiplayer_peer is ENetMultiplayerPeer
	col.add_child(Estilo.texto("La mesa", 38, Estilo.PAPEL, 800))
	if Sesion.anfitrion and en_red:
		var ips := Sesion.mis_ips()
		var t := Estilo.texto("En la misma wifi, los demás tocan «Unirse».\n" + ("Si no aparece, tu dirección es %s" % ips[0] if ips else "No veo ninguna wifi: conéctate o comparte la tuya."), 20, Estilo.TENUE, 500)
		col.add_child(t)
	for i in 4:
		var f := HBoxContainer.new()
		f.custom_minimum_size.y = 58
		if i < Sesion.asientos.size():
			var a: Dictionary = Sesion.asientos[i]
			var ficha := Panel.new()
			ficha.custom_minimum_size = Vector2(30, 30)
			ficha.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			ficha.add_theme_stylebox_override("panel", Estilo.caja(Estilo.JUGADOR[i], 15, 0, Estilo.PAPEL, 3))
			f.add_child(ficha)
			var n := Estilo.texto(a.nombre + (" (tú)" if i == Sesion.yo else ""), 25, Estilo.PAPEL, 700)
			n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			f.add_child(n)
			if a.ia >= 0:
				var niv := Estilo.boton(Cerebro.NIVELES[a.ia], func() -> void:
					Sesion.asientos[i].ia = (Sesion.asientos[i].ia + 1) % 3
					Sesion._difundir_sala(), Estilo.MAR2)
				niv.disabled = not Sesion.anfitrion
				niv.custom_minimum_size = Vector2(132, 56)
				f.add_child(niv)
			if Sesion.anfitrion and i > 0:
				var fuera := Estilo.boton("", Sesion.quitar.bind(i), Estilo.MAR2, "no")
				fuera.add_theme_constant_override("icon_max_width", 24)
				fuera.custom_minimum_size = Vector2(60, 56)
				f.add_child(fuera)
		elif Sesion.anfitrion:
			f.add_child(_ancho(Estilo.boton("Añadir IA", Sesion.agregar_ia.bind(Cerebro.NORMAL), Estilo.MAR2)))
		else:
			f.add_child(Estilo.texto("Sitio libre", 22, Estilo.TENUE))
		col.add_child(f)
	var op := Sesion.opciones
	var ops := HBoxContainer.new()
	for x: Array in [[Tablero.FORMAS[op.forma], {"forma": (op.forma + 1) % 3}], ["A %d puntos" % op.meta, {"meta": 8 if op.meta == 10 else 10}],
			["Volcán: %s" % ("sí" if op.volcan else "no"), {"volcan": not op.volcan}]]:
		var b := Estilo.boton(x[0], Sesion.cambiar_opciones.bind(x[1]), Estilo.TURQUESA)
		b.add_theme_font_size_override("font_size", 20)
		b.disabled = not Sesion.anfitrion
		ops.add_child(_ancho(b))
	col.add_child(ops)
	var pie: Array = [Estilo.boton("Volver", func() -> void:
		Sesion.cerrar()
		_menu(), Estilo.MAR2)]
	if Sesion.anfitrion:
		var b := Estilo.boton("Zarpar", func() -> void: Sesion.empezar(), Estilo.CORAL)
		b.disabled = Sesion.asientos.size() < 2
		pie.append(_ancho(b))
	else:
		pie.append(Estilo.texto("Esperando a que empiece…", 22, Estilo.TENUE))
	col.add_child(Estilo.fila(pie))
	_cambiar("sala", col, 560)


func _unirse() -> void:
	Sesion.buscar(true)
	_lista_red = VBoxContainer.new()
	var dir := LineEdit.new()
	dir.placeholder_text = "192.168.1.20"
	dir.custom_minimum_size = Vector2(0, 60)
	dir.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dir.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER_DECIMAL
	var entrar := func(ip: String) -> void:
		var e := Sesion.unirse(ip.strip_edges())
		_avisar(e if e != "" else "Entrando…")
	_lista_red.set_meta("entrar", entrar)
	_cambiar("unirse", Estilo.columna([Estilo.texto("Partidas en tu wifi", 38, Estilo.PAPEL, 800), _lista_red,
		Estilo.texto("¿No aparece? Escribe la dirección que ve quien la creó:", 20, Estilo.TENUE, 500),
		Estilo.fila([dir, Estilo.boton("Entrar", func() -> void: entrar.call(dir.text), Estilo.TURQUESA)]),
		Estilo.boton("Volver", func() -> void:
			Sesion.cerrar()
			_menu(), Estilo.MAR2)], 16), 560)
	_pintar_red()


func _pintar_red() -> void:
	if _pantalla != "unirse" or not is_instance_valid(_lista_red):
		return
	for h in _lista_red.get_children():
		h.queue_free()
	for ip: String in Sesion.anfitriones:
		var a: Dictionary = Sesion.anfitriones[ip]
		if a.p == Sesion.PROTOCOLO:
			_lista_red.add_child(Estilo.boton("%s · %s" % [a.nombre, "en partida, volver a entrar" if a.jugando else "%d de 4" % a.jugadores],
				func() -> void: _lista_red.get_meta("entrar").call(ip), Estilo.CORAL))
		if a.ver > Version.NUMERO:
			if a.base == Arranque.BASE and a.parche > 0:
				_lista_red.add_child(Estilo.boton("Actualizar desde %s · %s, sin datos" % [a.nombre, tam(a.parche)],
					func() -> void: _actualizar(func() -> void: Actualizador.pedir_a(ip)), Estilo.ORO))
			else:
				_lista_red.add_child(_parrafo("%s tiene una versión nueva que hay que instalar entera. Pídele el APK por Bluetooth o Quick Share." % a.nombre))
		elif a.ver < Version.NUMERO and a.p != Sesion.PROTOCOLO:
			_lista_red.add_child(_parrafo("%s tiene una versión anterior. Crea tú la partida: al unirse podrá actualizarse desde aquí." % a.nombre))
	if Sesion.anfitriones.is_empty():
		_lista_red.add_child(Estilo.texto("Buscando…", 24, Estilo.TENUE))


func _ajustes() -> void:
	var v := Ventana.new("Ajustes", 460)
	for x: Array in [["Música", "musica", ["no", "sí"]], ["Sonidos", "efectos", ["no", "sí"]]]:
		var b := Estilo.boton("", func() -> void: pass, Estilo.MAR2)
		var pon := func() -> void: b.text = "%s: %s" % [x[0], x[2][int(Ajustes.get(x[1]))]]
		b.pressed.connect(func() -> void:
			var act: Variant = Ajustes.get(x[1])
			Ajustes.set(x[1], not act)
			Ajustes.guardar()
			Sonido.actualizar()
			pon.call())
		pon.call()
		v.cuerpo.add_child(b)
	var img := Estilo.boton("", func() -> void: pass, Estilo.MAR2)
	var pinta := func() -> void: img.text = "Imagen: %s" % ("automática" if Ajustes.calidad_auto else ["ligera", "media", "completa"][Ajustes.calidad])
	img.pressed.connect(func() -> void:
		# Automática → ligera → media → completa → automática
		if Ajustes.calidad_auto:
			Ajustes.calidad_auto = false
			Ajustes.calidad = 0
		elif Ajustes.calidad < 2:
			Ajustes.calidad += 1
		else:
			Ajustes.calidad_auto = true
		Ajustes.guardar()
		if _fondo:
			_fondo.aplicar_calidad()
		pinta.call())
	pinta.call()
	v.cuerpo.add_child(img)
	v.cuerpo.add_child(Estilo.boton("Buscar versión nueva", func() -> void:
		v.cerrar()
		_mirar_version(), Estilo.MAR2))
	v.cuerpo.add_child(Estilo.texto("Versión %s" % Version.NOMBRE, 18, Estilo.TENUE))
	v.botones([Estilo.boton("Listo", v.cerrar, Estilo.CORAL)])
	_raiz.add_child(v)


static func tam(bytes: int) -> String:
	return "%d KB" % ceili(bytes / 1024.0) if bytes < 1048576 else ("%.1f MB" % (bytes / 1048576.0)).replace(".", ",")


func _parrafo(t: String) -> Label:
	var l := Estilo.texto(t, 20, Estilo.TENUE, 500)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 480
	return l


## Mirar gasta unos pocos KB y solo pasa al tocar el botón. Antes de bajar nada se dice cuánto ocupa.
func _mirar_version() -> void:
	var v := Ventana.new("Versión nueva", 560)
	var t := _parrafo("Buscando…")
	v.cuerpo.add_child(t)
	var cerrar := Estilo.boton("Cerrar", v.cerrar, Estilo.MAR2)
	v.botones([cerrar])
	_raiz.add_child(v)
	var error := func(e: String) -> void:
		if is_instance_valid(v):
			t.text = e
	Actualizador.terminado.connect(error, CONNECT_ONE_SHOT)
	Actualizador.hay_version.connect(func(m: Dictionary) -> void:
		if Actualizador.terminado.is_connected(error):
			Actualizador.terminado.disconnect(error)
		if not is_instance_valid(v):
			return
		if m.is_empty():
			t.text = "Ya tienes la última versión."
		elif int(m.base) != Arranque.BASE:
			t.text = "La %s hay que instalarla entera. Mejor pásala por cable o desde otro móvil para no gastar datos." % m.nombre
		else:
			t.text = "La %s ocupa %s. Si alguien de casa ya la tiene, entra en su partida y te la pasa sin gastar datos." % [m.nombre, tam(int(m.tam))]
			cerrar.get_parent().add_child(Estilo.boton("Bajar %s" % tam(int(m.tam)), func() -> void:
				v.cerrar()
				_actualizar(Actualizador.bajar_de_internet), Estilo.CORAL)), CONNECT_ONE_SHOT)
	Actualizador.mirar_en_internet()


func _actualizar(empezar: Callable) -> void:
	Sesion.buscar(false)  # que la búsqueda no compita con la descarga
	var v := Ventana.new("Actualizando", 520)
	var t := _parrafo("Recibiendo…")
	v.cuerpo.add_child(t)
	_raiz.add_child(v)
	var va := func(x: float) -> void:
		if is_instance_valid(v):
			t.text = "Recibiendo… %d %%" % int(x * 100)
	Actualizador.avance.connect(va)
	Actualizador.terminado.connect(func(e: String) -> void:
		Actualizador.avance.disconnect(va)
		t.text = e if e != "" else "Listo. Cierra el juego y vuelve a abrirlo para estrenarla."
		if e == "":
			v.botones([Estilo.boton("Cerrar el juego", get_tree().quit, Estilo.CORAL)])
		else:
			v.botones([Estilo.boton("Volver", func() -> void:
				v.cerrar()
				if _pantalla == "unirse":
					_unirse(), Estilo.CORAL)]), CONNECT_ONE_SHOT)
	empezar.call()


func _avisar(t: String) -> void:
	var pan := PanelContainer.new()
	pan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pan.add_theme_stylebox_override("panel", Estilo.caja(Estilo.ORO, 18, 16))
	pan.add_child(Estilo.texto(t, 24, Estilo.TINTA, 700))
	_raiz.add_child(pan)
	pan.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	pan.grow_horizontal = Control.GROW_DIRECTION_BOTH
	pan.grow_vertical = Control.GROW_DIRECTION_BEGIN
	pan.position.y -= 30
	var tw := pan.create_tween()
	tw.tween_interval(3.0)
	tw.tween_property(pan, "modulate:a", 0.0, 0.4)
	tw.tween_callback(pan.queue_free)


func _jugar() -> void:
	Sesion.buscar(false)
	if _mesa:
		_mesa.revancha()
		return
	if _panel:
		_panel.queue_free()
		_panel = null
	if _fondo:
		_fondo.queue_free()
		_fondo = null
	_pantalla = "mesa"
	_mesa = Mesa.new()
	_mesa.salir.connect(func() -> void:
		Sesion.cerrar()
		_volver())
	add_child(_mesa)


func _volver() -> void:
	if _mesa:
		_mesa.queue_free()
		_mesa = null
	_menu()
