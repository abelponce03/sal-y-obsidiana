extends SceneTree
## Dibuja los PNG del icono de la aplicación a partir de los SVG. Uso:
##   godot --headless --path juego -s ../scripts/generar_icono_app.gd


func _initialize() -> void:
	var svg := FileAccess.get_file_as_string("res://icono_origen.svg")
	var im := Image.new()
	im.load_svg_from_string(svg, 1.0)
	var chico := im.duplicate()
	chico.resize(192, 192, Image.INTERPOLATE_LANCZOS)
	chico.save_png("res://icono.png")
	# Icono adaptable: Android recorta los bordes, así que el dibujo ya deja aire alrededor.
	im.save_png("res://icono_frente.png")
	var fondo := Image.create(432, 432, false, Image.FORMAT_RGBA8)
	fondo.fill(Color("f2694e"))
	fondo.save_png("res://icono_fondo.png")
	# Icono monocromo (Android 13): la silueta de la isla y el sol, sin el cielo.
	var mono := Image.create(432, 432, false, Image.FORMAT_RGBA8)
	var cielo := RegEx.create_from_string('<rect[^>]*/>').sub(svg, "")
	var sil := Image.new()
	sil.load_svg_from_string(cielo, 1.0)
	for y in 432:
		for x in 432:
			var c := sil.get_pixel(x, y)
			mono.set_pixel(x, y, Color(1, 1, 1, c.a * clampf(c.get_luminance() * 1.3, 0.35, 1.0)))
	mono.save_png("res://icono_mono.png")
	# Pantalla de arranque: el dibujo en un círculo.
	var arr := im.duplicate()
	arr.convert(Image.FORMAT_RGBA8)
	for y in 432:
		for x in 432:
			var d := Vector2(x - 215.5, y - 215.5).length()
			var c: Color = arr.get_pixel(x, y)
			arr.set_pixel(x, y, Color(c, clampf(196.0 - d, 0.0, 1.0)))
	arr.resize(300, 300, Image.INTERPOLATE_LANCZOS)
	arr.save_png("res://icono_arranque.png")
	quit()
