extends Control
## Ventana modal: oscurece el fondo y no deja pasar los toques.

const Estilo := preload("res://interfaz/estilo.gd")
var cuerpo := VBoxContainer.new()
var clase := ""


func _init(titulo := "", ancho := 0, velo := 0.45) -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var fondo := ColorRect.new()
	fondo.color = Color(0.03, 0.10, 0.13, velo)
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fondo)
	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centro)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Estilo.caja(Estilo.MAR, 26, 24, Estilo.TURQUESA, 3))
	panel.custom_minimum_size.x = ancho
	centro.add_child(panel)
	cuerpo.add_theme_constant_override("separation", 16)
	panel.add_child(cuerpo)
	if titulo != "":
		var t := Estilo.texto(titulo, 32, Estilo.PAPEL, 800)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cuerpo.add_child(t)
	panel.resized.connect(func() -> void: panel.pivot_offset = panel.size / 2.0)


func _ready() -> void:
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.14)


func cerrar() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_free()


func botones(lista: Array) -> void:
	var f := Estilo.fila(lista, 16)
	f.alignment = BoxContainer.ALIGNMENT_CENTER
	cuerpo.add_child(f)
