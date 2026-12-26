extends "res://pruebas/base.gd"
## Recorre las pantallas de verdad y juega una partida entera por la interfaz, sin dispositivo.

const Partida := preload("res://nucleo/partida.gd")
const Cerebro := preload("res://ia/cerebro.gd")


func prueba_menu_y_partida_completa() -> void:
	var sesion: Node = root.get_node("Sesion")
	var ajustes: Node = root.get_node("Ajustes")
	ajustes.id = "prueba-interfaz"
	sesion.ritmo = 0.0
	sesion.borrar_guardada()
	var pri: Node = load("res://escenas/principal.tscn").instantiate()
	root.add_child(pri)
	await process_frame
	pri._ajustes()
	pri._unirse()
	await process_frame
	pri._menu()
	pri._crear(false)
	igual(sesion.asientos.size(), 3, "mesa contra dos IA")
	sesion.cambiar_opciones({"forma": 1})
	Engine.time_scale = 60.0
	igual(sesion.empezar(), "", "zarpar")
	await process_frame
	var mesa: Node = pri._mesa
	cierto(mesa != null, "se abre la mesa")
	mesa._menu()
	mesa._cerrar_ventana()
	var azar := RandomNumberGenerator.new()
	azar.seed = 2
	var abiertas := {}
	var fin := Time.get_ticks_msec() + 120000
	while mesa.p.fase != Partida.FIN and Time.get_ticks_msec() < fin:
		await process_frame
		if is_instance_valid(mesa._ventana) and mesa._ventana.clase != "":
			abiertas[mesa._ventana.clase] = true
		if mesa._ocupada or mesa._enviada or not mesa.yo in mesa.p.pendientes():
			continue
		if not mesa.p.oferta.is_empty() and mesa.p.turno == mesa.yo and mesa.p.pendientes().size() > 1:
			continue
		if mesa.p.fase == Partida.TURNO and mesa.p.turno == mesa.yo and azar.randf() < 0.2:
			mesa._comerciar()
			mesa._ver_cartas()
			mesa._cerrar_ventana()
		var o := Cerebro.decidir(mesa.p, mesa.yo, 1, azar)
		match o.t:
			"aldea": mesa._sitio("cruce", o.c)
			"sendero": mesa._sitio("borde", o.e)
			"faro": mesa._sitio("faro", o.c)
			"lanzar", "terminar": mesa._principal()
			_: mesa.ordenar(o)
	igual(mesa.p.fase, Partida.FIN, "la partida termina (ronda %d)" % mesa.p.ronda)
	for i in 400:
		await process_frame
		if is_instance_valid(mesa._ventana) and mesa._ventana.clase == "fin":
			break
	cierto(is_instance_valid(mesa._ventana) and mesa._ventana.clase == "fin", "se muestra el resultado")
	cierto(abiertas.has("oferta"), "se han visto propuestas")
	sesion.empezar()
	await process_frame
	igual(mesa.p.fase, Partida.COLOCAR, "otra partida")
	mesa.salir.emit()
	await process_frame
	cierto(sesion.hay_guardada(), "al salir queda guardada")
	igual(sesion.continuar(), "", "y se continúa")
	await process_frame
	cierto(pri._mesa != null, "se vuelve a la mesa")
	Engine.time_scale = 1.0
	sesion.cerrar()
	sesion.borrar_guardada()
	pri.queue_free()
	await process_frame
