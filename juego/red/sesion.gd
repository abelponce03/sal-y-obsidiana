extends Node
## Sala y partida en curso. El anfitrión tiene la partida completa y valida todo; los demás reciben su vista.
## Jugar en solitario es ser anfitrión sin nadie conectado: el camino es el mismo.

const Partida := preload("res://nucleo/partida.gd")
const Cerebro := preload("res://ia/cerebro.gd")
const Version := preload("res://version.gd")

signal sala_cambiada
signal partida_empezada
signal sucesos_recibidos(sucesos: Array, vista: Dictionary)
signal orden_rechazada(motivo: String)
signal sesion_cerrada(motivo: String)
signal anfitriones_cambiados
signal conexion_cambiada(conectado: bool)

const PUERTO := 24690          # partida (ENet) y, en UDP aparte, PUERTO + 1 para encontrarse
const PROTOCOLO := 2
const FIRMA := "salyobsidiana"
const RUTA_GUARDADA := "user://partida.sav"
const NOMBRES_IA := ["Yara", "Tomé", "Inti", "Nayeli", "Bruno", "Caoba"]
const MAX_ASIENTOS := 4

var asientos: Array = []        # [{nombre, ia (-1 persona), id, par, ausente}]
var opciones := {"forma": 0, "meta": 10, "volcan": true}
var yo := -1                    # mi asiento
var anfitrion := false
var en_partida := false
var partida: Partida            # solo en el anfitrión
var ultima_vista := {}
var anfitriones := {}           # ip -> {nombre, jugadores, visto}

var ritmo := 1.0                # las pruebas lo ponen a 0 para no esperar
var _azar := RandomNumberGenerator.new()
var _espera_ia := 0.0
var _oido: PacketPeerUDP        # anfitrión: responde a quien busca
var _buscador: Buscador         # invitado: busca
var _jubilados: Array = []      # buscadores parados cuyo hilo aún no ha terminado
var _uniendo := false
var _ip := ""                   # invitado: a quién volver si se corta
var reconectando := false
var _t_intento := 0.0
var _fin_reintentos := 0

const SEG_REINTENTOS := 120


func _ready() -> void:
	_azar.randomize()
	multiplayer.peer_disconnected.connect(_par_fuera)
	multiplayer.connected_to_server.connect(_conectado)
	multiplayer.peer_connected.connect(_dar_paciencia)
	multiplayer.connection_failed.connect(func() -> void:
		if not reconectando:
			cerrar.call_deferred("No se pudo entrar en la partida"))
	multiplayer.server_disconnected.connect(_corte)


func _process(dt: float) -> void:
	_atender_busquedas()
	_recoger_hallados()
	if reconectando:
		_reintentar(dt)
	if anfitrion and en_partida:
		_mover_ia(dt)


# ------------------------------------------------------------------ sala

func crear_sala(en_red := true) -> String:
	cerrar()
	if en_red:
		var par := ENetMultiplayerPeer.new()
		if par.create_server(PUERTO, 8) != OK:
			return "Ya hay una partida abierta en este dispositivo"
		multiplayer.multiplayer_peer = par
		_oido = PacketPeerUDP.new()
		if _oido.bind(PUERTO + 1) != OK:
			_oido = null
		Actualizador.servir(true)
	anfitrion = true
	yo = 0
	asientos = [{"nombre": Ajustes.nombre, "ia": -1, "id": Ajustes.id, "par": 1, "ausente": false}]
	sala_cambiada.emit()
	return ""


func unirse(ip: String) -> String:
	cerrar()
	buscar(false)
	var par := ENetMultiplayerPeer.new()
	if not ip.is_valid_ip_address() or par.create_client(ip, PUERTO) != OK:
		return "Esa dirección no es válida"
	multiplayer.multiplayer_peer = par
	_ip = ip
	_uniendo = true
	# Si nadie responde, ENet tarda mucho en rendirse.
	get_tree().create_timer(8.0).timeout.connect(func() -> void:
		if _uniendo and multiplayer.multiplayer_peer == par:
			cerrar("Nadie responde en esa dirección"))
	return ""


func agregar_ia(niv: int) -> void:
	if anfitrion and asientos.size() < MAX_ASIENTOS:
		var usados := asientos.map(func(a: Dictionary) -> String: return a.nombre)
		var libres := NOMBRES_IA.filter(func(n: String) -> bool: return not n in usados)
		asientos.append({"nombre": libres[_azar.randi() % libres.size()], "ia": niv, "id": "", "par": 0, "ausente": false})
		_difundir_sala()


func quitar(i: int) -> void:
	if anfitrion and not en_partida and i > 0 and i < asientos.size():
		var par: int = asientos[i].par
		asientos.remove_at(i)
		if par > 1:
			multiplayer.multiplayer_peer.disconnect_peer(par)
		_difundir_sala()


func cambiar_opciones(o: Dictionary) -> void:
	if anfitrion:
		opciones.merge(o, true)
		_difundir_sala()


func empezar() -> String:
	if not anfitrion or asientos.size() < 2:
		return "Hacen falta al menos 2 jugadores"
	partida = Partida.new()
	partida.nueva(asientos.map(func(a: Dictionary) -> String: return a.nombre),
		asientos.map(func(a: Dictionary) -> int: return a.ia), opciones)
	_arrancar()
	return ""


func hay_guardada() -> bool:
	return FileAccess.file_exists(RUTA_GUARDADA)


## Recupera la última partida de este dispositivo. Las demás personas vuelven a entrar y ocupan su sitio.
func continuar() -> String:
	var f := FileAccess.open(RUTA_GUARDADA, FileAccess.READ)
	var d: Variant = f.get_var() if f else null
	if typeof(d) != TYPE_DICTIONARY or d.get("protocolo") != PROTOCOLO:
		borrar_guardada()
		return "La partida guardada no se puede recuperar"
	var en_red: bool = d.asientos.any(func(a: Dictionary) -> bool: return a.ia < 0 and a.id != Ajustes.id)
	var error := crear_sala(en_red)
	if error != "":
		return error
	asientos = d.asientos
	opciones = d.opciones
	for i in asientos.size():
		if asientos[i].id == Ajustes.id:
			yo = i
			asientos[i].par = 1
		elif asientos[i].ia < 0:
			asientos[i].par = 0
			asientos[i].ausente = true
	partida = Partida.new()
	partida.de_dic(d.partida)
	_arrancar()
	return ""


func borrar_guardada() -> void:
	if hay_guardada():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(RUTA_GUARDADA))


func cerrar(motivo := "") -> void:
	var habia := yo >= 0 or _uniendo or reconectando
	_uniendo = false
	reconectando = false
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	if _oido:
		_oido.close()
		_oido = null
		Actualizador.servir(false)
	asientos = []
	yo = -1
	anfitrion = false
	en_partida = false
	partida = null
	ultima_vista = {}
	if habia and motivo != "":
		sesion_cerrada.emit(motivo)


func _difundir_sala() -> void:
	var publica := asientos.map(func(a: Dictionary) -> Dictionary:
		return {"nombre": a.nombre, "ia": a.ia, "ausente": a.ausente})
	for i in asientos.size():
		if asientos[i].par > 1:
			_sala.rpc_id(asientos[i].par, publica, opciones, i)
	sala_cambiada.emit()


@rpc("authority", "call_remote", "reliable")
func _sala(lista: Array, op: Dictionary, mi_asiento: int) -> void:
	_uniendo = false
	asientos = lista
	opciones = op
	yo = mi_asiento
	sala_cambiada.emit()


# ------------------------------------------------------------------ entrar y salir

## Una wifi doméstica pierde paquetes a rachas: se tarda más en dar a alguien por perdido.
func _dar_paciencia(par: int) -> void:
	var enet := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if enet and enet.get_peer(par):
		enet.get_peer(par).set_timeout(64, 12000, 40000)


## El invitado ha perdido al anfitrión. En plena partida no se sale: se insiste hasta volver a su sitio.
func _corte() -> void:
	if not en_partida:
		cerrar.call_deferred("Se perdió la conexión con quien creó la partida")
	elif not reconectando:
		reconectando = true
		_t_intento = 0.0
		_fin_reintentos = Time.get_ticks_msec() + SEG_REINTENTOS * 1000
		conexion_cambiada.emit(false)


func _reintentar(dt: float) -> void:
	_t_intento -= dt
	if _t_intento > 0.0:
		return
	if Time.get_ticks_msec() > _fin_reintentos:
		cerrar("No se pudo recuperar la conexión. Puedes volver a entrar desde «Unirse».")
		return
	_t_intento = 5.0
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	var par := ENetMultiplayerPeer.new()
	if par.create_client(_ip, PUERTO) == OK:
		multiplayer.multiplayer_peer = par


func _conectado() -> void:
	_presentarse.rpc_id(1, PROTOCOLO, Ajustes.id, Ajustes.nombre)


@rpc("any_peer", "call_remote", "reliable")
func _presentarse(protocolo: int, id: String, nombre: String) -> void:
	if not anfitrion:
		return
	var par := multiplayer.get_remote_sender_id()
	if protocolo != PROTOCOLO:
		_echar(par, "Tenéis versiones distintas del juego: actualizad las dos")
		return
	if asientos.any(func(a: Dictionary) -> bool: return a.par == par):
		return
	for i in asientos.size():
		# Quien se cayó recupera su sitio con el mismo identificador de dispositivo.
		if i != yo and asientos[i].id == id and id != "":
			asientos[i].par = par
			asientos[i].ausente = false
			_difundir_sala()
			if en_partida:
				_empieza.rpc_id(par, partida.vista(i))
			return
	if en_partida:
		_echar(par, "La partida ya ha empezado")
	elif asientos.size() >= MAX_ASIENTOS:
		_echar(par, "La mesa está completa")
	else:
		asientos.append({"nombre": _nombre_libre(nombre), "ia": -1, "id": id.left(64), "par": par, "ausente": false})
		_difundir_sala()


func _nombre_libre(nombre: String) -> String:
	var limpio := nombre.strip_edges().left(12)
	if limpio == "":
		limpio = "Navegante"
	var res := limpio
	var n := 2
	while asientos.any(func(a: Dictionary) -> bool: return a.nombre == res):
		res = "%s %d" % [limpio.left(10), n]
		n += 1
	return res


func _echar(par: int, motivo: String) -> void:
	_despedida.rpc_id(par, motivo)
	# Con margen: cortar enseguida tiraría el aviso antes de que llegue. Lo normal es que se vaya solo.
	get_tree().create_timer(4.0).timeout.connect(func() -> void:
		if multiplayer.multiplayer_peer is ENetMultiplayerPeer and par in multiplayer.get_peers():
			multiplayer.multiplayer_peer.disconnect_peer(par))


@rpc("authority", "call_remote", "reliable")
func _despedida(motivo: String) -> void:
	_uniendo = true
	cerrar(motivo)


func _par_fuera(par: int) -> void:
	if not anfitrion:
		return
	for i in asientos.size():
		if asientos[i].par == par:
			if en_partida:
				asientos[i].par = 0
				asientos[i].ausente = true
			else:
				asientos.remove_at(i)
			_difundir_sala()
			return


# ------------------------------------------------------------------ partida

func _arrancar() -> void:
	en_partida = true
	_espera_ia = 2.0
	_guardar()
	for i in asientos.size():
		if asientos[i].par > 1:
			_empieza.rpc_id(asientos[i].par, partida.vista(i))
	ultima_vista = partida.vista(yo)
	partida_empezada.emit()


@rpc("authority", "call_remote", "reliable")
func _empieza(vista: Dictionary) -> void:
	en_partida = true
	ultima_vista = vista
	if reconectando:
		reconectando = false
		conexion_cambiada.emit(true)
	partida_empezada.emit()


## Punto único de entrada de las órdenes de este dispositivo.
func ordenar(o: Dictionary) -> void:
	if not en_partida or reconectando:
		return
	if anfitrion:
		o.j = yo
		_procesar(o, 1)
	else:
		_orden.rpc_id(1, o)


@rpc("any_peer", "call_remote", "reliable")
func _orden(o: Dictionary) -> void:
	if not anfitrion or not en_partida:
		return
	var par := multiplayer.get_remote_sender_id()
	for i in asientos.size():
		if asientos[i].par == par:
			o.j = i  # nadie puede jugar por otro, diga lo que diga la orden
			_procesar(o, par)
			return


func _procesar(o: Dictionary, par: int) -> bool:
	var r := partida.aplicar(o)
	if not r.ok:
		if par == 1:
			orden_rechazada.emit(r.error)
		elif par > 1:
			_rechazo.rpc_id(par, r.error)
		return false
	_espera_ia = _pausa(r.sucesos)
	for i in asientos.size():
		if i == yo or asientos[i].par > 1:
			var mios: Array = r.sucesos.map(func(s: Dictionary) -> Dictionary: return Partida.suceso_para(s, i))
			if i == yo:
				ultima_vista = partida.vista(i)
				sucesos_recibidos.emit(mios, ultima_vista)
			else:
				_sucesos.rpc_id(asientos[i].par, mios, partida.vista(i))
	if partida.fase == Partida.FIN:
		borrar_guardada()
	else:
		_guardar()
	return true


@rpc("authority", "call_remote", "reliable")
func _sucesos(lista: Array, vista: Dictionary) -> void:
	ultima_vista = vista
	sucesos_recibidos.emit(lista, vista)


@rpc("authority", "call_remote", "reliable")
func _rechazo(motivo: String) -> void:
	orden_rechazada.emit(motivo)


func _guardar() -> void:
	# Se escribe aparte y se renombra: un corte a mitad no estropea la partida guardada.
	var f := FileAccess.open(RUTA_GUARDADA + ".tmp", FileAccess.WRITE)
	if f:
		f.store_var({"protocolo": PROTOCOLO, "asientos": asientos, "opciones": opciones, "partida": partida.a_dic()})
		f.close()
		DirAccess.rename_absolute(ProjectSettings.globalize_path(RUTA_GUARDADA + ".tmp"), ProjectSettings.globalize_path(RUTA_GUARDADA))


## Tiempo para que se vea lo que acaba de pasar antes de que juegue la IA.
static func _pausa(sucesos: Array) -> float:
	var s := 0.55
	for x: Dictionary in sucesos:
		s += {"dados": 1.5, "produccion": 0.9, "erupcion": 2.2, "deriva": 0.9, "tormenta": 0.9, "faro": 0.5, "aldea": 0.4,
			"turno": 0.4, "carta": 0.9, "trato": 0.7}.get(x.t, 0.1)
	return s


func _mover_ia(dt: float) -> void:
	_espera_ia -= dt * (1.0 if ritmo > 0.0 else 1000.0)
	if _espera_ia > 0.0:
		return
	_espera_ia = 0.5
	for j: int in partida.pendientes():
		var a: Dictionary = asientos[j]
		if a.ia < 0 and not a.ausente:
			continue
		# Con una propuesta en la mesa, quien la hizo espera a que contesten todos.
		if j == partida.turno and partida.pendientes().size() > 1:
			continue
		var v := Partida.new()
		v.de_dic(partida.vista(j))
		if not _procesar(Cerebro.decidir(v, j, a.ia if a.ia >= 0 else Cerebro.NORMAL, _azar), 0):
			_procesar(Cerebro.salida(v, j), 0)
		return


# ------------------------------------------------------------------ encontrarse en la wifi

## Direcciones de este equipo en redes locales, con la wifi primero. Nunca la de datos móviles (ccmni, rmnet…):
## buscar ahí gastaría datos y molestaría a desconocidos.
static func mis_ips() -> Array:
	return ips_locales(IP.get_local_interfaces())


static func ips_locales(interfaces: Array) -> Array:
	var res: Array = []
	for prefijo: String in ["ap", "swlan", "wlan", "wl", "eth", "en"]:
		for i: Dictionary in interfaces:
			if not str(i.name).begins_with(prefijo):
				continue
			for ip: String in i.addresses:
				var privada := ip.begins_with("192.168.") or ip.begins_with("10.") \
					or (ip.begins_with("172.") and int(ip.get_slice(".", 1)) in range(16, 32))
				if privada and not ip in res:
					res.append(ip)
	return res


func _atender_busquedas() -> void:
	while _oido and _oido.get_available_packet_count() > 0:
		var datos := _oido.get_packet()
		if datos.size() < 64 and datos.get_string_from_utf8() == FIRMA + "?":
			_oido.set_dest_address(_oido.get_packet_ip(), _oido.get_packet_port())
			_oido.put_packet(JSON.stringify({"f": FIRMA, "nombre": asientos[0].nombre if asientos else "", "n": asientos.size(),
				"jugando": en_partida, "p": PROTOCOLO, "ver": Version.NUMERO, "base": Arranque.BASE,
				"parche": Actualizador.tam_parche()}).to_utf8_buffer())


func buscar(activo: bool) -> void:
	if _buscador:
		_buscador.seguir = false
		_jubilados.append(_buscador)
		_buscador = null
	anfitriones = {}
	if activo:
		_buscador = Buscador.new()
		_buscador.arrancar(mis_ips)


func _recoger_hallados() -> void:
	for b: Buscador in _jubilados.filter(func(x: Buscador) -> bool: return not x.hilo.is_alive()):
		b.hilo.wait_to_finish()
		_jubilados.erase(b)
	if _buscador == null:
		return
	for h: Array in _buscador.recoger():
		var d: Variant = JSON.parse_string(h[1])
		if typeof(d) != TYPE_DICTIONARY or d.get("f") != FIRMA:
			continue
		var antes: Dictionary = anfitriones.get(h[0], {})
		var ahora := {"nombre": str(d.get("nombre", "")).left(12), "jugadores": int(d.get("n", 0)), "jugando": bool(d.get("jugando", false)),
			"p": int(d.get("p", 1)), "ver": int(d.get("ver", 1)), "base": int(d.get("base", 1)), "parche": int(d.get("parche", 0))}
		anfitriones[h[0]] = ahora.merged({"visto": Time.get_ticks_msec()})
		if antes.is_empty() or antes.nombre != ahora.nombre or antes.jugadores != ahora.jugadores or antes.jugando != ahora.jugando:
			anfitriones_cambiados.emit()
	for ip: String in anfitriones.keys():
		if Time.get_ticks_msec() - anfitriones[ip].visto > 9000:
			anfitriones.erase(ip)
			anfitriones_cambiados.emit()


func _exit_tree() -> void:
	buscar(false)
	for b: Buscador in _jubilados:
		b.hilo.wait_to_finish()
	_jubilados = []


## Pregunta uno a uno a los 254 equipos de la red: muchos móviles descartan los avisos generales (broadcast).
## Va en su propio hilo porque enviar a una dirección donde no hay nadie puede quedarse bloqueado segundos,
## y en el principal congelaría la pantalla y la propia conexión.
class Buscador:
	extends RefCounted

	var hilo := Thread.new()
	var seguir := true
	var _cerrojo := Mutex.new()
	var _hallados: Array = []

	func arrancar(direcciones: Callable) -> void:
		hilo.start(_trabajar.bind(direcciones))

	func recoger() -> Array:
		_cerrojo.lock()
		var h := _hallados
		_hallados = []
		_cerrojo.unlock()
		return h

	func _trabajar(direcciones: Callable) -> void:
		var sonda := PacketPeerUDP.new()
		sonda.bind(0)
		sonda.set_broadcast_enabled(true)
		var pregunta := (FIRMA + "?").to_utf8_buffer()
		var conocidos := {"127.0.0.1": true}
		var proximo_barrido := 0
		while seguir:
			var lista: Array = conocidos.keys()
			var ips: Array = direcciones.call()
			for ip: String in ips:
				lista.append(ip.left(ip.rfind(".") + 1) + "255")
			# El barrido completo carga la wifi: uno al empezar y luego solo cada 12 segundos.
			if Time.get_ticks_msec() >= proximo_barrido:
				proximo_barrido = Time.get_ticks_msec() + 12000
				for ip: String in ips:
					for n in range(1, 255):
						lista.append(ip.left(ip.rfind(".") + 1) + str(n))
			for i in lista.size():
				if not seguir:
					break
				sonda.set_dest_address(lista[i], PUERTO + 1)
				sonda.put_packet(pregunta)
				if i % 8 == 7:
					OS.delay_msec(60)
					_leer(sonda, conocidos)
			for k in 10:
				if seguir:
					OS.delay_msec(100)
					_leer(sonda, conocidos)
		sonda.close()

	func _leer(sonda: PacketPeerUDP, conocidos: Dictionary) -> void:
		while sonda.get_available_packet_count() > 0:
			var datos := sonda.get_packet()
			if datos.size() > 0 and datos.size() <= 300:
				conocidos[sonda.get_packet_ip()] = true
				_cerrojo.lock()
				_hallados.append([sonda.get_packet_ip(), datos.get_string_from_utf8()])
				_cerrojo.unlock()
