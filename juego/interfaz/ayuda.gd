extends "res://interfaz/ventana.gd"
## Reglas en una pantalla.

const Partida := preload("res://nucleo/partida.gd")


func _init() -> void:
	super("Cómo se juega", 980)
	var s := ScrollContainer.new()
	s.custom_minimum_size = Vector2(930, 430)
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 14)
	s.add_child(col)
	for x: Array in [
		["punto", "Gana quien llegue en su turno a los puntos acordados. Una aldea vale 1 y un faro, 2."],
		["dado", "Al lanzar, cada loseta con ese número da su recurso: 1 por aldea y 2 por faro."],
		["viento", "Con un 7 nadie produce: quien tenga más de 8 recursos descarta y quien lanzó mueve la tormenta. La loseta que tapa no produce."],
		["marea", "Con dobles, la tormenta deriva sola hacia donde apunta la flecha blanca."],
		["volcan", "Cada 7 calienta el volcán. Al tercero, la ceniza hace que dos losetas den 1 más."],
		["comercio", "Cambia 4 iguales por 1 en el mercado, 3 o 2 si tienes un muelle, o propón un trato a los demás."],
		["ruta", "Gran Ruta: 2 puntos para el camino seguido más largo, de 6 senderos o más."],
		["mapa", "Cartografía: 2 puntos para quien toque más losetas distintas, 8 o más."],
		["hallazgo", "Los hallazgos son cartas secretas. Se juega una por turno, nunca recién comprada."],
		["centrar", "Arrastra para mover la isla, pellizca para acercarte y gira con dos dedos."]]:
		var t := Estilo.texto(x[1], 22, Estilo.PAPEL, 500)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_child(Estilo.fila([Estilo.imagen(x[0], 46), t], 16))
	cuerpo.add_child(s)
	botones([Estilo.boton("Entendido", cerrar, Estilo.CORAL)])
