extends RefCounted
## Reglas completas de una partida. Recibe órdenes, las valida y devuelve sucesos; no toca la pantalla ni la red.
## Con la misma semilla y las mismas órdenes, el resultado es siempre el mismo.

const Tablero := preload("res://nucleo/tablero.gd")

enum { COLOCAR, LANZAR, DESCARTAR, TORMENTA, TURNO, FIN }
enum { VIENTO, MAREA, SENDAS, TRIBUTO, RELIQUIA }
const CARTAS := ["Cambio de viento", "Buena marea", "Sendas ocultas", "Tributo del mar", "Reliquia"]
const MAZO := [9, 4, 4, 3, 4]
#                      bambú coral cacao sal obsidiana
const COSTE_SENDERO := [1, 0, 0, 1, 0]
const COSTE_ALDEA := [1, 2, 1, 0, 0]
const COSTE_FARO := [0, 1, 0, 2, 2]
const COSTE_HALLAZGO := [0, 0, 2, 0, 1]
const MAX_SENDEROS := 14
const MAX_ALDEAS := 5
const MAX_FAROS := 4
const TOPE_MANO := 8
const MIN_RUTA := 6
const MIN_CARTOGRAFIA := 8
const CALOR_ERUPCION := 3
const MAX_OFERTAS := 4

var tablero := Tablero.new()
var azar := RandomNumberGenerator.new()
var meta := 10
var con_volcan := true
var jugadores: Array = []        # [{nombre, ia, rec[5], cartas[], nuevas[], jugadas[5], n_rec, n_cartas}]
var fase := COLOCAR
var turno := 0
var ronda := 0
var dados := [0, 0]
var senderos: PackedInt32Array   # dueño por borde, -1 libre
var dueno: PackedInt32Array      # dueño por cruce, -1 libre
var nivel: PackedInt32Array      # 0 nada, 1 aldea, 2 faro
var tormenta := 0
var viento := 0
var calor := 0
var ceniza: Array = []
var mazo: Array = []
var n_mazo := 0
var orden_colocar: Array = []
var paso_colocar := 0
var ultimo_cruce := -1           # al colocar: la aldea que espera su sendero
var por_descartar := {}          # jugador -> cuántas
var fase_vuelta := TURNO         # adónde se vuelve tras mover la tormenta
var gratis := 0
var carta_jugada := false
var oferta := {}                 # {da, pide, resp{jugador: bool}}
var ofertas_turno := 0
var ruta := -1
var cartografo := -1
var ganador := -1
var es_vista := false

var _sucesos: Array = []


func nueva(nombres: Array, ias: Array, opciones := {}) -> void:
	if opciones.has("semilla"):
		azar.seed = opciones.semilla
	else:
		azar.randomize()
	meta = opciones.get("meta", 10)
	con_volcan = opciones.get("volcan", true)
	tablero.generar(opciones.get("forma", 0), azar)
	jugadores = []
	for i in nombres.size():
		jugadores.append({"nombre": nombres[i], "ia": ias[i], "rec": [0, 0, 0, 0, 0], "cartas": [], "nuevas": [],
			"jugadas": [0, 0, 0, 0, 0], "n_rec": 0, "n_cartas": 0})
	senderos = _llenar(tablero.bordes.size(), -1)
	dueno = _llenar(tablero.cruces.size(), -1)
	nivel = _llenar(tablero.cruces.size(), 0)
	tormenta = tablero.volcan()
	viento = azar.randi_range(0, 5)
	mazo = []
	for c in MAZO.size():
		for k: int in MAZO[c]:
			mazo.append(c)
	tablero._barajar(mazo, azar)
	n_mazo = mazo.size()
	var primero := azar.randi_range(0, jugadores.size() - 1)
	orden_colocar = []
	for i in jugadores.size():
		orden_colocar.append((primero + i) % jugadores.size())
	var vuelta := orden_colocar.duplicate()
	vuelta.reverse()
	orden_colocar.append_array(vuelta)
	turno = orden_colocar[0]


static func _llenar(n: int, v: int) -> PackedInt32Array:
	var a := PackedInt32Array()
	a.resize(n)
	a.fill(v)
	return a


# ------------------------------------------------------------------ consultas

static func suma(a: Array) -> int:
	return a[0] + a[1] + a[2] + a[3] + a[4]


func puede_pagar(j: int, coste: Array) -> bool:
	for k in 5:
		if jugadores[j].rec[k] < coste[k]:
			return false
	return true


func cuantos_senderos(j: int) -> int:
	return senderos.count(j)


func cuantas(j: int, niv: int) -> int:
	var n := 0
	for c in dueno.size():
		if dueno[c] == j and nivel[c] == niv:
			n += 1
	return n


func puntos_publicos(j: int) -> int:
	return cuantas(j, 1) + 2 * cuantas(j, 2) + (2 if ruta == j else 0) + (2 if cartografo == j else 0)


func puntos(j: int) -> int:
	return puntos_publicos(j) + jugadores[j].cartas.count(RELIQUIA) + jugadores[j].nuevas.count(RELIQUIA)


func cruce_libre(c: int) -> bool:
	if dueno[c] >= 0:
		return false
	for v: int in tablero.cruce_vecinos[c]:
		if dueno[v] >= 0:
			return false
	return true


func aldea_valida(j: int, c: int) -> bool:
	if c < 0 or c >= dueno.size() or not cruce_libre(c):
		return false
	if fase == COLOCAR:
		return ultimo_cruce < 0
	if cuantas(j, 1) >= MAX_ALDEAS:
		return false
	for e: int in tablero.cruce_bordes[c]:
		if senderos[e] == j:
			return true
	return false


func sendero_valido(j: int, e: int) -> bool:
	if e < 0 or e >= senderos.size() or senderos[e] >= 0:
		return false
	if fase == COLOCAR:
		return ultimo_cruce >= 0 and ultimo_cruce in tablero.bordes[e]
	if cuantos_senderos(j) >= MAX_SENDEROS:
		return false
	for c: int in tablero.bordes[e]:
		if dueno[c] == j:
			return true
		if dueno[c] < 0:
			for o: int in tablero.cruce_bordes[c]:
				if senderos[o] == j:
					return true
	return false


func faro_valido(j: int, c: int) -> bool:
	return c >= 0 and c < dueno.size() and dueno[c] == j and nivel[c] == 1 and cuantas(j, 2) < MAX_FAROS


func aldeas_posibles(j: int) -> Array:
	return range(dueno.size()).filter(func(c: int) -> bool: return aldea_valida(j, c))


func senderos_posibles(j: int) -> Array:
	return range(senderos.size()).filter(func(e: int) -> bool: return sendero_valido(j, e))


func faros_posibles(j: int) -> Array:
	return range(dueno.size()).filter(func(c: int) -> bool: return faro_valido(j, c))


## Cuántos iguales pide el mercado a este jugador por cada recurso.
func tasas(j: int) -> Array:
	var t := [4, 4, 4, 4, 4]
	for c in dueno.size():
		if dueno[c] == j and tablero.cruce_muelle[c] >= 0:
			var r: int = tablero.muelles[tablero.cruce_muelle[c]].rec
			if r < 0:
				for k in 5:
					t[k] = mini(t[k], 3)
			else:
				t[r] = 2
	return t


func victimas(j: int, loseta: int) -> Array:
	var res: Array = []
	for c: int in tablero.loseta_cruces[loseta]:
		var d := dueno[c]
		if d >= 0 and d != j and jugadores[d].n_rec > 0 and not d in res:
			res.append(d)
	return res


## Loseta a la que irá la tormenta si deriva ahora, y el viento con el que lo hará.
func proxima_deriva() -> Dictionary:
	var l: Dictionary = tablero.losetas[tormenta]
	for k in 6:
		var v := (viento + k) % 6
		var d := tablero.loseta_en(Vector2i(l.q, l.r) + Tablero.DIRS[v])
		if d >= 0:
			return {"loseta": d, "viento": v}
	return {"loseta": tormenta, "viento": viento}


## Longitud del camino continuo más largo; las construcciones rivales lo cortan.
func largo_ruta(j: int) -> int:
	var mejor := 0
	var usados := {}
	for e in senderos.size():
		if senderos[e] == j:
			for c: int in tablero.bordes[e]:
				usados.clear()
				usados[e] = true
				mejor = maxi(mejor, 1 + _seguir(j, tablero.otro(e, c), usados))
	return mejor


func _seguir(j: int, c: int, usados: Dictionary) -> int:
	if dueno[c] >= 0 and dueno[c] != j:
		return 0
	var mejor := 0
	for e: int in tablero.cruce_bordes[c]:
		if senderos[e] == j and not usados.has(e):
			usados[e] = true
			mejor = maxi(mejor, 1 + _seguir(j, tablero.otro(e, c), usados))
			usados.erase(e)
	return mejor


func losetas_tocadas(j: int) -> int:
	var vistas := {}
	for c in dueno.size():
		if dueno[c] == j:
			for l: int in tablero.cruce_losetas[c]:
				vistas[l] = true
	return vistas.size()


## Quién tiene que hacer algo ahora mismo.
func pendientes() -> Array:
	if fase == FIN:
		return []
	if fase == DESCARTAR:
		return por_descartar.keys()
	if not oferta.is_empty():
		var faltan: Array = []
		for j in jugadores.size():
			if j != turno and not oferta.resp.has(j):
				faltan.append(j)
		if not faltan.is_empty():
			return faltan + [turno]
	return [turno]


# ------------------------------------------------------------------ órdenes

## Aplica una orden {t, j, ...}. Devuelve {ok, error, sucesos}.
func aplicar(o: Dictionary) -> Dictionary:
	_sucesos = []
	var error := _validar_y_hacer(o)
	if error != "":
		return {"ok": false, "error": error, "sucesos": []}
	_contar()
	_comprobar_final()
	return {"ok": true, "error": "", "sucesos": _sucesos}


func _validar_y_hacer(o: Dictionary) -> String:
	if es_vista:
		return "Una vista no se puede modificar"
	if fase == FIN:
		return "La partida ha terminado"
	if typeof(o.get("j")) != TYPE_INT or o.j < 0 or o.j >= jugadores.size():
		return "Jugador desconocido"
	var j: int = o.j
	match o.get("t", ""):
		"descartar": return _descartar(j, o.get("rec"))
		"responder": return _responder(j, o.get("si"))
	if j != turno:
		return "No es tu turno"
	match o.t:
		"lanzar": return _lanzar(j)
		"aldea": return _aldea(j, _entero(o, "c"))
		"sendero": return _sendero(j, _entero(o, "e"))
		"faro": return _faro(j, _entero(o, "c"))
		"hallazgo": return _hallazgo(j)
		"tormenta": return _mover_tormenta(j, _entero(o, "loseta"), _entero(o, "de"))
		"mercado": return _mercado(j, _entero(o, "da"), _entero(o, "pide"))
		"proponer": return _proponer(j, o.get("da"), o.get("pide"))
		"cerrar": return _cerrar(j, _entero(o, "con"))
		"retirar": return _retirar(j)
		"jugar": return _jugar(j, o)
		"terminar": return _terminar(j)
	return "Orden desconocida"


static func _entero(o: Dictionary, k: String) -> int:
	return o[k] if typeof(o.get(k)) == TYPE_INT else -1


## Las órdenes llegan por la red: aquí se descarta cualquier cosa que no sean cinco cantidades normales.
static func _cinco(a: Variant) -> bool:
	if typeof(a) != TYPE_ARRAY or a.size() != 5:
		return false
	for v: Variant in a:
		if typeof(v) != TYPE_INT or v < 0 or v > 99:
			return false
	return true


func _suceso(t: String, datos := {}) -> void:
	var s := {"t": t}
	s.merge(datos)
	_sucesos.append(s)


func _pagar(j: int, coste: Array) -> void:
	for k in 5:
		jugadores[j].rec[k] -= coste[k]


func _dar(j: int, rec: Array) -> void:
	for k in 5:
		jugadores[j].rec[k] += rec[k]


func _contar() -> void:
	for p: Dictionary in jugadores:
		p.n_rec = suma(p.rec)
		p.n_cartas = p.cartas.size() + p.nuevas.size()
	n_mazo = mazo.size()


func _lanzar(j: int) -> String:
	if fase != LANZAR:
		return "Ahora no se lanzan los dados"
	dados = [azar.randi_range(1, 6), azar.randi_range(1, 6)]
	var total: int = dados[0] + dados[1]
	_suceso("dados", {"j": j, "a": dados[0], "b": dados[1]})
	if total == 7:
		if con_volcan:
			calor += 1
			_suceso("calor", {"calor": calor})
			if calor >= CALOR_ERUPCION:
				_erupcion()
		por_descartar = {}
		for i in jugadores.size():
			var sobra := suma(jugadores[i].rec) - TOPE_MANO
			if sobra > 0:
				por_descartar[i] = sobra
		fase_vuelta = TURNO
		fase = TORMENTA if por_descartar.is_empty() else DESCARTAR
		return ""
	_producir(total)
	fase = TURNO
	if dados[0] == dados[1]:
		var d := proxima_deriva()
		var antes := tormenta
		tormenta = d.loseta
		viento = posmod(d.viento + azar.randi_range(-1, 1), 6)
		_suceso("deriva", {"de": antes, "a": tormenta, "viento": viento})
	return ""


func _producir(total: int) -> void:
	var reparto: Array = []
	for l in tablero.losetas.size():
		if tablero.losetas[l].num != total or l == tormenta:
			continue
		for c: int in tablero.loseta_cruces[l]:
			if dueno[c] >= 0:
				var n := nivel[c] + (1 if l in ceniza else 0)
				var tipo: int = tablero.losetas[l].tipo
				jugadores[dueno[c]].rec[tipo] += n
				reparto.append({"j": dueno[c], "loseta": l, "c": c, "rec": tipo, "n": n})
	_suceso("produccion", {"total": total, "reparto": reparto})


func _erupcion() -> void:
	calor = 0
	var candidatas := range(tablero.losetas.size()).filter(
		func(l: int) -> bool: return tablero.losetas[l].tipo != Tablero.VOLCAN and not l in ceniza)
	tablero._barajar(candidatas, azar)
	ceniza = candidatas.slice(0, 2)
	_suceso("erupcion", {"losetas": ceniza.duplicate()})


func _descartar(j: int, rec: Variant) -> String:
	if fase != DESCARTAR or not por_descartar.has(j):
		return "No tienes que descartar"
	if not _cinco(rec) or suma(rec) != por_descartar[j]:
		return "Tienes que descartar exactamente %d" % por_descartar[j]
	if not puede_pagar(j, rec):
		return "No tienes esos recursos"
	_pagar(j, rec)
	por_descartar.erase(j)
	_suceso("descarte", {"j": j, "rec": rec, "n": suma(rec)})
	if por_descartar.is_empty():
		fase = TORMENTA
	return ""


func _mover_tormenta(j: int, l: int, de: int) -> String:
	if fase != TORMENTA:
		return "Ahora no se mueve la tormenta"
	if l < 0 or l >= tablero.losetas.size() or l == tormenta:
		return "Lleva la tormenta a otra loseta"
	if de >= 0 and not de in victimas(j, l):
		return "Ahí no hay nada que rescatar de ese rival"
	var antes := tormenta
	tormenta = l
	_suceso("tormenta", {"j": j, "de": antes, "a": l})
	if de >= 0:
		var bolsa: Array = []
		for k in 5:
			for n: int in jugadores[de].rec[k]:
				bolsa.append(k)
		var r: int = bolsa[azar.randi_range(0, bolsa.size() - 1)]
		jugadores[de].rec[r] -= 1
		jugadores[j].rec[r] += 1
		_suceso("rescate", {"j": j, "de": de, "rec": r})
	fase = fase_vuelta
	return ""


func _en_turno() -> String:
	return "" if fase == TURNO else "Ahora no se puede"


func _aldea(j: int, c: int) -> String:
	if fase != COLOCAR and fase != TURNO:
		return "Ahora no se puede"
	if not aldea_valida(j, c):
		return "Ahí no cabe una aldea"
	if fase == TURNO:
		if not puede_pagar(j, COSTE_ALDEA):
			return "Te faltan recursos para la aldea"
		_pagar(j, COSTE_ALDEA)
	dueno[c] = j
	nivel[c] = 1
	_suceso("aldea", {"j": j, "c": c})
	if fase == COLOCAR:
		ultimo_cruce = c
		if paso_colocar >= jugadores.size():
			var reparto: Array = []
			for l: int in tablero.cruce_losetas[c]:
				var tipo: int = tablero.losetas[l].tipo
				if tipo != Tablero.VOLCAN:
					jugadores[j].rec[tipo] += 1
					reparto.append({"j": j, "loseta": l, "c": c, "rec": tipo, "n": 1})
			_suceso("produccion", {"total": 0, "reparto": reparto})
	else:
		oferta = {}
	_honores()
	return ""


func _sendero(j: int, e: int) -> String:
	if fase != COLOCAR and fase != TURNO:
		return "Ahora no se puede"
	if not sendero_valido(j, e):
		return "Ahí no cabe un sendero"
	if fase == TURNO:
		if gratis > 0:
			gratis -= 1
		elif not puede_pagar(j, COSTE_SENDERO):
			return "Te faltan recursos para el sendero"
		else:
			_pagar(j, COSTE_SENDERO)
		oferta = {}
	senderos[e] = j
	_suceso("sendero", {"j": j, "e": e})
	if fase == COLOCAR:
		ultimo_cruce = -1
		paso_colocar += 1
		if paso_colocar >= orden_colocar.size():
			turno = orden_colocar[0]
			ronda = 1
			fase = LANZAR
			_suceso("empieza", {"j": turno})
		else:
			turno = orden_colocar[paso_colocar]
		_suceso("turno", {"j": turno})
	elif gratis > 0 and senderos_posibles(j).is_empty():
		gratis = 0
	_honores()
	return ""


func _faro(j: int, c: int) -> String:
	if _en_turno() != "":
		return _en_turno()
	if not faro_valido(j, c):
		return "Un faro sustituye a una aldea tuya"
	if not puede_pagar(j, COSTE_FARO):
		return "Te faltan recursos para el faro"
	_pagar(j, COSTE_FARO)
	nivel[c] = 2
	oferta = {}
	_suceso("faro", {"j": j, "c": c})
	return ""


func _hallazgo(j: int) -> String:
	if _en_turno() != "":
		return _en_turno()
	if mazo.is_empty():
		return "No quedan hallazgos"
	if not puede_pagar(j, COSTE_HALLAZGO):
		return "Te faltan recursos para el hallazgo"
	_pagar(j, COSTE_HALLAZGO)
	var carta: int = mazo.pop_back()
	jugadores[j].nuevas.append(carta)
	oferta = {}
	_suceso("hallazgo", {"j": j, "carta": carta})
	return ""


func _mercado(j: int, da: int, pide: int) -> String:
	if _en_turno() != "":
		return _en_turno()
	if da < 0 or da > 4 or pide < 0 or pide > 4 or da == pide:
		return "Elige dos recursos distintos"
	var t: int = tasas(j)[da]
	if jugadores[j].rec[da] < t:
		return "El mercado te pide %d de %s" % [t, Tablero.RECURSOS[da]]
	jugadores[j].rec[da] -= t
	jugadores[j].rec[pide] += 1
	oferta = {}
	_suceso("mercado", {"j": j, "da": da, "n": t, "pide": pide})
	return ""


func _proponer(j: int, da: Variant, pide: Variant) -> String:
	if _en_turno() != "":
		return _en_turno()
	if not _cinco(da) or not _cinco(pide) or suma(da) == 0 or suma(pide) == 0:
		return "Indica qué das y qué pides"
	for k in 5:
		if da[k] > 0 and pide[k] > 0:
			return "No se puede dar y pedir lo mismo"
	if not puede_pagar(j, da):
		return "No tienes lo que ofreces"
	if ofertas_turno >= MAX_OFERTAS:
		return "Ya has hecho %d propuestas este turno" % MAX_OFERTAS
	ofertas_turno += 1
	oferta = {"da": da.duplicate(), "pide": pide.duplicate(), "resp": {}}
	_suceso("oferta", {"j": j, "da": da, "pide": pide})
	return ""


func _responder(j: int, si: Variant) -> String:
	if oferta.is_empty() or j == turno or typeof(si) != TYPE_BOOL:
		return "No hay ninguna propuesta que responder"
	if si and not puede_pagar(j, oferta.pide):
		return "No tienes lo que te piden"
	oferta.resp[j] = si
	_suceso("respuesta", {"j": j, "si": si})
	return ""


func _cerrar(j: int, con: int) -> String:
	if oferta.is_empty() or not oferta.resp.get(con, false):
		return "Ese rival no ha aceptado"
	if not puede_pagar(j, oferta.da) or not puede_pagar(con, oferta.pide):
		return "Alguien ya no tiene los recursos"
	_pagar(j, oferta.da)
	_dar(j, oferta.pide)
	_pagar(con, oferta.pide)
	_dar(con, oferta.da)
	_suceso("trato", {"j": j, "con": con, "da": oferta.da, "pide": oferta.pide})
	oferta = {}
	return ""


func _retirar(_j: int) -> String:
	if oferta.is_empty():
		return "No hay ninguna propuesta"
	oferta = {}
	_suceso("retirada", {})
	return ""


func _jugar(j: int, o: Dictionary) -> String:
	var carta := _entero(o, "carta")
	if carta < 0 or carta >= RELIQUIA:
		return "Esa carta no se juega"
	if carta_jugada:
		return "Solo un hallazgo por turno"
	if not carta in jugadores[j].cartas:
		return "No tienes esa carta, o la acabas de comprar"
	if fase != TURNO and not (fase == LANZAR and carta == VIENTO):
		return "Ahora no se puede"
	if gratis > 0:
		return "Coloca antes tus senderos gratis"
	match carta:
		VIENTO:
			fase_vuelta = fase
			fase = TORMENTA
		MAREA:
			var rec: Variant = o.get("rec")
			if not _cinco(rec) or suma(rec) != 2:
				return "Elige 2 recursos"
			_dar(j, rec)
			_suceso("marea", {"j": j, "rec": rec})
		SENDAS:
			if senderos_posibles(j).is_empty():
				return "No tienes dónde colocar senderos"
			gratis = mini(2, MAX_SENDEROS - cuantos_senderos(j))
		TRIBUTO:
			var r := _entero(o, "pide")
			if r < 0 or r > 4:
				return "Nombra un recurso"
			var pagan: Array = []
			for i in jugadores.size():
				if i != j and jugadores[i].rec[r] > 0:
					jugadores[i].rec[r] -= 1
					jugadores[j].rec[r] += 1
					pagan.append(i)
			_suceso("tributo", {"j": j, "rec": r, "pagan": pagan})
	jugadores[j].cartas.erase(carta)
	jugadores[j].jugadas[carta] += 1
	carta_jugada = true
	oferta = {}
	_sucesos.push_front({"t": "carta", "j": j, "carta": carta})
	return ""


func _terminar(j: int) -> String:
	if _en_turno() != "":
		return _en_turno()
	jugadores[j].cartas.append_array(jugadores[j].nuevas)
	jugadores[j].nuevas = []
	oferta = {}
	ofertas_turno = 0
	gratis = 0
	carta_jugada = false
	turno = (turno + 1) % jugadores.size()
	if turno == orden_colocar[0]:
		ronda += 1
	fase = LANZAR
	_suceso("turno", {"j": turno})
	return ""


func _honores() -> void:
	var largos: Array = []
	var tocadas: Array = []
	for j in jugadores.size():
		largos.append(largo_ruta(j))
		tocadas.append(losetas_tocadas(j))
	var r := _titular(largos, MIN_RUTA, ruta)
	if r != ruta:
		ruta = r
		_suceso("ruta", {"j": r, "n": 0 if r < 0 else largos[r]})
	var c := _titular(tocadas, MIN_CARTOGRAFIA, cartografo)
	if c != cartografo:
		cartografo = c
		_suceso("cartografia", {"j": c, "n": 0 if c < 0 else tocadas[c]})


static func _titular(valores: Array, minimo: int, actual: int) -> int:
	var tope: int = valores.max()
	if tope < minimo:
		return -1
	if actual >= 0 and valores[actual] == tope:
		return actual
	return valores.find(tope) if valores.count(tope) == 1 else -1


func _comprobar_final() -> void:
	if fase != COLOCAR and fase != FIN and puntos(turno) >= meta:
		ganador = turno
		fase = FIN
		var totales: Array = []
		for j in jugadores.size():
			totales.append(puntos(j))
		_suceso("fin", {"j": turno, "puntos": totales})


# ------------------------------------------------------------------ copias y vistas

const CAMPOS := ["meta", "con_volcan", "jugadores", "fase", "turno", "ronda", "dados", "senderos", "dueno", "nivel",
	"tormenta", "viento", "calor", "ceniza", "mazo", "n_mazo", "orden_colocar", "paso_colocar", "ultimo_cruce",
	"por_descartar", "fase_vuelta", "gratis", "carta_jugada", "oferta", "ofertas_turno", "ruta", "cartografo", "ganador",
	"es_vista"]


func a_dic() -> Dictionary:
	var d := {"tablero": tablero.a_dic(), "azar": [azar.seed, azar.state]}
	for c: String in CAMPOS:
		var v: Variant = get(c)
		d[c] = v.duplicate(true) if v is Array or v is Dictionary else v
	return d


func de_dic(d: Dictionary) -> void:
	tablero = Tablero.new()
	tablero.de_dic(d.tablero)
	if d.has("azar"):
		azar.seed = d.azar[0]
		azar.state = d.azar[1]
	for c: String in CAMPOS:
		set(c, d[c])


## Lo que puede saber el jugador j: ni las manos ajenas, ni el mazo, ni el azar futuro.
func vista(j: int) -> Dictionary:
	var d := a_dic()
	d.erase("azar")
	d.mazo = []
	d.es_vista = true
	if fase != FIN:
		for i in jugadores.size():
			if i != j:
				d.jugadores[i].rec = [0, 0, 0, 0, 0]
				d.jugadores[i].cartas = []
				d.jugadores[i].nuevas = []
	return d


static func suceso_para(s: Dictionary, j: int) -> Dictionary:
	var privado: bool = (s.t == "hallazgo" and s.j != j) or (s.t == "rescate" and s.j != j and s.de != j) \
		or (s.t == "descarte" and s.j != j)
	if not privado:
		return s
	var limpio := s.duplicate()
	limpio.erase("carta")
	limpio.erase("rec")
	return limpio
