extends Node3D
## El tablero en 3D. Dibuja una vista de la partida, anima sucesos y dice qué sitio se ha tocado.

const Partida := preload("res://nucleo/partida.gd")
const Tablero := preload("res://nucleo/tablero.gd")
const Mallas := preload("res://escenas/mallas.gd")
const Estilo := preload("res://interfaz/estilo.gd")

signal sitio_tocado(clase: String, i: int)
signal recursos_volando(desde: Vector3, j: int, rec: int, n: int)

const SUELO := 0.17
const MODELOS := ["loseta_bambu", "loseta_coral", "loseta_cacao", "loseta_sal", "loseta_obsidiana", "loseta_volcan"]
const ALTO_NUBE := 1.15

var p := Partida.new()
var camara := Camera3D.new()
var _losetas: Array[Node3D] = []
var _fichas: Array[Node3D] = []
var _adornos: Array[Node] = []  # mar, muelles y fichas: se rehacen al montar otra isla
var _piezas := {}               # "c12" / "e30" -> nodo
var _marcas: Array = []         # [{clase, i, nodo, pos}]
var _nube: Node3D
var _flecha: Node3D
var _dados: Array[MeshInstance3D] = []
var _rayo: OmniLight3D
var _medio := Vector3.ZERO

var _giro := 0.0
var _incl := 0.95
var _dist := 11.0
var _dist_max := 15.0
var _foco := Vector3.ZERO
var _temblor := 0.0
var _dedos := {}
var _arrastre := 0.0
var _pellizco := 0.0
var _angulo := 0.0
var _t := 0.0
var _t_medida := -1.5             # se empieza a medir la fluidez cuando la escena ya está quieta
var _n_medida := 0
var sol := DirectionalLight3D.new()


static func en_isla(v: Vector2, y := SUELO) -> Vector3:
	return Vector3(v.x, y, v.y)


func _ready() -> void:
	sol.rotation_degrees = Vector3(-52, -38, 0)
	sol.light_color = Color(1.0, 0.94, 0.82)
	sol.light_energy = 1.05
	sol.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sol.directional_shadow_max_distance = 26.0
	sol.shadow_opacity = 0.62
	sol.shadow_blur = 0.8
	add_child(sol)
	aplicar_calidad()
	var amb := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.063, 0.196, 0.243)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.70, 0.80, 0.95)
	e.ambient_light_energy = 0.55
	amb.environment = e
	add_child(amb)
	camara.fov = 42.0
	add_child(camara)
	_rayo = OmniLight3D.new()
	_rayo.light_energy = 0.0
	_rayo.light_color = Color(0.8, 0.85, 1.0)
	_rayo.omni_range = 4.0
	add_child(_rayo)
	for k in 2:
		var d := MeshInstance3D.new()
		d.mesh = Mallas.pieza("dado")
		d.scale = Vector3.ONE * 0.62
		d.visible = false
		add_child(d)
		_dados.append(d)


func _malla(nombre: String) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = Mallas.pieza(nombre)
	return m


# ------------------------------------------------------------------ montar

func montar(vista: Dictionary) -> void:
	p.de_dic(vista)
	for l in _losetas:
		l.queue_free()
	for k: String in _piezas:
		_piezas[k].queue_free()
	for n in _adornos:
		n.queue_free()
	_adornos = []
	_losetas = []
	_fichas = []
	_piezas = {}
	var t := p.tablero
	var a := Vector2(INF, INF)
	var b := -a
	for v in t.pos_loseta:
		a = a.min(v)
		b = b.max(v)
	_medio = Vector3((a.x + b.x) / 2.0, 0, (a.y + b.y) / 2.0)
	_foco = _medio
	_ajustar_distancia(b - a)
	_poner_mar()
	for i in t.losetas.size():
		var lo: Dictionary = t.losetas[i]
		var n := _malla(MODELOS[lo.tipo])
		n.position = en_isla(t.pos_loseta[i], 0.0)
		n.rotation.y = ((i * 7) % 6) * PI / 3.0
		add_child(n)
		_losetas.append(n)
		_fichas.append(null)
		if lo.tipo != Tablero.VOLCAN:
			var f := _ficha(lo.num)
			f.position = en_isla(t.pos_loseta[i], SUELO + 0.03)
			add_child(f)
			_fichas[i] = f
			_adornos.append(f)
	for m: Dictionary in t.muelles:
		_poner_muelle(m)
	for c in p.dueno.size():
		if p.dueno[c] >= 0:
			_poner_construccion(c)
	for s in p.senderos.size():
		if p.senderos[s] >= 0:
			_poner_sendero(s)
	_poner_nube()
	_pintar_ceniza()


func _ajustar_distancia(tam: Vector2) -> void:
	var asp := get_viewport().get_visible_rect().size.aspect()
	_dist = maxf((tam.y + 3.6) * 1.22, (tam.x + 6.2) / asp * 1.46)
	_dist_max = _dist * 1.35


func _poner_mar() -> void:
	var mar := MeshInstance3D.new()
	var plano := PlaneMesh.new()
	plano.size = Vector2(60, 60)
	mar.mesh = plano
	var m := ShaderMaterial.new()
	m.shader = preload("res://escenas/agua.gdshader")
	m.set_shader_parameter("costa", load("res://horneado/costa_%d.png" % p.tablero.forma))
	m.set_shader_parameter("medio", Mallas.MEDIO_MAR)
	mar.material_override = m
	mar.position = _medio + Vector3(0, -0.06, 0)
	add_child(mar)
	_adornos.append(mar)


func _ficha(num: int) -> Node3D:
	var n := Node3D.new()
	var disco := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.235
	c.bottom_radius = 0.25
	c.height = 0.05
	c.radial_segments = 20
	c.rings = 1
	disco.mesh = c
	disco.material_override = _mat_ficha(false)
	disco.name = "disco"
	n.add_child(disco)
	var caliente := num in [6, 8]
	var txt := Label3D.new()
	txt.text = str(num)
	txt.font = Estilo.fuente(800)
	txt.font_size = 96
	txt.pixel_size = 0.0031
	txt.modulate = Color(0.78, 0.16, 0.12) if caliente else Color(0.17, 0.13, 0.20)
	txt.outline_size = 0
	txt.rotation.x = -PI / 2
	txt.position = Vector3(0, 0.03, -0.025)
	n.add_child(txt)
	var pun := Label3D.new()
	pun.text = "•".repeat(Tablero.pips(num))
	pun.font = Estilo.fuente(800)
	pun.font_size = 56
	pun.pixel_size = 0.0025
	pun.modulate = txt.modulate
	pun.outline_size = 0
	pun.rotation.x = -PI / 2
	pun.position = Vector3(0, 0.03, 0.135)
	n.add_child(pun)
	return n


static var _mats_ficha := {}


static func _mat_ficha(ceniza: bool) -> StandardMaterial3D:
	if not _mats_ficha.has(ceniza):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(1.0, 0.78, 0.30) if ceniza else Color(0.92, 0.84, 0.66)
		m.roughness = 0.9
		if ceniza:
			m.emission_enabled = true
			m.emission = Color(0.9, 0.45, 0.05)
			m.emission_energy_multiplier = 0.45
		_mats_ficha[ceniza] = m
	return _mats_ficha[ceniza]


func _poner_muelle(m: Dictionary) -> void:
	var t := p.tablero
	var a := t.cruces[t.bordes[m.borde][0]]
	var b := t.cruces[t.bordes[m.borde][1]]
	var medio := (a + b) / 2.0
	var fuera := (medio - t.pos_loseta[t.borde_losetas[m.borde][0]]).normalized()
	var n := _malla("muelle")
	n.position = en_isla(medio + fuera * 0.02, 0.02)
	n.rotation.y = -fuera.angle()
	add_child(n)
	var cartel := Sprite3D.new()
	cartel.texture = Estilo.icono("comercio" if m.rec < 0 else Estilo.ICONO_REC[m.rec])
	cartel.pixel_size = 0.0042
	cartel.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	cartel.position = en_isla(medio + fuera * 0.98, 0.62)
	add_child(cartel)
	var tasa := Label3D.new()
	tasa.text = "3:1" if m.rec < 0 else "2:1"
	tasa.font = Estilo.fuente(800)
	tasa.font_size = 72
	tasa.outline_size = 22
	tasa.outline_modulate = Estilo.TINTA
	tasa.pixel_size = 0.0034
	tasa.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	# Desplazado en la imagen, no en el mundo: así queda siempre justo debajo del icono.
	tasa.offset = Vector2(0, -104)
	tasa.no_depth_test = true
	tasa.render_priority = 2
	tasa.outline_render_priority = 1
	cartel.add_child(tasa)
	_adornos.append_array([n, cartel])


func _poner_construccion(c: int) -> Node3D:
	var clave := "c%d" % c
	if _piezas.has(clave):
		_piezas[clave].queue_free()
	var faro: bool = p.nivel[c] == 2
	var n := _malla("%s_%d" % ["faro" if faro else "aldea", p.dueno[c]])
	n.scale = Vector3.ONE * (1.0 if faro else 1.12)
	n.position = en_isla(p.tablero.cruces[c], SUELO - 0.03)
	var hacia := _medio - n.position
	n.rotation.y = atan2(-hacia.z, hacia.x) + PI
	add_child(n)
	_piezas[clave] = n
	return n


func _poner_sendero(e: int) -> Node3D:
	var a := p.tablero.cruces[p.tablero.bordes[e][0]]
	var b := p.tablero.cruces[p.tablero.bordes[e][1]]
	var n := _malla("sendero_%d" % p.senderos[e])
	n.scale = Vector3(1.0, 1.25, 1.25)
	n.position = en_isla((a + b) / 2.0, SUELO - 0.01)
	n.rotation.y = -(b - a).angle()
	add_child(n)
	_piezas["e%d" % e] = n
	return n


func _poner_nube() -> void:
	if _nube == null:
		_nube = Node3D.new()
		var m := MeshInstance3D.new()
		m.mesh = Mallas.pieza("nube")
		m.name = "cuerpo"
		_nube.add_child(m)
		var lluvia := CPUParticles3D.new()
		var gota := BoxMesh.new()
		gota.size = Vector3(0.012, 0.16, 0.012)
		var mg := StandardMaterial3D.new()
		mg.albedo_color = Color(0.72, 0.84, 1.0, 0.75)
		mg.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mg.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gota.material = mg
		lluvia.mesh = gota
		lluvia.amount = 36
		lluvia.lifetime = 0.45
		lluvia.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		lluvia.emission_box_extents = Vector3(0.5, 0.02, 0.3)
		lluvia.direction = Vector3.DOWN
		lluvia.spread = 0.0
		lluvia.gravity = Vector3.ZERO
		lluvia.initial_velocity_min = 2.0
		lluvia.initial_velocity_max = 2.4
		lluvia.position.y = -0.12
		_nube.add_child(lluvia)
		add_child(_nube)
		_flecha = _hacer_flecha()
		add_child(_flecha)
	_nube.position = en_isla(p.tablero.pos_loseta[p.tormenta], ALTO_NUBE + _sube(p.tormenta))
	_apuntar_flecha()


func _sube(l: int) -> float:
	return 0.55 if p.tablero.losetas[l].tipo == Tablero.VOLCAN else 0.0


func _hacer_flecha() -> Node3D:
	var n := MeshInstance3D.new()
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for v: Vector3 in [Vector3(0.22, 0, 0), Vector3(-0.02, 0, 0.13), Vector3(0.04, 0, 0), Vector3(0.22, 0, 0), Vector3(0.04, 0, 0), Vector3(-0.02, 0, -0.13),
			Vector3(0.02, 0, 0), Vector3(-0.22, 0, 0.13), Vector3(-0.16, 0, 0), Vector3(0.02, 0, 0), Vector3(-0.16, 0, 0), Vector3(-0.22, 0, -0.13)]:
		im.surface_add_vertex(v)
	im.surface_end()
	n.mesh = im
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(0.93, 0.95, 1.0)
	n.material_override = m
	return n


func _apuntar_flecha() -> void:
	var de := p.tablero.pos_loseta[p.tormenta]
	var a := p.tablero.pos_loseta[p.proxima_deriva().loseta]
	_flecha.visible = de != a and p.fase != Partida.FIN
	_flecha.set_meta("base", en_isla(de.lerp(a, 0.5), SUELO + 0.32))
	_flecha.position = _flecha.get_meta("base")
	_flecha.rotation.y = -(a - de).angle()


func _pintar_ceniza() -> void:
	for i in _fichas.size():
		if _fichas[i]:
			(_fichas[i].get_node("disco") as MeshInstance3D).material_override = _mat_ficha(i in p.ceniza)


# ------------------------------------------------------------------ sitios que se pueden tocar

func marcar(clase: String, lista: Array, color: Color) -> void:
	limpiar_marcas()
	for i: int in lista:
		var pos := Vector3.ZERO
		var r := 0.17
		match clase:
			"cruce": pos = en_isla(p.tablero.cruces[i], SUELO + 0.09)
			"faro":
				pos = en_isla(p.tablero.cruces[i], SUELO + 0.06)
				r = 0.30
			"borde": pos = en_isla((p.tablero.cruces[p.tablero.bordes[i][0]] + p.tablero.cruces[p.tablero.bordes[i][1]]) / 2.0, SUELO + 0.08)
			"loseta":
				pos = en_isla(p.tablero.pos_loseta[i], SUELO + 0.10)
				r = 0.42
		var n := MeshInstance3D.new()
		var toro := TorusMesh.new()
		toro.inner_radius = r * 0.68
		toro.outer_radius = r
		toro.rings = 20
		toro.ring_segments = 6
		n.mesh = toro
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color.WHITE
		n.material_override = m
		n.position = pos
		# Centro del color del jugador dentro de un aro blanco: destaca sobre cualquier terreno.
		var centro := MeshInstance3D.new()
		var disco := CylinderMesh.new()
		disco.top_radius = r * 0.72
		disco.bottom_radius = r * 0.72
		disco.height = 0.03
		disco.radial_segments = 20
		disco.rings = 1
		centro.mesh = disco
		var mc := StandardMaterial3D.new()
		mc.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mc.albedo_color = Color(color, 0.35 if clase == "loseta" else 0.9)
		mc.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		centro.material_override = mc
		n.add_child(centro)
		add_child(n)
		_marcas.append({"clase": clase, "i": i, "nodo": n, "pos": pos})


func limpiar_marcas() -> void:
	for m: Dictionary in _marcas:
		m.nodo.queue_free()
	_marcas = []


func _tocar(donde: Vector2) -> void:
	var mejor := {}
	var mejor_d := 62.0
	for m: Dictionary in _marcas:
		if camara.is_position_behind(m.pos):
			continue
		var d := camara.unproject_position(m.pos).distance_to(donde)
		if d < mejor_d:
			mejor_d = d
			mejor = m
	if not mejor.is_empty():
		Sonido.tocar("toque")
		sitio_tocado.emit(mejor.clase, mejor.i)


# ------------------------------------------------------------------ cámara

func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch:
		if ev.pressed:
			_dedos[ev.index] = ev.position
			if _dedos.size() == 1:
				_arrastre = 0.0
			else:
				_arrastre = 999.0
				_medir_pellizco()
		else:
			if _dedos.size() == 1 and _dedos.has(ev.index) and _arrastre < 14.0:
				_tocar(ev.position)
			_dedos.erase(ev.index)
	elif ev is InputEventScreenDrag and _dedos.has(ev.index):
		_dedos[ev.index] = ev.position
		_arrastre += ev.relative.length()
		if _dedos.size() == 1 and _arrastre >= 14.0:
			var k := _dist / get_viewport().get_visible_rect().size.y * 0.85
			var mov := Vector3(-ev.relative.x, 0, -ev.relative.y * 1.25) * k
			_foco += mov.rotated(Vector3.UP, _giro)
			var fuera := _foco - _medio
			if fuera.length() > 4.0:
				_foco = _medio + fuera.normalized() * 4.0
		elif _dedos.size() == 2:
			var d0 := _pellizco
			var a0 := _angulo
			_medir_pellizco()
			_dist = clampf(_dist * d0 / maxf(_pellizco, 1.0), 4.0, _dist_max)
			_giro += angle_difference(a0, _angulo)
	elif ev is InputEventMouseButton and ev.pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_dist = clampf(_dist * (0.92 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 1.08), 4.0, _dist_max)


func _medir_pellizco() -> void:
	var v: Array = _dedos.values()
	_pellizco = v[0].distance_to(v[1])
	_angulo = (v[1] - v[0]).angle()


## 2: sombras; 1: sin sombras; 0: además, el 3D a menor resolución (la interfaz sigue nítida).
func aplicar_calidad() -> void:
	sol.shadow_enabled = Ajustes.calidad == 2
	get_viewport().scaling_3d_scale = 0.7 if Ajustes.calidad == 0 else 1.0


## Si este dispositivo no llega a unos 50 fotogramas por segundo, baja un escalón y lo recuerda.
func _medir_fluidez(dt: float) -> void:
	if not Ajustes.calidad_auto or Ajustes.calidad == 0 or dt > 0.25:
		return
	_t_medida += dt
	if _t_medida <= 0.0:
		return
	_n_medida += 1
	if _t_medida >= 2.0:
		if _n_medida / _t_medida < 48.0:
			Ajustes.calidad -= 1
			Ajustes.guardar()
			aplicar_calidad()
		_t_medida = -0.5
		_n_medida = 0


func recentrar() -> void:
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(self, "_foco", _medio, 0.6)
	tw.tween_property(self, "_giro", 0.0, 0.6)
	tw.tween_property(self, "_dist", _dist_max / 1.35, 0.6)


func _process(dt: float) -> void:
	_t += dt
	_medir_fluidez(dt)
	var dir := Vector3(0, sin(_incl), cos(_incl)).rotated(Vector3.UP, _giro)
	var sac := Vector3.ZERO
	if _temblor > 0.0:
		_temblor = maxf(0.0, _temblor - dt)
		sac = Vector3(sin(_t * 71.0), sin(_t * 83.0), sin(_t * 97.0)) * 0.05 * _temblor
	camara.position = _foco + dir * _dist + sac + Vector3(0, 0, _dist * 0.085)
	camara.look_at(_foco + sac + Vector3(0, 0, _dist * 0.085))
	for f in _fichas:
		if f:
			f.rotation.y = _giro
	if _nube:
		_nube.get_node("cuerpo").position.y = sin(_t * 1.3) * 0.04
		_flecha.position = _flecha.get_meta("base") + Vector3(cos(-_flecha.rotation.y), 0, sin(-_flecha.rotation.y)) * sin(_t * 3.0) * 0.05
	var late := 1.0 + sin(_t * 5.0) * 0.12
	for m: Dictionary in _marcas:
		m.nodo.scale = Vector3.ONE * late


# ------------------------------------------------------------------ animar sucesos

func esperar(seg: float) -> void:
	await get_tree().create_timer(seg).timeout


## Anima un suceso y termina cuando ya se ha entendido. `p` ya es el estado posterior.
func animar(s: Dictionary) -> void:
	match s.t:
		"dados": await _animar_dados(s.a, s.b)
		"produccion": await _animar_produccion(s)
		"aldea", "faro":
			var n := _poner_construccion(s.c)
			Sonido.tocar("faro" if s.t == "faro" else "construir")
			_caer(n)
			_polvo(n.position)
			await esperar(0.45)
		"sendero":
			_caer(_poner_sendero(s.e))
			Sonido.tocar("construir", -4.0, 1.25)
			await esperar(0.3)
		"deriva", "tormenta":
			await _mover_nube(s.a)
		"erupcion": await _animar_erupcion(s.losetas)


func _caer(n: Node3D) -> void:
	var y := n.position.y
	var esc := n.scale
	n.position.y = y + 1.6
	n.scale = esc * 0.4
	var tw := create_tween().set_parallel()
	tw.tween_property(n, "position:y", y, 0.42).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.tween_property(n, "scale", esc, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _particulas(pos: Vector3, color: Color, n: int, vel: float, vida: float, tam: float, grav := -4.0) -> void:
	var c := CPUParticles3D.new()
	var b := SphereMesh.new()
	b.radius = tam
	b.height = tam * 2
	b.radial_segments = 6
	b.rings = 3
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	b.material = m
	c.mesh = b
	c.one_shot = true
	c.explosiveness = 0.9
	c.amount = n
	c.lifetime = vida
	c.direction = Vector3.UP
	c.spread = 55.0
	c.initial_velocity_min = vel * 0.5
	c.initial_velocity_max = vel
	c.gravity = Vector3(0, grav, 0)
	var curva := Curve.new()
	curva.add_point(Vector2(0, 1))
	curva.add_point(Vector2(1, 0))
	c.scale_amount_curve = curva
	c.position = pos
	add_child(c)
	c.emitting = true
	get_tree().create_timer(vida + 0.5).timeout.connect(c.queue_free)


func _polvo(pos: Vector3) -> void:
	_particulas(pos, Color(0.96, 0.90, 0.76), 12, 1.6, 0.6, 0.05)


func _animar_dados(a: int, b: int) -> void:
	Sonido.tocar("dados")
	var lado := Vector3.RIGHT.rotated(Vector3.UP, _giro)
	var cerca := Vector3.BACK.rotated(Vector3.UP, _giro)
	var esc := 0.62 * clampf(_dist / 11.0, 0.5, 1.3)
	for k in 2:
		var d := _dados[k]
		var cara: int = [a, b][k]
		var fin := _foco + lado * (0.75 if k == 1 else -0.35) * esc * 1.5 + cerca * (0.2 + 0.25 * k) + Vector3(0, 1.0 + esc * 0.5, 0)
		var ini := fin + lado * -4.5 * esc + cerca * 2.5 + Vector3(0, 2.0, 0)
		var q1 := Mallas.giro_dado(cara, _giro + (0.35 if k == 0 else -0.25))
		var eje := Vector3(1, 0.3, 0.7 - k).normalized()
		d.visible = true
		d.scale = Vector3.ONE * esc
		var tw := create_tween()
		tw.tween_method(func(x: float) -> void:
			var pos := ini.lerp(fin, 1.0 - pow(1.0 - x, 2.2))
			pos.y = fin.y + absf(cos(x * PI * 2.5)) * 1.9 * pow(1.0 - x, 1.4)
			d.position = pos
			d.quaternion = Quaternion(eje, (1.0 - x) * (1.0 - x) * 17.0) * q1, 0.0, 1.0, 0.95 + 0.12 * k)
	await esperar(1.5)
	var fuera := create_tween().set_parallel()
	for d in _dados:
		fuera.tween_property(d, "scale", Vector3.ONE * 0.01, 0.25).set_delay(0.45)
	fuera.chain().tween_callback(func() -> void:
		for d in _dados:
			d.visible = false)


func _animar_produccion(s: Dictionary) -> void:
	var tocadas := {}
	for l in p.tablero.losetas.size():
		if s.total > 0 and p.tablero.losetas[l].num == s.total and _fichas[l]:
			tocadas[l] = true
			var f := _fichas[l]
			var tw := create_tween()
			tw.tween_property(f, "scale", Vector3.ONE * 1.5, 0.16).set_trans(Tween.TRANS_BACK)
			tw.tween_property(f, "scale", Vector3.ONE, 0.3)
			var n := _losetas[l]
			var tw2 := create_tween()
			tw2.tween_property(n, "position:y", 0.10, 0.16).set_trans(Tween.TRANS_SINE)
			tw2.tween_property(n, "position:y", 0.0, 0.3).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	if s.reparto.is_empty():
		if not tocadas.is_empty():
			await esperar(0.4)
		return
	Sonido.tocar("recurso")
	for r: Dictionary in s.reparto:
		recursos_volando.emit(en_isla(p.tablero.pos_loseta[r.loseta], 0.5), r.j, r.rec, r.n)
	await esperar(0.85)


func _mover_nube(l: int) -> void:
	Sonido.tocar("tormenta", -3.0)
	_flecha.visible = false
	var fin := en_isla(p.tablero.pos_loseta[l], ALTO_NUBE + _sube(l))
	var tw := create_tween()
	tw.tween_property(_nube, "position", fin, 0.75).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	_rayo.position = fin
	var luz := create_tween()
	for k in 2:
		luz.tween_property(_rayo, "light_energy", 7.0, 0.04)
		luz.tween_property(_rayo, "light_energy", 0.0, 0.14)
	_apuntar_flecha()
	await esperar(0.2)


func _animar_erupcion(lista: Array) -> void:
	Sonido.tocar("volcan")
	_temblor = 1.6
	var boca := en_isla(p.tablero.pos_loseta[p.tablero.volcan()], 1.0)
	_particulas(boca, Color(1.0, 0.50, 0.12), 46, 5.2, 1.5, 0.06, -6.0)
	_particulas(boca, Color(0.35, 0.30, 0.34), 26, 2.4, 2.0, 0.14, 0.4)
	await esperar(1.0)
	_pintar_ceniza()
	for l: int in lista:
		_particulas(en_isla(p.tablero.pos_loseta[l], 0.6), Color(1.0, 0.80, 0.35), 24, 1.8, 1.0, 0.045)
		var tw := create_tween()
		tw.tween_property(_fichas[l], "scale", Vector3.ONE * 1.6, 0.2)
		tw.tween_property(_fichas[l], "scale", Vector3.ONE, 0.35)
	Sonido.tocar("recurso", 0.0, 1.2)
	await esperar(0.7)


func festejar(j: int) -> void:
	for k in 6:
		var a := TAU * k / 6.0
		_particulas(_medio + Vector3(cos(a) * 3.0, 1.0, sin(a) * 2.4), Estilo.JUGADOR[j].lerp(Color.WHITE, 0.15 * (k % 3)), 26, 5.0, 1.8, 0.07, -4.0)
