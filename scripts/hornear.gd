extends SceneTree
## Calcula de antemano lo que sería lento en el móvil: mallas fundidas, distancia a la costa y la isla del menú.
##   godot --headless --path juego -s ../scripts/hornear.gd

const Partida := preload("res://nucleo/partida.gd")
const Tablero := preload("res://nucleo/tablero.gd")
const Cerebro := preload("res://ia/cerebro.gd")


func _initialize() -> void:
	var mallas: GDScript = load("res://escenas/mallas.gd")
	var estilo: GDScript = load("res://interfaz/estilo.gd")
	for f in DirAccess.get_files_at("res://modelos"):
		if not f.ends_with(".glb"):
			continue
		var n := f.get_basename()
		if n in ["aldea", "faro", "sendero"]:
			for j in 4:
				_guardar(mallas._modelo(n, estilo.JUGADOR[j]), "%s_%d" % [n, j])
		else:
			_guardar(mallas._modelo(n, Color.WHITE), n)
	_guardar(mallas._dado(), "dado")
	_guardar(mallas._nube(), "nube")
	for f in Tablero.FORMAS.size():
		var t := Tablero.new()
		t.generar(f, RandomNumberGenerator.new())
		mallas.costa(t.pos_loseta).save_png("res://horneado/costa_%d.png" % f)
	# Una isla ya habitada, para que el menú tenga vida.
	var p := Partida.new()
	p.nueva(["", ""], [0, 0], {"semilla": 21, "forma": 0})
	var azar := RandomNumberGenerator.new()
	azar.seed = 4
	for i in 150:
		if p.fase == Partida.FIN:
			break
		p.aplicar(Cerebro.decidir(p, p.pendientes()[0], 1, azar))
	var a := FileAccess.open("res://horneado/menu.bin", FileAccess.WRITE)
	a.store_var(p.vista(0))
	a.close()
	quit()


func _guardar(m: ArrayMesh, n: String) -> void:
	m.surface_set_material(0, null)
	ResourceSaver.save(m, "res://horneado/%s.res" % n, ResourceSaver.FLAG_COMPRESS)
