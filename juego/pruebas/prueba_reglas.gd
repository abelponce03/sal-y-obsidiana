extends "res://pruebas/base.gd"

const Partida := preload("res://nucleo/partida.gd")
const Tablero := preload("res://nucleo/tablero.gd")
const Cerebro := preload("res://ia/cerebro.gd")


func _nueva(n := 3, op := {}) -> Partida:
	var p := Partida.new()
	var o := {"semilla": 7}
	o.merge(op, true)
	p.nueva(["A", "B", "C", "D"].slice(0, n), [1, 1, 1, 1].slice(0, n), o)
	return p


func _colocada(n := 3, op := {}) -> Partida:
	var p := _nueva(n, op)
	var azar := RandomNumberGenerator.new()
	azar.seed = 1
	while p.fase == Partida.COLOCAR:
		var r := p.aplicar(Cerebro.decidir(p, p.turno, 1, azar))
		assert(r.ok, r.error)
	return p


func _en_turno(rec: Array, n := 3) -> Partida:
	var p := _colocada(n)
	p.fase = Partida.TURNO
	for x: Dictionary in p.jugadores:
		x.rec = [0, 0, 0, 0, 0]
	p.jugadores[p.turno].rec = rec
	p._contar()
	return p


func prueba_islas() -> void:
	for f in 3:
		for s in 60:
			var azar := RandomNumberGenerator.new()
			azar.seed = s
			var t := Tablero.new()
			t.generar(f, azar)
			var n := t.losetas.size()
			cierto(n >= 17 and n <= 22, "%s tiene %d losetas" % [Tablero.FORMAS[f], n])
			cierto(t._calientes_juntos().is_empty(), "6 y 8 separados en %s, semilla %d" % [Tablero.FORMAS[f], s])
			igual(t.losetas.filter(func(l: Dictionary) -> bool: return l.tipo == Tablero.VOLCAN).size(), 1, "un volcán")
			igual(t.muelles.size(), 8, "muelles")
			var bordes_muelle := {}
			for m: Dictionary in t.muelles:
				bordes_muelle[m.borde] = true
				igual(t.borde_losetas[m.borde].size(), 1, "muelle en la costa")
			igual(bordes_muelle.size(), 8, "muelles en sitios distintos")
			# Todo cruce es alcanzable: la isla es una sola.
			var vistos := {0: true}
			var cola: Array = [0]
			while not cola.is_empty():
				for v: int in t.cruce_vecinos[cola.pop_back()]:
					if not vistos.has(v):
						vistos[v] = true
						cola.append(v)
			igual(vistos.size(), t.cruces.size(), "isla conexa en %s" % Tablero.FORMAS[f])


func prueba_geometria() -> void:
	# Fórmula de Euler: cruces - bordes + losetas = 1 en una isla maciza y 0 si tiene una laguna dentro.
	for f in 3:
		var t := Tablero.new()
		t.generar(f, RandomNumberGenerator.new())
		igual(t.cruces.size() - t.bordes.size() + t.losetas.size(), 0 if f == 0 else 1, Tablero.FORMAS[f])


func prueba_colocacion() -> void:
	var p := _colocada(4)
	igual(p.fase, Partida.LANZAR, "fase")
	igual(p.turno, p.orden_colocar[0], "empieza quien colocó primero")
	for j in 4:
		igual([p.cuantas(j, 1), p.cuantos_senderos(j)], [2, 2], "aldeas y senderos")
		cierto(p.jugadores[j].n_rec >= 1 and p.jugadores[j].n_rec <= 3, "recursos de la segunda aldea")
	for c in p.dueno.size():
		if p.dueno[c] >= 0:
			for v: int in p.tablero.cruce_vecinos[c]:
				igual(p.dueno[v], -1, "distancia entre construcciones")


func prueba_turnos_ajenos() -> void:
	var p := _colocada()
	var otro := (p.turno + 1) % 3
	cierto(not p.aplicar({"t": "lanzar", "j": otro}).ok, "no se lanza en turno ajeno")
	cierto(not p.aplicar({"t": "terminar", "j": p.turno}).ok, "no se termina sin lanzar")
	cierto(p.aplicar({"t": "lanzar", "j": p.turno}).ok, "lanza quien tiene el turno")
	cierto(not p.aplicar({"t": "lanzar", "j": p.turno}).ok, "no se lanza dos veces")


func prueba_ordenes_basura() -> void:
	var p := _en_turno([5, 5, 5, 5, 5])
	var antes := var_to_str(p.a_dic())
	for o: Dictionary in [{}, {"t": "aldea"}, {"t": "lanzar", "j": 99}, {"t": "lanzar", "j": "0"}, {"t": "aldea", "j": p.turno, "c": "x"},
			{"t": "aldea", "j": p.turno, "c": 9999}, {"t": "sendero", "j": p.turno, "e": -5}, {"t": "xx", "j": p.turno},
			{"t": "proponer", "j": p.turno, "da": [-1, 0, 0, 0, 0], "pide": [0, 1, 0, 0, 0]},
			{"t": "proponer", "j": p.turno, "da": null, "pide": [0, 1, 0, 0, 0]},
			{"t": "proponer", "j": p.turno, "da": [1.5, 0, 0, 0, 0], "pide": [0, 1, 0, 0, 0]},
			{"t": "mercado", "j": p.turno, "da": 7, "pide": 1}, {"t": "jugar", "j": p.turno, "carta": 4},
			{"t": "descartar", "j": 0, "rec": [0, 0]}, {"t": "cerrar", "j": p.turno, "con": 1},
			{"t": "responder", "j": (p.turno + 1) % 3, "si": true}, {"t": "tormenta", "j": p.turno, "loseta": 3}]:
		cierto(not p.aplicar(o).ok, "se rechaza %s" % [o])
	igual(var_to_str(p.a_dic()), antes, "una orden rechazada no cambia nada")


func prueba_produccion_y_tormenta() -> void:
	var p := _colocada()
	for x: Dictionary in p.jugadores:
		x.rec = [0, 0, 0, 0, 0]
	var l := range(p.tablero.losetas.size()).filter(func(i: int) -> bool: return p.tablero.losetas[i].num == 6)[0] as int
	var c: int = p.tablero.loseta_cruces[l][0]
	p.dueno.fill(-1)
	p.nivel.fill(0)
	p.dueno[c] = 0
	p.nivel[c] = 2
	p._producir(6)
	var tipo: int = p.tablero.losetas[l].tipo
	var base: int = p.jugadores[0].rec[tipo]
	cierto(base >= 2, "un faro da 2")
	p.ceniza = [l]
	p._producir(6)
	igual(p.jugadores[0].rec[tipo], base * 2 + 1, "la ceniza da 1 más")
	var antes: int = Partida.suma(p.jugadores[0].rec)
	p.tormenta = l
	p._producir(6)
	cierto(Partida.suma(p.jugadores[0].rec) - antes <= base - 2, "bajo la tormenta no se produce")


func prueba_costes_y_limites() -> void:
	var p := _en_turno([1, 0, 0, 1, 0])
	var j := p.turno
	var e: int = p.senderos_posibles(j)[0]
	cierto(p.aplicar({"t": "sendero", "j": j, "e": e}).ok, "sendero")
	igual(p.jugadores[j].rec, [0, 0, 0, 0, 0], "se paga el sendero")
	cierto(not p.aplicar({"t": "sendero", "j": j, "e": p.senderos_posibles(j)[0]}).ok, "sin recursos no hay sendero")
	p.jugadores[j].rec = [0, 1, 0, 2, 2]
	var c: int = p.faros_posibles(j)[0]
	var antes := p.puntos(j)
	cierto(p.aplicar({"t": "faro", "j": j, "c": c}).ok, "faro")
	igual(p.puntos(j), antes + 1, "el faro suma un punto más que la aldea")
	igual(p.jugadores[j].rec, [0, 0, 0, 0, 0], "se paga el faro")


func prueba_descarte() -> void:
	var p := _colocada()
	p.jugadores[0].rec = [11, 0, 0, 0, 0]
	p.jugadores[1].rec = [8, 0, 0, 0, 0]
	p.jugadores[2].rec = [0, 0, 0, 0, 9]
	p.fase = Partida.DESCARTAR
	p.por_descartar = {0: 3, 2: 1}
	cierto(not p.aplicar({"t": "descartar", "j": 1, "rec": [0, 0, 0, 0, 0]}).ok, "quien tiene 8 no descarta")
	cierto(not p.aplicar({"t": "descartar", "j": 0, "rec": [2, 0, 0, 0, 0]}).ok, "hay que descartar lo justo")
	cierto(not p.aplicar({"t": "descartar", "j": 0, "rec": [0, 3, 0, 0, 0]}).ok, "no se descarta lo que no se tiene")
	cierto(p.aplicar({"t": "descartar", "j": 0, "rec": [3, 0, 0, 0, 0]}).ok, "descarte correcto")
	igual(p.fase, Partida.DESCARTAR, "aún falta otro")
	cierto(p.aplicar({"t": "descartar", "j": 2, "rec": [0, 0, 0, 0, 1]}).ok, "segundo descarte")
	igual(p.fase, Partida.TORMENTA, "después, la tormenta")


func prueba_siete_volcan_y_deriva() -> void:
	var p := _colocada()
	var erupciones := 0
	var derivas := 0
	var azar := RandomNumberGenerator.new()
	azar.seed = 3
	for i in 400:
		p.fase = Partida.LANZAR
		var donde := p.tormenta
		var prevista := p.proxima_deriva()
		var r := p.aplicar({"t": "lanzar", "j": p.turno})
		for s: Dictionary in r.sucesos:
			if s.t == "erupcion":
				erupciones += 1
				igual(p.ceniza.size(), 2, "dos losetas con ceniza")
				igual(p.calor, 0, "el volcán se enfría")
				cierto(not p.tablero.volcan() in p.ceniza, "la ceniza no cae en el volcán")
			if s.t == "deriva":
				derivas += 1
				cierto(p.dados[0] == p.dados[1], "deriva solo con dobles")
				igual(s.a, prevista.loseta, "la veleta dice la verdad")
				cierto(s.a != donde, "la tormenta se mueve")
		if p.fase == Partida.DESCARTAR:
			for j: int in p.por_descartar.keys():
				cierto(p.aplicar(Cerebro.decidir(p, j, 1, azar)).ok, "la IA descarta bien")
	cierto(erupciones > 5 and derivas > 30, "hay erupciones (%d) y derivas (%d)" % [erupciones, derivas])


func prueba_rescate() -> void:
	var p := _en_turno([0, 0, 0, 0, 0])
	var j := p.turno
	var r := (j + 1) % 3
	p.jugadores[r].rec = [0, 0, 1, 0, 0]
	p._contar()
	p.fase = Partida.TORMENTA
	var l := -1
	for x in p.tablero.losetas.size():
		if x != p.tormenta and r in p.victimas(j, x):
			l = x
	cierto(not p.aplicar({"t": "tormenta", "j": j, "loseta": p.tormenta, "de": -1}).ok, "hay que moverla")
	cierto(p.aplicar({"t": "tormenta", "j": j, "loseta": l, "de": r}).ok, "rescate")
	igual([p.jugadores[j].rec[2], p.jugadores[r].rec[2]], [1, 0], "el recurso cambia de manos")
	igual(p.fase, Partida.TURNO, "sigue el turno")


func prueba_mercado_y_muelles() -> void:
	var p := _en_turno([4, 0, 0, 0, 0])
	var j := p.turno
	for c in p.dueno.size():
		if p.dueno[c] == j:
			p.tablero.cruce_muelle[c] = -1
	igual(p.tasas(j), [4, 4, 4, 4, 4], "sin muelles, 4 por 1")
	cierto(p.aplicar({"t": "mercado", "j": j, "da": 0, "pide": 4}).ok, "cambio")
	igual(p.jugadores[j].rec, [0, 0, 0, 0, 1], "resultado del cambio")
	var mio := p.dueno.find(j)
	for m in p.tablero.muelles.size():
		p.tablero.cruce_muelle[mio] = m
		var r: int = p.tablero.muelles[m].rec
		igual(p.tasas(j)[maxi(r, 0)], 3 if r < 0 else 2, "tasa del muelle")


func prueba_trato() -> void:
	var p := _en_turno([2, 0, 0, 0, 0])
	var j := p.turno
	var a := (j + 1) % 3
	var b := (j + 2) % 3
	p.jugadores[a].rec = [0, 1, 0, 0, 0]
	cierto(p.aplicar({"t": "proponer", "j": j, "da": [1, 0, 0, 0, 0], "pide": [0, 1, 0, 0, 0]}).ok, "propuesta")
	cierto(not p.aplicar({"t": "responder", "j": b, "si": true}).ok, "no acepta quien no lo tiene")
	cierto(not p.aplicar({"t": "cerrar", "j": j, "con": a}).ok, "no se cierra sin respuesta")
	cierto(p.aplicar({"t": "responder", "j": a, "si": true}).ok, "acepta")
	cierto(p.aplicar({"t": "cerrar", "j": j, "con": a}).ok, "trato")
	igual([p.jugadores[j].rec, p.jugadores[a].rec], [[1, 1, 0, 0, 0], [1, 0, 0, 0, 0]], "intercambio")
	cierto(p.oferta.is_empty(), "la propuesta desaparece")


func prueba_hallazgos() -> void:
	var p := _en_turno([0, 0, 2, 0, 1])
	var j := p.turno
	p.mazo.append(Partida.MAREA)
	cierto(p.aplicar({"t": "hallazgo", "j": j}).ok, "compra")
	cierto(not p.aplicar({"t": "jugar", "j": j, "carta": Partida.MAREA, "rec": [1, 1, 0, 0, 0]}).ok, "no el mismo turno")
	p.jugadores[j].cartas = [Partida.MAREA, Partida.TRIBUTO, Partida.SENDAS, Partida.RELIQUIA]
	cierto(not p.aplicar({"t": "jugar", "j": j, "carta": Partida.MAREA, "rec": [3, 0, 0, 0, 0]}).ok, "solo 2 recursos")
	cierto(p.aplicar({"t": "jugar", "j": j, "carta": Partida.MAREA, "rec": [1, 1, 0, 0, 0]}).ok, "marea")
	igual(p.jugadores[j].rec, [1, 1, 0, 0, 0], "marea da 2")
	cierto(not p.aplicar({"t": "jugar", "j": j, "carta": Partida.TRIBUTO, "pide": 0}).ok, "una por turno")
	p.carta_jugada = false
	for i in 3:
		if i != j:
			p.jugadores[i].rec = [3, 0, 0, 0, 0]
	cierto(p.aplicar({"t": "jugar", "j": j, "carta": Partida.TRIBUTO, "pide": 0}).ok, "tributo")
	igual(p.jugadores[j].rec[0], 3, "cada rival entrega 1")
	p.carta_jugada = false
	p.jugadores[j].rec = [0, 0, 0, 0, 0]
	cierto(p.aplicar({"t": "jugar", "j": j, "carta": Partida.SENDAS}).ok, "sendas")
	for k in 2:
		cierto(p.aplicar({"t": "sendero", "j": j, "e": p.senderos_posibles(j)[0]}).ok, "sendero gratis")
	cierto(not p.aplicar({"t": "sendero", "j": j, "e": p.senderos_posibles(j)[0]}).ok, "el tercero se paga")


func prueba_ia_no_repite_carta_antes_de_lanzar() -> void:
	# Semilla 2022 de las simulaciones: tras jugar un viento antes de lanzar, la IA pedía otro y se bloqueaba.
	var p := _colocada()
	var j := p.turno
	var azar := RandomNumberGenerator.new()
	p.jugadores[j].cartas = [Partida.VIENTO, Partida.VIENTO]
	p.tormenta = p.tablero.cruce_losetas[p.dueno.find(j)].filter(func(l: int) -> bool: return l != p.tablero.volcan())[0]
	igual(Cerebro.decidir(p, j, 2, azar).t, "jugar", "la primera, sí")
	p.carta_jugada = true
	igual(Cerebro.decidir(p, j, 2, azar).t, "lanzar", "la segunda, no")


func prueba_salida_siempre_legal() -> void:
	var p := _nueva(4)
	for i in 900:
		if p.fase == Partida.FIN:
			break
		var o := Cerebro.salida(p, p.pendientes()[0])
		var r := p.aplicar(o)
		cierto(r.ok, "%s: %s" % [o, r.error])
		if not r.ok:
			break


func prueba_ruta() -> void:
	var p := _nueva()
	p.fase = Partida.TURNO
	var l: Array = p.tablero.loseta_cruces[0]
	for k in 5:
		p.senderos[p.tablero.borde_entre(l[k], l[k + 1])] = 0
	igual(p.largo_ruta(0), 5, "camino abierto")
	p._honores()
	igual(p.ruta, -1, "con 5 no hay Gran Ruta")
	p.senderos[p.tablero.borde_entre(l[5], l[0])] = 0
	igual(p.largo_ruta(0), 6, "anillo")
	p._honores()
	igual(p.ruta, 0, "con 6, sí")
	p.dueno[l[2]] = 1
	p.dueno[l[4]] = 1
	igual(p.largo_ruta(0), 4, "las construcciones rivales cortan")
	p._honores()
	igual(p.ruta, -1, "y se pierde el honor")


func prueba_titular() -> void:
	igual(Partida._titular([6, 6, 0], 6, -1), -1, "un empate sin titular queda desierto")
	igual(Partida._titular([6, 6, 0], 6, 1), 1, "el titular conserva en empate")
	igual(Partida._titular([7, 6, 0], 6, 1), 0, "superarlo lo quita")


func prueba_vistas_sin_secretos() -> void:
	var p := _en_turno([1, 2, 3, 0, 0])
	var j := p.turno
	p.jugadores[j].cartas = [Partida.RELIQUIA]
	p._contar()
	for otro in 3:
		var v := p.vista(otro)
		cierto(not v.has("azar"), "sin azar")
		cierto(v.mazo.is_empty(), "sin mazo")
		igual(v.jugadores[j].n_rec, 6, "se ve cuántos recursos")
		if otro != j:
			igual(v.jugadores[j].rec, [0, 0, 0, 0, 0], "no se ve cuáles")
			igual(v.jugadores[j].cartas, [], "no se ven las cartas")
		else:
			igual(v.jugadores[j].rec, [1, 2, 3, 0, 0], "cada cual ve lo suyo")
	cierto(not Partida.suceso_para({"t": "hallazgo", "j": 0, "carta": 2}, 1).has("carta"), "compra ajena")
	cierto(not Partida.suceso_para({"t": "rescate", "j": 0, "de": 1, "rec": 2}, 2).has("rec"), "rescate ajeno")
	cierto(Partida.suceso_para({"t": "rescate", "j": 0, "de": 1, "rec": 2}, 1).has("rec"), "rescate sufrido")


func prueba_guardar_y_seguir_igual() -> void:
	var a := _colocada(4)
	var b := Partida.new()
	b.de_dic(bytes_to_var(var_to_bytes(a.a_dic())))
	var za := RandomNumberGenerator.new()
	var zb := RandomNumberGenerator.new()
	za.seed = 5
	zb.seed = 5
	for i in 300:
		if a.fase == Partida.FIN:
			break
		var ja: int = a.pendientes()[0]
		var o := Cerebro.decidir(a, ja, 1, za)
		igual(o, Cerebro.decidir(b, b.pendientes()[0], 1, zb), "misma decisión")
		igual(a.aplicar(o).sucesos, b.aplicar(o).sucesos, "mismos sucesos")
	igual(var_to_str(a.a_dic()), var_to_str(b.a_dic()), "mismo estado final")
