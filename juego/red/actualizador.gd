extends Node
## Consigue parches: de otro móvil de la misma wifi (sin gastar datos) o de GitHub, solo si se pide.

const Version := preload("res://version.gd")
const PUERTO := 24692
const TAM_MAX := 40 * 1024 * 1024
const WEB := "https://github.com/abelponce03/sal-y-obsidiana/releases/latest/download/"

signal avance(parte: float)
signal terminado(error: String)          # vacío: instalado, falta reiniciar
signal hay_version(meta: Dictionary)     # respuesta a mirar_en_internet; vacío: no hay nada nuevo

var _servidor: TCPServer
var _clientes: Array = []                # [{s, datos, pos}]
var _baja: StreamPeerTCP
var _recibido := PackedByteArray()
var _limite := 0
var _ip := ""
var _intentos := 0

const INTENTOS := 6
const PACIENCIA := 7000   # milisegundos sin recibir nada antes de volver a probar
var _texto_meta := ""
var _http: HTTPRequest


# ------------------------------------------------------------------ dar

## Bytes que ocupa el parche que este móvil puede pasar a otros; 0 si no tiene.
static func tam_parche() -> int:
	return int(Arranque.parche.get("tam", 0))


func servir(activo: bool) -> void:
	if _servidor:
		_servidor.stop()
		_servidor = null
	_clientes = []
	if activo and tam_parche() > 0:
		_servidor = TCPServer.new()
		if _servidor.listen(PUERTO) != OK:
			_servidor = null


## Formato: longitud de la cabecera (4 bytes), cabecera, parche.
static func empaquetar(texto: String, pck: PackedByteArray) -> PackedByteArray:
	var t := texto.to_utf8_buffer()
	var r := PackedByteArray()
	r.resize(4)
	r.encode_u32(0, t.size())
	r.append_array(t)
	r.append_array(pck)
	return r


func _atender() -> void:
	while _servidor.is_connection_available():
		var s := _servidor.take_connection()
		if _clientes.size() < 4:
			_clientes.append({"s": s, "pos": 0, "datos": empaquetar(FileAccess.get_file_as_string(Arranque.META),
				FileAccess.get_file_as_bytes(Arranque.PCK))})
	for c: Dictionary in _clientes.duplicate():
		c.s.poll()
		if c.s.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			_clientes.erase(c)
		elif c.pos < c.datos.size():
			var r: Array = c.s.put_partial_data(c.datos.slice(c.pos, c.pos + 65536))
			if r[0] == OK:
				c.pos += r[1]


# ------------------------------------------------------------------ recibir

func pedir_a(ip: String) -> void:
	_ip = ip
	_intentos = 0
	_conectar()


func _conectar() -> void:
	_intentos += 1
	_recibido = PackedByteArray()
	_limite = Time.get_ticks_msec() + PACIENCIA
	_baja = StreamPeerTCP.new()
	_baja.connect_to_host(_ip, PUERTO)


func _process(_dt: float) -> void:
	if _servidor:
		_atender()
	if _baja:
		_recibir()


func _recibir() -> void:
	_baja.poll()
	if _baja.get_status() == StreamPeerTCP.STATUS_CONNECTED:
		var n := _baja.get_available_bytes()
		if n > 0:
			_recibido.append_array(_baja.get_data(n)[1])
			_limite = Time.get_ticks_msec() + PACIENCIA
	if _recibido.size() >= 4:
		var lm := _recibido.decode_u32(0)
		if lm > 8192:
			_acabar("Lo recibido no es una actualización")
			return
		if _recibido.size() >= 4 + lm:
			var texto := _recibido.slice(4, 4 + lm).get_string_from_utf8()
			var m := Arranque.leer_meta(texto)
			if m.is_empty() or int(m.tam) > TAM_MAX:
				_acabar("La actualización no es auténtica")
				return
			var llevo := _recibido.size() - 4 - lm
			avance.emit(clampf(llevo / float(m.tam), 0.0, 1.0))
			if llevo >= int(m.tam):
				_acabar(instalar(texto, _recibido.slice(4 + lm)))
				return
	# Una wifi con pérdidas corta a menudo: se insiste solo. Un error inmediato también espera, para no machacar.
	if Time.get_ticks_msec() > _limite:
		_baja.disconnect_from_host()
		if _intentos < INTENTOS:
			_conectar()
		else:
			_acabar("La wifi va muy mal. Acercad los móviles y volved a intentarlo.")


func _acabar(error: String) -> void:
	if _baja:
		_baja.disconnect_from_host()
	_baja = null
	_recibido = PackedByteArray()
	terminado.emit(error)


## Comprueba firma, tamaño, contenido y que no sea una vuelta atrás; solo entonces lo guarda.
static func instalar(texto: String, pck: PackedByteArray, clave := Arranque.CLAVE) -> String:
	var m := Arranque.leer_meta(texto, clave)
	if m.is_empty() or not Arranque.pck_correcto(m, pck):
		return "La actualización no es auténtica o llegó dañada"
	if int(m.base) != Arranque.BASE:
		return "Esta actualización necesita instalar el juego de nuevo"
	if int(m.numero) <= Version.NUMERO:
		return "Ya tienes esa versión o una más nueva"
	Arranque.descartar()
	# La cabecera va al final: si algo se corta antes, el arranque no ve ningún parche.
	for par: Array in [[Arranque.PCK, pck], [Arranque.META, texto.to_utf8_buffer()]]:
		var f := FileAccess.open(par[0], FileAccess.WRITE)
		if f == null or not f.store_buffer(par[1]):
			Arranque.descartar()
			return "No hay espacio para la actualización"
		f.close()
	return ""


# ------------------------------------------------------------------ internet, solo cuando se pide

func mirar_en_internet() -> void:
	_pedir_web("parche.json", 8192, func(cuerpo: PackedByteArray) -> void:
		_texto_meta = cuerpo.get_string_from_utf8()
		var m := Arranque.leer_meta(_texto_meta)
		hay_version.emit(m if not m.is_empty() and int(m.numero) > Version.NUMERO else {}))


func bajar_de_internet() -> void:
	_pedir_web("parche.pck", TAM_MAX, func(cuerpo: PackedByteArray) -> void: terminado.emit(instalar(_texto_meta, cuerpo)))


func _pedir_web(archivo: String, tope: int, listo: Callable) -> void:
	if _http:
		_http.queue_free()
	_http = HTTPRequest.new()
	_http.body_size_limit = tope
	_http.timeout = 0.0 if tope > 8192 else 20.0
	add_child(_http)
	_http.request_completed.connect(func(res: int, codigo: int, _c: PackedStringArray, cuerpo: PackedByteArray) -> void:
		if res == HTTPRequest.RESULT_SUCCESS and codigo == 200:
			listo.call(cuerpo)
		elif res == HTTPRequest.RESULT_SUCCESS and codigo == 404:
			hay_version.emit({})  # la última publicación no trae parche
		else:
			terminado.emit("No hay conexión con internet"))
	if _http.request(WEB + archivo) != OK:
		terminado.emit("No hay conexión con internet")
