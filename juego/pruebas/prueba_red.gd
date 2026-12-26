extends "res://pruebas/base.gd"
## Anfitrión e invitado reales por ENet dentro del mismo proceso, cada uno con su propia raíz de red.

const Partida := preload("res://nucleo/partida.gd")
const Cerebro := preload("res://ia/cerebro.gd")

var Sesion: GDScript  # se carga en marcha: usa los autocargados, que aquí aún no existen al compilar
var A: Node
var B: Node


func _initialize() -> void:
	super()
	Sesion = load("res://red/sesion.gd")


func _lado(nombre: String) -> Node:
	var raiz := Node.new()
	raiz.name = nombre
	root.add_child(raiz)
	set_multiplayer(MultiplayerAPI.create_default_interface(), raiz.get_path())
	var s: Node = Sesion.new()
	s.name = "Sesion"
	s.ritmo = 0.0
	raiz.add_child(s)
	return s


func _hasta(que: Callable, seg := 5.0) -> bool:
	var fin := Time.get_ticks_msec() + seg * 1000
	while Time.get_ticks_msec() < fin:
		if que.call():
			return true
		await process_frame
	return false


func prueba_partida_en_red() -> void:
	var ajustes: Node = root.get_node("Ajustes")
	A = _lado("A")
	B = _lado("B")
	ajustes.id = "dispositivo-a"
	ajustes.nombre = "Ana"
	igual(A.crear_sala(), "", "se crea la sala")

	B.buscar(true)
	cierto(await _hasta(func() -> bool: return B.anfitriones.has("127.0.0.1")), "se encuentra la partida")
	if B.anfitriones.has("127.0.0.1"):
		igual(B.anfitriones["127.0.0.1"].nombre, "Ana", "con su nombre")
	B.buscar(false)

	ajustes.id = "dispositivo-b"
	ajustes.nombre = "Un nombre larguísimo que no cabe"
	igual(B.unirse("127.0.0.1"), "", "se conecta")
	cierto(await _hasta(func() -> bool: return A.asientos.size() == 2 and B.yo == 1), "el invitado tiene sitio")
	igual(A.asientos[1].nombre.length(), 12, "nombre recortado")
	igual(A._nombre_libre("Ana"), "Ana 2", "dos con el mismo nombre se distinguen")
	A.agregar_ia(1)
	igual(A.empezar(), "", "empieza")
	cierto(await _hasta(func() -> bool: return B.en_partida), "al invitado le llega el comienzo")
	igual(B.ultima_vista.mazo, [], "el invitado no recibe el mazo")

	# El invitado intenta jugar por otro: la orden cuenta como suya.
	var azar := RandomNumberGenerator.new()
	var rechazos := [0]
	B.orden_rechazada.connect(func(_m: String) -> void: rechazos[0] += 1)
	if A.partida.turno != 1:
		B.ordenar({"t": "aldea", "j": A.partida.turno, "c": 0})
		cierto(await _hasta(func() -> bool: return rechazos[0] == 1), "se rechaza jugar en turno ajeno")

	# Juegan los tres unas cuantas rondas.
	var mover := func() -> bool:
		for par: Array in [[A, 0], [B, 1]]:
			var v := Partida.new()
			v.de_dic(par[0].ultima_vista)
			if par[1] in A.partida.pendientes() and v.pendientes() == A.partida.pendientes():
				if not (par[1] == v.turno and v.pendientes().size() > 1):
					par[0].ordenar(Cerebro.decidir(v, par[1], 1, azar))
		return A.partida.ronda >= 6 or A.partida.fase == Partida.FIN
	cierto(await _hasta(mover, 25), "avanza la partida (ronda %d)" % A.partida.ronda)
	for j in 3:
		if j != 1:
			igual(B.ultima_vista.jugadores[j].rec, [0, 0, 0, 0, 0], "el invitado nunca ve la mano de %d" % j)

	# Se corta la wifi: el invitado vuelve solo, sin salir de la partida.
	var avisos := []
	B.conexion_cambiada.connect(func(bien: bool) -> void: avisos.append(bien))
	A.multiplayer.multiplayer_peer.disconnect_peer(A.asientos[1].par)
	cierto(await _hasta(func() -> bool: return avisos == [false, true], 12), "se reconecta solo: %s" % [avisos])
	cierto(B.en_partida and B.yo == 1 and not A.asientos[1].ausente, "en su sitio")
	igual(B.ultima_vista.jugadores[0].rec, [0, 0, 0, 0, 0], "y sigue sin ver manos ajenas")

	# Sale por su cuenta, la IA juega por él y vuelve a su sitio.
	B.cerrar()
	cierto(await _hasta(func() -> bool: return A.asientos[1].ausente), "se nota la ausencia")
	igual(B.unirse("127.0.0.1"), "", "vuelve")
	cierto(await _hasta(func() -> bool: return B.en_partida and B.yo == 1), "recupera su sitio y la partida")
	cierto(not A.asientos[1].ausente, "ya no está ausente")

	# Un extraño no entra a mitad de partida.
	var motivo := [""]
	B.cerrar()
	await _hasta(func() -> bool: return A.asientos[1].ausente)
	ajustes.id = "otro"
	B.sesion_cerrada.connect(func(m: String) -> void: motivo[0] = m)
	B.unirse("127.0.0.1")
	cierto(await _hasta(func() -> bool: return motivo[0] != ""), "se le avisa")
	igual(motivo[0], "La partida ya ha empezado", "motivo")

	# Se cierra la app del anfitrión y se continúa donde estaba.
	ajustes.id = "dispositivo-a"
	var antes: Dictionary = A.partida.a_dic()
	A.cerrar()
	await process_frame
	igual(A.continuar(), "", "se recupera la partida guardada")
	igual(var_to_str(A.partida.a_dic().jugadores), var_to_str(antes.jugadores), "idéntica")
	A.cerrar()
	A.borrar_guardada()


func prueba_no_se_busca_por_datos_moviles() -> void:
	# Interfaces reales de un móvil que comparte su conexión por wifi y por USB.
	var movil := [{"name": "ccmni1", "addresses": ["10.68.22.146"]}, {"name": "rndis0", "addresses": ["10.33.178.198"]},
		{"name": "lo", "addresses": ["127.0.0.1"]}, {"name": "ap0", "addresses": ["fe80::1", "10.165.226.63"]}]
	igual(Sesion.ips_locales(movil), ["10.165.226.63"], "solo la red wifi")
	igual(Sesion.ips_locales([{"name": "rmnet_data0", "addresses": ["10.1.2.3"]}]), [], "sin wifi, ninguna")


func prueba_buscar_no_congela() -> void:
	# Con la red de verdad: preguntar a direcciones vacías bloqueaba la app varios segundos.
	var s: Node = _lado("C")
	s.buscar(true)
	var peor := 0
	var fin := Time.get_ticks_msec() + 4000
	while Time.get_ticks_msec() < fin:
		var t := Time.get_ticks_msec()
		await process_frame
		peor = maxi(peor, Time.get_ticks_msec() - t)
	cierto(peor < 200, "el peor fotograma mientras busca tarda %d ms" % peor)
	s.get_parent().queue_free()
	await process_frame
