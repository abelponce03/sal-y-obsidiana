extends SceneTree
## Juega muchas partidas entre IA y comprueba que siempre son legales y terminan. Uso:
##   godot --headless --path juego -s pruebas/simular.gd -- partidas=60 base=0

const Partida := preload("res://nucleo/partida.gd")
const Cerebro := preload("res://ia/cerebro.gd")


func _initialize() -> void:
	var n := 60
	var base := 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("partidas="): n = int(a.get_slice("=", 1))
		if a.begins_with("base="): base = int(a.get_slice("=", 1))
	# niveles=12 enfrenta solo Normal (1) y Difícil (2); por omisión, los tres.
	var niveles := "012"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("niveles="): niveles = a.get_slice("=", 1)
	var errores := 0
	var rondas: Array = []
	var victorias := [0, 0, 0]
	var veces := [0, 0, 0]
	var usos := {}
	var t0 := Time.get_ticks_msec()
	for s in range(base, base + n):
		var azar := RandomNumberGenerator.new()
		azar.seed = s * 31 + 1
		var jug := 2 + (s / 3) % 3
		var ias: Array = []
		for j in jug:
			ias.append(int(niveles[(j + s) % niveles.length()]))
			veces[ias[j]] += 1.0 / jug
		var p := Partida.new()
		p.nueva(["A", "B", "C", "D"].slice(0, jug), ias, {"semilla": s, "forma": s % 3, "volcan": s % 5 != 0})
		var pasos := 0
		while p.fase != Partida.FIN and pasos < 6000:
			pasos += 1
			var j: int = p.pendientes()[0]
			var v := Partida.new()
			v.de_dic(p.vista(j))
			var o := Cerebro.decidir(v, j, ias[j], azar)
			var r := p.aplicar(o)
			usos[o.t] = usos.get(o.t, 0) + 1
			if not r.ok:
				printerr("  semilla %d: la IA %d pidió %s -> %s" % [s, ias[j], o, r.error])
				errores += 1
				break
			for x: Dictionary in p.jugadores:
				if x.rec.min() < 0:
					printerr("  semilla %d: recursos negativos" % s)
					errores += 1
		if p.fase != Partida.FIN:
			printerr("  semilla %d: no terminó (ronda %d)" % [s, p.ronda])
			errores += 1
		else:
			rondas.append(p.ronda)
			victorias[ias[p.ganador]] += 1
	rondas.sort()
	print("simular: %d partidas, %d errores, rondas mediana %s máx %s, %.0f ms/partida" % [n, errores,
		rondas[rondas.size() / 2] if rondas else "-", rondas[-1] if rondas else "-", (Time.get_ticks_msec() - t0) / float(n)])
	for k in 3:
		print("  %s: gana %d, por azar serían %.1f" % [Cerebro.NIVELES[k], victorias[k], veces[k]])
	print("  órdenes: ", usos)
	quit(1 if errores > 0 else 0)
