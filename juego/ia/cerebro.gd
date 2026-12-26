extends RefCounted
## Decide la siguiente orden de un jugador de la IA. Solo mira lo que ese jugador puede ver:
## de los rivales usa puntos, construcciones y número de cartas, nunca sus manos.

const Partida := preload("res://nucleo/partida.gd")
const Tablero := preload("res://nucleo/tablero.gd")

enum { FACIL, NORMAL, DIFICIL }
const NIVELES := ["Fácil", "Normal", "Difícil"]


## Orden mínima y siempre legal, por si `decidir` propusiera algo que las reglas no admiten: la partida nunca se bloquea.
static func salida(p: Partida, j: int) -> Dictionary:
	match p.fase:
		Partida.DESCARTAR: return {"t": "descartar", "j": j, "rec": _que_descartar(p, j)}
		Partida.LANZAR: return {"t": "lanzar", "j": j}
		Partida.TORMENTA: return {"t": "tormenta", "j": j, "loseta": 1 if p.tormenta == 0 else 0, "de": -1}
		Partida.COLOCAR:
			if p.ultimo_cruce < 0:
				return {"t": "aldea", "j": j, "c": p.aldeas_posibles(j)[0]}
			return {"t": "sendero", "j": j, "e": p.senderos_posibles(j)[0]}
	return {"t": "terminar", "j": j} if j == p.turno else {"t": "responder", "j": j, "si": false}


static func decidir(p: Partida, j: int, niv: int, azar: RandomNumberGenerator) -> Dictionary:
	if p.fase == Partida.DESCARTAR:
		return {"t": "descartar", "j": j, "rec": _que_descartar(p, j)}
	if not p.oferta.is_empty() and j != p.turno:
		return {"t": "responder", "j": j, "si": _acepta(p, j, niv, azar)}
	match p.fase:
		Partida.COLOCAR:
			return _colocar(p, j, niv, azar)
		Partida.LANZAR:
			if niv > FACIL and not p.carta_jugada and Partida.VIENTO in p.jugadores[j].cartas and _tormenta_me_tapa(p, j):
				return {"t": "jugar", "j": j, "carta": Partida.VIENTO}
			return {"t": "lanzar", "j": j}
		Partida.TORMENTA:
			return _tormenta(p, j, niv, azar)
	return _turno(p, j, niv, azar)


# ------------------------------------------------------------------ valoración

static func produccion(p: Partida, j: int) -> Array:
	var prod := [0.0, 0.0, 0.0, 0.0, 0.0]
	for c in p.dueno.size():
		if p.dueno[c] == j:
			for l: int in p.tablero.cruce_losetas[c]:
				var lo: Dictionary = p.tablero.losetas[l]
				if lo.tipo < 5:
					prod[lo.tipo] += Tablero.pips(lo.num) * p.nivel[c]
	return prod


static func valor_cruce(p: Partida, c: int, prod: Array, niv: int) -> float:
	var v := 0.0
	var nuevos := {}
	for l: int in p.tablero.cruce_losetas[c]:
		var lo: Dictionary = p.tablero.losetas[l]
		if lo.tipo > 4:
			continue
		var pips: float = float(Tablero.pips(lo.num))
		v += pips
		if niv > FACIL:
			# Lo que aún no se produce vale más, y lo repetido algo menos.
			if prod[lo.tipo] == 0.0 and not nuevos.has(lo.tipo):
				v += 1.2 + pips * 0.45
			elif prod[lo.tipo] > 7.0:
				v -= pips * 0.25
			nuevos[lo.tipo] = true
	if niv > FACIL and p.tablero.cruce_muelle[c] >= 0:
		var r: int = p.tablero.muelles[p.tablero.cruce_muelle[c]].rec
		v += 1.2 if r < 0 else (0.4 + 0.22 * prod[r])
	return v


static func _mejor(opciones: Array, nota: Callable, azar: RandomNumberGenerator, entre := 1) -> Variant:
	var pares: Array = opciones.map(func(o: Variant) -> Array: return [nota.call(o) + azar.randf() * 0.01, o])
	pares.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	return pares[azar.randi_range(0, mini(entre, pares.size()) - 1)][1]


static func _colocar(p: Partida, j: int, niv: int, azar: RandomNumberGenerator) -> Dictionary:
	if p.ultimo_cruce < 0:
		var prod := produccion(p, j)
		var c: int = _mejor(p.aldeas_posibles(j), func(x: int) -> float: return valor_cruce(p, x, prod, niv), azar,
			[9, 3, 1][niv])
		return {"t": "aldea", "j": j, "c": c}
	var prod2 := produccion(p, j)
	var mejor_e: int = _mejor(p.senderos_posibles(j), func(e: int) -> float:
		var lejos: int = p.tablero.otro(e, p.ultimo_cruce)
		var nota := 0.0
		for v: int in p.tablero.cruce_vecinos[lejos]:
			if v != p.ultimo_cruce and p.cruce_libre(v):
				nota = maxf(nota, valor_cruce(p, v, prod2, niv))
		return nota, azar, 2 if niv == FACIL else 1)
	return {"t": "sendero", "j": j, "e": mejor_e}


## Mejor sitio para la próxima aldea: {c, dist, e} con el primer sendero del camino; vacío si no hay.
static func objetivo(p: Partida, j: int, niv: int) -> Dictionary:
	var prod := produccion(p, j)
	var dist := {}
	var primero := {}
	var cola: Array = []
	for e in p.senderos.size():
		if p.senderos[e] == j:
			for c: int in p.tablero.bordes[e]:
				if not dist.has(c):
					dist[c] = 0
					primero[c] = -1
					cola.append(c)
	var mejor := {}
	var mejor_nota := 0.0
	var i := 0
	while i < cola.size():
		var c: int = cola[i]
		i += 1
		if p.cruce_libre(c):
			var nota: float = valor_cruce(p, c, prod, niv) / (1.0 + dist[c] * 0.75)
			if nota > mejor_nota:
				mejor_nota = nota
				mejor = {"c": c, "dist": dist[c], "e": primero[c]}
		if dist[c] >= 4 or (p.dueno[c] >= 0 and p.dueno[c] != j):
			continue
		for e: int in p.tablero.cruce_bordes[c]:
			var v: int = p.tablero.otro(e, c)
			if p.senderos[e] < 0 and not dist.has(v):
				dist[v] = dist[c] + 1
				primero[v] = e if primero[c] < 0 else primero[c]
				cola.append(v)
	return mejor


# ------------------------------------------------------------------ turno

static func _turno(p: Partida, j: int, niv: int, azar: RandomNumberGenerator) -> Dictionary:
	var yo: Dictionary = p.jugadores[j]
	if not p.oferta.is_empty():
		var conformes: Array = p.oferta.resp.keys().filter(func(x: int) -> bool: return p.oferta.resp[x])
		if not conformes.is_empty():
			conformes.sort_custom(func(a: int, b: int) -> bool: return p.puntos_publicos(a) < p.puntos_publicos(b))
			return {"t": "cerrar", "j": j, "con": conformes[0]}
		return {"t": "retirar", "j": j}
	var meta_aldea := objetivo(p, j, niv)
	if p.gratis > 0:
		var e_gratis := _sendero_util(p, j, meta_aldea, azar)
		if e_gratis >= 0:
			return {"t": "sendero", "j": j, "e": e_gratis}
	if niv == FACIL and azar.randf() < 0.15:
		return {"t": "terminar", "j": j}

	# 1. Lo que ya se puede pagar, de más a menos valioso.
	var faros := p.faros_posibles(j)
	if not faros.is_empty() and p.puede_pagar(j, Partida.COSTE_FARO):
		return {"t": "faro", "j": j, "c": _mejor(faros, func(c: int) -> float: return _pips_cruce(p, c), azar)}
	var aldeas := p.aldeas_posibles(j)
	if not aldeas.is_empty() and p.puede_pagar(j, Partida.COSTE_ALDEA):
		var prod := produccion(p, j)
		return {"t": "aldea", "j": j, "c": _mejor(aldeas, func(c: int) -> float: return valor_cruce(p, c, prod, niv), azar)}
	var carta := _carta(p, j, niv, meta_aldea)
	if not carta.is_empty():
		return carta

	# 2. Elegir una meta y ver qué falta.
	var metas: Array = []
	if not faros.is_empty():
		metas.append([Partida.COSTE_FARO, 3.2, "faro"])
	if not aldeas.is_empty() and p.cuantas(j, 1) < Partida.MAX_ALDEAS:
		metas.append([Partida.COSTE_ALDEA, 3.4, "aldea"])
	var abre_camino: bool = aldeas.is_empty() and not meta_aldea.is_empty() and p.cuantas(j, 1) < Partida.MAX_ALDEAS \
		and p.cuantos_senderos(j) < Partida.MAX_SENDEROS
	if abre_camino:
		metas.append([Partida.COSTE_SENDERO, 3.0, "sendero"])
	if p.n_mazo > 0:
		metas.append([Partida.COSTE_HALLAZGO, 1.6, "hallazgo"])
	if niv == DIFICIL and _ruta_al_alcance(p, j):
		metas.append([Partida.COSTE_SENDERO, 2.6, "ruta"])
	metas.sort_custom(func(a: Array, b: Array) -> bool: return a[1] - _falta(yo.rec, a[0]) > b[1] - _falta(yo.rec, b[0]))

	for m: Array in metas:
		if _falta(yo.rec, m[0]) > 0:
			continue
		if m[2] in ["sendero", "ruta"]:
			var e := _sendero_util(p, j, meta_aldea if m[2] == "sendero" else {}, azar)
			if e >= 0:
				return {"t": "sendero", "j": j, "e": e}
		elif m[2] == "hallazgo" and (niv == FACIL or _sobra_para_hallazgo(p, j, metas)):
			return {"t": "hallazgo", "j": j}

	# 3. Comerciar para llegar a la meta principal.
	for m: Array in metas.slice(0, 1 if niv == FACIL else 2):
		var cambio := _al_mercado(p, j, m[0])
		if not cambio.is_empty():
			return cambio
	if niv > FACIL and p.ofertas_turno < niv and not metas.is_empty():
		var prop := _propuesta(p, j, metas[0][0])
		if not prop.is_empty():
			return prop
	return {"t": "terminar", "j": j}


static func _pips_cruce(p: Partida, c: int) -> float:
	var v := 0.0
	for l: int in p.tablero.cruce_losetas[c]:
		v += Tablero.pips(p.tablero.losetas[l].num)
	return v


static func _falta(rec: Array, coste: Array) -> int:
	var f := 0
	for k in 5:
		f += maxi(0, coste[k] - rec[k])
	return f


static func _sobra_para_hallazgo(p: Partida, j: int, metas: Array) -> bool:
	# Comprar una carta no debe retrasar una construcción casi lista, salvo con la mano a punto de desbordarse.
	if p.jugadores[j].n_rec >= Partida.TOPE_MANO - 1:
		return true
	var rec: Array = p.jugadores[j].rec.duplicate()
	for k in 5:
		rec[k] -= Partida.COSTE_HALLAZGO[k]
	for m: Array in metas:
		if m[2] != "hallazgo" and _falta(p.jugadores[j].rec, m[0]) <= 1 and _falta(rec, m[0]) > 1:
			return false
	return true


static func _ruta_al_alcance(p: Partida, j: int) -> bool:
	if p.ruta == j or p.cuantos_senderos(j) >= Partida.MAX_SENDEROS:
		return false
	var mia := p.largo_ruta(j)
	var tope := Partida.MIN_RUTA if p.ruta < 0 else p.largo_ruta(p.ruta) + 1
	return tope - mia <= 2


static func _sendero_util(p: Partida, j: int, meta_aldea: Dictionary, azar: RandomNumberGenerator) -> int:
	if not meta_aldea.is_empty() and meta_aldea.e >= 0 and p.sendero_valido(j, meta_aldea.e):
		return meta_aldea.e
	var posibles := p.senderos_posibles(j)
	if posibles.is_empty():
		return -1
	return _mejor(posibles, func(e: int) -> float:
		p.senderos[e] = j
		var n := p.largo_ruta(j)
		p.senderos[e] = -1
		return float(n), azar)


static func _al_mercado(p: Partida, j: int, coste: Array) -> Dictionary:
	var rec: Array = p.jugadores[j].rec
	var falta := _falta(rec, coste)
	if falta == 0:
		return {}
	var t := p.tasas(j)
	var cambios := 0
	var da := -1
	for k in 5:
		var n := int((rec[k] - coste[k]) / float(t[k])) if rec[k] > coste[k] else 0
		if n > 0:
			cambios += n
			if da < 0 or rec[k] - coste[k] > rec[da] - coste[da]:
				da = k
	# Se cambia si con ello se llega a la meta, o si la mano está a punto de desbordarse.
	if da < 0 or (cambios < falta and p.jugadores[j].n_rec < Partida.TOPE_MANO):
		return {}
	for k in 5:
		if rec[k] < coste[k] and k != da:
			return {"t": "mercado", "j": j, "da": da, "pide": k}
	return {}


static func _propuesta(p: Partida, j: int, coste: Array) -> Dictionary:
	var rec: Array = p.jugadores[j].rec
	var pide := -1
	var da := -1
	for k in 5:
		if rec[k] < coste[k] and pide < 0:
			pide = k
		if rec[k] > coste[k] and (da < 0 or rec[k] - coste[k] > rec[da] - coste[da]):
			da = k
	if pide < 0 or da < 0 or _falta(rec, coste) > 2:
		return {}
	var a := [0, 0, 0, 0, 0]
	var b := [0, 0, 0, 0, 0]
	a[da] = 2 if p.ofertas_turno > 0 and rec[da] - coste[da] >= 2 else 1
	b[pide] = 1
	return {"t": "proponer", "j": j, "da": a, "pide": b}


static func _acepta(p: Partida, j: int, niv: int, azar: RandomNumberGenerator) -> bool:
	var pide: Array = p.oferta.pide
	var da: Array = p.oferta.da
	if not p.puede_pagar(j, pide):
		return false
	if niv == FACIL:
		return azar.randf() < 0.55
	if p.puntos_publicos(p.turno) >= p.meta - (3 if niv == DIFICIL else 2):
		return false
	var rec: Array = p.jugadores[j].rec
	var despues: Array = []
	for k in 5:
		despues.append(rec[k] - pide[k] + da[k])
	var antes_f := 0.0
	var luego_f := 0.0
	for coste: Array in [Partida.COSTE_FARO, Partida.COSTE_ALDEA]:
		antes_f += _falta(rec, coste)
		luego_f += _falta(despues, coste)
	return luego_f < antes_f or (luego_f == antes_f and Partida.suma(da) > Partida.suma(pide))


# ------------------------------------------------------------------ cartas, descarte y tormenta

static func _carta(p: Partida, j: int, niv: int, meta_aldea: Dictionary) -> Dictionary:
	if p.carta_jugada:
		return {}
	var yo: Dictionary = p.jugadores[j]
	for carta: int in yo.cartas:
		match carta:
			Partida.VIENTO:
				if niv == FACIL or _tormenta_me_tapa(p, j) or niv == DIFICIL:
					return {"t": "jugar", "j": j, "carta": carta}
			Partida.MAREA:
				for coste: Array in [Partida.COSTE_FARO, Partida.COSTE_ALDEA]:
					var f := _falta(yo.rec, coste)
					if f > 0 and f <= 2:
						var rec := [0, 0, 0, 0, 0]
						var quedan := 2
						for k in 5:
							var n := clampi(coste[k] - yo.rec[k], 0, quedan)
							rec[k] += n
							quedan -= n
						rec[Tablero.OBSIDIANA] += quedan
						return {"t": "jugar", "j": j, "carta": carta, "rec": rec}
			Partida.SENDAS:
				if not p.senderos_posibles(j).is_empty() and (not meta_aldea.is_empty() or _ruta_al_alcance(p, j)):
					return {"t": "jugar", "j": j, "carta": carta}
			Partida.TRIBUTO:
				var peor := 0
				for k in 5:
					if Partida.COSTE_FARO[k] + Partida.COSTE_ALDEA[k] - yo.rec[k] \
							> Partida.COSTE_FARO[peor] + Partida.COSTE_ALDEA[peor] - yo.rec[peor]:
						peor = k
				return {"t": "jugar", "j": j, "carta": carta, "pide": peor}
	return {}


static func _que_descartar(p: Partida, j: int) -> Array:
	var rec: Array = p.jugadores[j].rec.duplicate()
	var fuera := [0, 0, 0, 0, 0]
	for n: int in p.por_descartar[j]:
		var k_max := 0
		for k in 5:
			if rec[k] - Partida.COSTE_FARO[k] * 0.5 > rec[k_max] - Partida.COSTE_FARO[k_max] * 0.5:
				k_max = k
		if rec[k_max] == 0:
			k_max = rec.find(rec.max())
		rec[k_max] -= 1
		fuera[k_max] += 1
	return fuera


static func _tormenta_me_tapa(p: Partida, j: int) -> bool:
	for c: int in p.tablero.loseta_cruces[p.tormenta]:
		if p.dueno[c] == j and p.tablero.losetas[p.tormenta].tipo < 5:
			return true
	return false


static func _tormenta(p: Partida, j: int, niv: int, azar: RandomNumberGenerator) -> Dictionary:
	var opciones := range(p.tablero.losetas.size()).filter(func(l: int) -> bool: return l != p.tormenta)
	var l: int = _mejor(opciones, func(x: int) -> float:
		var nota := 0.0
		for c: int in p.tablero.loseta_cruces[x]:
			var d := p.dueno[c]
			if d >= 0:
				var peso := float(Tablero.pips(p.tablero.losetas[x].num) * p.nivel[c])
				if d == j:
					nota -= peso * 3.0
				else:
					nota += peso * (1.0 + (p.puntos_publicos(d) * 0.35 if niv == DIFICIL else 0.0))
		return nota + (2.0 if not p.victimas(j, x).is_empty() else 0.0), azar, [6, 2, 1][niv])
	var v := p.victimas(j, l)
	var de := -1
	if not v.is_empty():
		de = _mejor(v, func(x: int) -> float: return p.puntos_publicos(x) * 2.0 + p.jugadores[x].n_rec * 0.3, azar)
	return {"t": "tormenta", "j": j, "loseta": l, "de": de}
