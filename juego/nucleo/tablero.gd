extends RefCounted
## Geometría y contenido de la isla: losetas, cruces, bordes y muelles. No sabe nada de jugadores.

enum { BAMBU, CORAL, CACAO, SAL, OBSIDIANA, VOLCAN }
const RECURSOS := ["Bambú", "Coral", "Cacao", "Sal", "Obsidiana"]
const FORMAS := ["Atolón", "Media Luna", "Dos Hermanas"]
## Direcciones axiales, en sentido horario empezando por el este.
const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, -1)]
const RAIZ3 := 1.7320508
## Orden en que se reparten los números: de los que más salen a los que menos, dos vueltas.
const NUMEROS := [6, 8, 5, 9, 4, 10, 3, 11, 6, 8, 5, 9, 4, 10, 3, 11, 2, 12, 5, 9, 4, 10, 3, 11]

var forma := 0
var losetas: Array = []          # [{q, r, tipo, num}]
var pos_loseta: Array[Vector2] = []
var cruces: Array[Vector2] = []
var cruce_losetas: Array = []    # por cruce, índices de loseta
var cruce_bordes: Array = []
var cruce_vecinos: Array = []
var bordes: Array = []           # [[cruce_a, cruce_b]]
var borde_losetas: Array = []
var loseta_cruces: Array = []
var muelles: Array = []          # [{borde, rec}]  rec = -1: cualquiera
var cruce_muelle: PackedInt32Array = []  # índice de muelle o -1
var _por_coord := {}


static func pips(num: int) -> int:
	return 0 if num == 0 else 6 - absi(7 - num)


static func distancia(a: Vector2i, b: Vector2i) -> int:
	var d := a - b
	return maxi(absi(d.x), maxi(absi(d.y), absi(d.x + d.y)))


static func coords_de_forma(f: int) -> Array[Vector2i]:
	var res: Array[Vector2i] = []
	match f:
		1:
			for q in range(-3, 4):
				for r in range(-3, 4):
					var c := Vector2i(q, r)
					if distancia(c, Vector2i.ZERO) <= 3 and distancia(c, Vector2i(2, -1)) > 2:
						res.append(c)
		2:
			for centro: Vector2i in [Vector2i(-2, 0), Vector2i(2, 0)]:
				res.append(centro)
				for d in DIRS:
					res.append(centro + d)
			res.append_array([Vector2i(0, 0), Vector2i(-3, -1), Vector2i(3, 1), Vector2i(-3, 2), Vector2i(3, -2)])
		_:
			# Un anillo grueso alrededor de una laguna, con un cabo a cada lado.
			for q in range(-2, 3):
				for r in range(-2, 3):
					if distancia(Vector2i(q, r), Vector2i.ZERO) in [1, 2]:
						res.append(Vector2i(q, r))
			res.append_array([Vector2i(3, -1), Vector2i(-3, 1)])
	return res


func generar(f: int, azar: RandomNumberGenerator) -> void:
	forma = f
	losetas = []
	for c in coords_de_forma(f):
		losetas.append({"q": c.x, "r": c.y, "tipo": 0, "num": 0})
	_geometria()
	_repartir(azar)
	_poner_muelles(azar)


func a_dic() -> Dictionary:
	return {"forma": forma, "losetas": losetas.duplicate(true), "muelles": muelles.duplicate(true)}


func de_dic(d: Dictionary) -> void:
	forma = d.forma
	losetas = d.losetas
	_geometria()
	muelles = d.muelles
	_indexar_muelles()


func loseta_en(c: Vector2i) -> int:
	return _por_coord.get(c, -1)


func borde_entre(a: int, b: int) -> int:
	for e: int in cruce_bordes[a]:
		if bordes[e][0] == b or bordes[e][1] == b:
			return e
	return -1


func otro(borde: int, cruce: int) -> int:
	return bordes[borde][1] if bordes[borde][0] == cruce else bordes[borde][0]


func volcan() -> int:
	for i in losetas.size():
		if losetas[i].tipo == VOLCAN:
			return i
	return -1


func _geometria() -> void:
	pos_loseta = []; cruces = []; cruce_losetas = []; cruce_bordes = []; cruce_vecinos = []
	bordes = []; borde_losetas = []; loseta_cruces = []; _por_coord = {}
	var claves := {}
	var claves_borde := {}
	for i in losetas.size():
		var l: Dictionary = losetas[i]
		_por_coord[Vector2i(l.q, l.r)] = i
		var centro := Vector2(RAIZ3 * (l.q + l.r * 0.5), 1.5 * l.r)
		pos_loseta.append(centro)
		var mios: Array = []
		for k in 6:
			var ang := deg_to_rad(60.0 * k - 30.0)
			var p := centro + Vector2(cos(ang), sin(ang))
			var clave := Vector2i(roundi(p.x * 100.0 / 5.0), roundi(p.y * 100.0 / 5.0))
			if not claves.has(clave):
				claves[clave] = cruces.size()
				cruces.append(p)
				cruce_losetas.append([]); cruce_bordes.append([]); cruce_vecinos.append([])
			var v: int = claves[clave]
			mios.append(v)
			cruce_losetas[v].append(i)
		loseta_cruces.append(mios)
		for k in 6:
			var a: int = mini(mios[k], mios[(k + 1) % 6])
			var b: int = maxi(mios[k], mios[(k + 1) % 6])
			var cb := Vector2i(a, b)
			if not claves_borde.has(cb):
				claves_borde[cb] = bordes.size()
				bordes.append([a, b])
				borde_losetas.append([])
				cruce_bordes[a].append(claves_borde[cb]); cruce_bordes[b].append(claves_borde[cb])
				cruce_vecinos[a].append(b); cruce_vecinos[b].append(a)
			borde_losetas[claves_borde[cb]].append(i)


func _barajar(a: Array, azar: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := azar.randi_range(0, i)
		var t: Variant = a[i]
		a[i] = a[j]
		a[j] = t


func _repartir(azar: RandomNumberGenerator) -> void:
	# El volcán va en la loseta más rodeada y, a igualdad, la más céntrica.
	var medio := Vector2.ZERO
	for p in pos_loseta:
		medio += p / pos_loseta.size()
	var mejor := 0
	var mejor_nota := -INF
	for i in losetas.size():
		var nota := _vecinas(i).size() * 10.0 - pos_loseta[i].distance_to(medio)
		if nota > mejor_nota:
			mejor_nota = nota
			mejor = i
	var tipos: Array = []
	for i in losetas.size() - 1:
		tipos.append([BAMBU, CORAL, CACAO, SAL, OBSIDIANA][i % 5])
	var numeros: Array = NUMEROS.slice(0, losetas.size() - 1)
	for intento in 400:
		_barajar(tipos, azar)
		_barajar(numeros, azar)
		var k := 0
		for i in losetas.size():
			if i == mejor:
				losetas[i].tipo = VOLCAN
				losetas[i].num = 0
			else:
				losetas[i].tipo = tipos[k]
				losetas[i].num = numeros[k]
				k += 1
		if _reparto_justo():
			return
	_separar_calientes()


func _vecinas(i: int) -> Array:
	var res: Array = []
	for d in DIRS:
		var v := loseta_en(Vector2i(losetas[i].q, losetas[i].r) + d)
		if v >= 0:
			res.append(v)
	return res


func _calientes_juntos() -> Array:
	for i in losetas.size():
		if losetas[i].num in [6, 8]:
			for v: int in _vecinas(i):
				if losetas[v].num in [6, 8]:
					return [i, v]
	return []


func _reparto_justo() -> bool:
	if not _calientes_juntos().is_empty():
		return false
	for i in losetas.size():
		var iguales := 0
		for v: int in _vecinas(i):
			if losetas[v].tipo == losetas[i].tipo:
				iguales += 1
			if losetas[v].num == losetas[i].num and losetas[i].num != 0:
				return false
		if iguales > 1:
			return false
	return true


func _separar_calientes() -> void:
	# Red de seguridad si ningún reparto al azar cumplió todo: al menos, 6 y 8 separados.
	for vuelta in 200:
		var par := _calientes_juntos()
		if par.is_empty():
			return
		for j in losetas.size():
			if losetas[j].num == 0 or losetas[j].num in [6, 8]:
				continue
			var libre := true
			for v: int in _vecinas(j):
				if losetas[v].num in [6, 8] and v != par[0]:
					libre = false
			if libre:
				var n: int = losetas[j].num
				losetas[j].num = losetas[par[0]].num
				losetas[par[0]].num = n
				break


func _poner_muelles(azar: RandomNumberGenerator) -> void:
	# Recorre la costa exterior, desde el borde más al este, y reparte los muelles a distancias parecidas.
	var primero := -1
	for e in bordes.size():
		if borde_losetas[e].size() == 1 and (primero < 0 or _x_borde(e) > _x_borde(primero)):
			primero = e
	var orden: Array = [primero]
	var usados := {primero: true}
	var punta: int = bordes[primero][1]
	while true:
		var sig := -1
		for e: int in cruce_bordes[punta]:
			if borde_losetas[e].size() == 1 and not usados.has(e):
				sig = e
				break
		if sig < 0:
			break
		usados[sig] = true
		orden.append(sig)
		punta = otro(sig, punta)
	var clases: Array = [BAMBU, CORAL, CACAO, SAL, OBSIDIANA, -1, -1, -1]
	_barajar(clases, azar)
	muelles = []
	var salto := float(orden.size()) / clases.size()
	var inicio := azar.randf() * salto
	for k in clases.size():
		muelles.append({"borde": orden[int(inicio + k * salto) % orden.size()], "rec": clases[k]})
	_indexar_muelles()


func _x_borde(e: int) -> float:
	return cruces[bordes[e][0]].x + cruces[bordes[e][1]].x


func _indexar_muelles() -> void:
	cruce_muelle = PackedInt32Array()
	cruce_muelle.resize(cruces.size())
	cruce_muelle.fill(-1)
	for m in muelles.size():
		for c: int in bordes[muelles[m].borde]:
			cruce_muelle[c] = m
