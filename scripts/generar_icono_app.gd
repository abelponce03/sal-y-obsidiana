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
	quit()
