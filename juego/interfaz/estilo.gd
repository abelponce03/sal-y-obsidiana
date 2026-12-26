extends RefCounted
## Identidad visual: tinta marina, papel cálido, coral y oro. Los colores sueltos no van en las pantallas, van aquí.

const TINTA := Color("17313b")
const MAR := Color("10323e")
const MAR2 := Color("1c4a58")
const PAPEL := Color("fbf0d6")
const PAPEL2 := Color("ecd9ae")
const CORAL := Color("f2694e")
const ORO := Color("f2b84b")
const TURQUESA := Color("2c8f9a")
const TENUE := Color("a9c4c6")
const JUGADOR: Array[Color] = [Color("e04b3a"), Color("2f6fd0"), Color("f2b728"), Color("8e50be")]
const ICONO_REC := ["bambu", "coral", "cacao", "sal", "obsidiana"]
const ICONO_CARTA := ["viento", "marea", "sendas", "tributo", "reliquia"]
const TEXTO_CARTA := ["Mueve la tormenta y rescata un recurso.", "Toma 2 recursos a tu elección.", "Coloca 2 senderos gratis.",
	"Nombra un recurso: cada rival te entrega 1.", "1 punto secreto. No se juega: cuenta sola."]

static var _fuentes := {}
static var _tema: Theme


static func icono(n: String) -> Texture2D:
	return load("res://iconos/%s.svg" % n)


static func fuente(peso := 600) -> FontVariation:
	if not _fuentes.has(peso):
		var f := FontVariation.new()
		f.base_font = load("res://fuentes/Grandstander.ttf")
		f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): peso}
		_fuentes[peso] = f
	return _fuentes[peso]


static func caja(color: Color, radio := 18, margen := 14, borde := Color.TRANSPARENT, ancho := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radio)
	s.set_content_margin_all(margen)
	s.border_color = borde
	s.set_border_width_all(ancho)
	s.anti_aliasing_size = 0.8
	return s


## Botón con canto: al pulsarlo, se hunde.
static func _canto(color: Color, hundido := false) -> StyleBoxFlat:
	var s := caja(color, 16, 12)
	s.content_margin_left = 20
	s.content_margin_right = 20
	s.border_color = color.darkened(0.32)
	s.border_width_bottom = 2 if hundido else 6
	s.content_margin_top = 14 if hundido else 10
	s.content_margin_bottom = 12 if hundido else 16
	return s


static func pintar_boton(b: Button, color: Color, texto := PAPEL) -> Button:
	b.add_theme_stylebox_override("normal", _canto(color))
	b.add_theme_stylebox_override("hover", _canto(color))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("pressed", _canto(color.darkened(0.08), true))
	b.add_theme_stylebox_override("hover_pressed", _canto(color.darkened(0.08), true))
	b.add_theme_stylebox_override("disabled", _canto(Color("3b5a63")))
	for e in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(e, texto)
	b.add_theme_color_override("font_disabled_color", Color("8fa9ab"))
	return b


static func tema() -> Theme:
	if _tema == null:
		_tema = Theme.new()
		_tema.default_font = fuente(600)
		_tema.default_font_size = 24
		_tema.set_color("font_color", "Label", PAPEL)
		_tema.set_stylebox("panel", "PanelContainer", caja(Color(MAR, 0.94), 22, 18))
		_tema.set_stylebox("normal", "LineEdit", caja(PAPEL, 14, 14))
		_tema.set_stylebox("focus", "LineEdit", caja(Color.TRANSPARENT, 14, 14, ORO, 4))
		_tema.set_color("font_color", "LineEdit", TINTA)
		_tema.set_color("caret_color", "LineEdit", TINTA)
		_tema.set_color("font_placeholder_color", "LineEdit", Color(TINTA, 0.62))
		_tema.set_constant("separation", "VBoxContainer", 12)
		_tema.set_constant("separation", "HBoxContainer", 12)
		_tema.set_constant("h_separation", "Button", 10)
		_tema.set_constant("icon_max_width", "Button", 40)
	return _tema


static func boton(texto: String, al_pulsar: Callable, color := TURQUESA, icono_n := "") -> Button:
	var b := Button.new()
	b.text = texto
	b.custom_minimum_size = Vector2(64, 64)
	b.focus_mode = Control.FOCUS_NONE
	if icono_n != "":
		b.icon = icono(icono_n)
	pintar_boton(b, color, TINTA if color == ORO or color == PAPEL else PAPEL)
	b.pressed.connect(func() -> void: Sonido.tocar("toque"))
	b.pressed.connect(al_pulsar)
	return b


static func texto(t: String, tam := 24, color := PAPEL, peso := 600) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", fuente(peso))
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", color)
	return l


static func imagen(n: String, lado := 40) -> TextureRect:
	var i := TextureRect.new()
	i.texture = icono(n)
	i.custom_minimum_size = Vector2(lado, lado)
	i.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	i.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	i.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return i


static func fila(hijos: Array, sep := 12) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	for x: Control in hijos:
		h.add_child(x)
	return h


static func columna(hijos: Array, sep := 12) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	for x: Control in hijos:
		v.add_child(x)
	return v


static func aire(alto := 0) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = alto
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## Márgenes para no quedar debajo de la cámara ni de las esquinas redondeadas.
static func margen_seguro(de: Viewport) -> Vector4:
	var v := de.get_visible_rect().size
	var w := Vector2(DisplayServer.window_get_size())
	var m := Vector4(14, 10, 14, 10)
	if OS.has_feature("mobile") and w.x > 0:
		var s := Rect2(DisplayServer.get_display_safe_area())
		var k := v.x / w.x
		m.x = maxf(m.x, s.position.x * k + 6)
		m.z = maxf(m.z, (w.x - s.end.x) * k + 6)
	return m
