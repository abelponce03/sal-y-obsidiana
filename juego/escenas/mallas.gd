extends RefCounted
## Funde cada modelo en una sola malla con el color en los vértices: una pieza, un dibujado.

const MEDIO_MAR := 11.0
static var _cache := {}
static var _mat: StandardMaterial3D


static func material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.vertex_color_is_srgb = false
		_mat.roughness = 0.85
		_mat.metallic_specular = 0.25
	return _mat


## Malla ya preparada por scripts/hornear.gd. Las piezas de jugador llevan su número: «aldea_2».
static func pieza(nombre: String) -> ArrayMesh:
	if not _cache.has(nombre):
		var m: ArrayMesh = load("res://horneado/%s.res" % nombre)
		m.surface_set_material(0, material())
		_cache[nombre] = m
	return _cache[nombre]


## Distancia a tierra alrededor de la isla, para el color del mar y la espuma.
static func costa(posiciones: Array[Vector2]) -> Image:
	const N := 128
	var a := Vector2(INF, INF)
	var b := -a
	for v in posiciones:
		a = a.min(v)
		b = b.max(v)
	var im := Image.create(N, N, false, Image.FORMAT_L8)
	for y in N:
		for x in N:
			var q := Vector2(x + 0.5, y + 0.5) / N * 2.0 * MEDIO_MAR - Vector2(MEDIO_MAR, MEDIO_MAR) + (a + b) / 2.0
			var d := INF
			for c in posiciones:
				var r := (q - c).abs()
				# Distancia aproximada a un hexágono de punta hacia arriba.
				d = minf(d, maxf(r.x, r.x * 0.5 + r.y * 0.8660254) - 0.8660254)
			var v := clampf(d / 3.0, 0, 1)
			im.set_pixel(x, y, Color(v, v, v))
	return im


# ------------------------------------------------------------------ lo que sigue solo lo usa scripts/hornear.gd

static func _modelo(nombre: String, jugador: Color) -> ArrayMesh:
	var escena: Node = (load("res://modelos/%s.glb" % nombre) as PackedScene).instantiate()
	var m := _fundir(escena, jugador)
	escena.free()
	return m


static func _fundir(raiz: Node, jugador: Color) -> ArrayMesh:
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var cs := PackedColorArray()
	var pila: Array = [[raiz, Transform3D.IDENTITY]]
	while not pila.is_empty():
		var par: Array = pila.pop_back()
		var n: Node = par[0]
		var tr: Transform3D = par[1] * (n as Node3D).transform if n is Node3D else par[1]
		for h in n.get_children():
			pila.append([h, tr])
		if not n is MeshInstance3D:
			continue
		var malla: Mesh = n.mesh
		for s in malla.get_surface_count():
			var m := malla.surface_get_material(s)
			var color := Color.WHITE
			if m is BaseMaterial3D:
				color = jugador if m.resource_name.begins_with("jugador") or _magenta(m.albedo_color) else m.albedo_color
			var arr := malla.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
			for k in range(0, idx.size() - 2, 3):
				var a := tr * v[idx[k]]
				var b := tr * v[idx[k + 1]]
				var c := tr * v[idx[k + 2]]
				var nor := (c - a).cross(b - a).normalized()
				vs.append_array([a, b, c])
				ns.append_array([nor, nor, nor])
				cs.append_array([color, color, color])
	return _hacer(vs, ns, cs)


static func _magenta(c: Color) -> bool:
	return c.r > 0.9 and c.g < 0.1 and c.b > 0.9


static func _hacer(vs: PackedVector3Array, ns: PackedVector3Array, cs: PackedColorArray) -> ArrayMesh:
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_NORMAL] = ns
	arr[Mesh.ARRAY_COLOR] = cs
	var res := ArrayMesh.new()
	res.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	res.surface_set_material(0, material())
	return res


## Dado de esquinas biseladas con puntos; la cara 1 mira a +Y, la 6 a -Y.
static func _dado() -> ArrayMesh:
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var cs := PackedColorArray()
	var marfil := Color(0.98, 0.94, 0.84)
	var tinta := Color(0.16, 0.12, 0.2)
	const H := 0.5
	const B := 0.40
	var tri := func(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
		var n := (c - a).cross(b - a).normalized()
		if n.dot(a + b + c) < 0.0:
			n = -n
			var x := b
			b = c
			c = x
		vs.append_array([a, b, c])
		ns.append_array([n, n, n])
		cs.append_array([color, color, color])
	for f in CARAS:
		var n: Vector3 = CARAS[f]
		var u := Vector3(n.y, n.z, n.x)
		var w := n.cross(u)
		var q := [n * H + u * B + w * B, n * H - u * B + w * B, n * H - u * B - w * B, n * H + u * B - w * B]
		tri.call(q[0], q[1], q[2], marfil)
		tri.call(q[0], q[2], q[3], marfil)
		for p: Vector2 in PUNTOS[f]:
			var centro := n * (H + 0.004) + u * p.x * 0.23 + w * p.y * 0.23
			var radio := 0.13 if f == 1 else 0.085
			for k in 8:
				var a0 := TAU * k / 8.0
				var a1 := TAU * (k + 1) / 8.0
				tri.call(centro, centro + (u * cos(a0) + w * sin(a0)) * radio, centro + (u * cos(a1) + w * sin(a1)) * radio,
					Color(0.80, 0.24, 0.18) if f == 1 else tinta)
		# Biseles de arista, una vez por par de caras.
		for g in CARAS:
			var m: Vector3 = CARAS[g]
			if g > f and absf(n.dot(m)) < 0.1:
				var e := n.cross(m)
				var a := n * H + m * B
				var b := n * B + m * H
				tri.call(a + e * B, a - e * B, b - e * B, marfil)
				tri.call(a + e * B, b - e * B, b + e * B, marfil)
	for x: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				tri.call(Vector3(x * H, y * B, z * B), Vector3(x * B, y * H, z * B), Vector3(x * B, y * B, z * H), marfil)
	return _hacer(vs, ns, cs)


const CARAS := {1: Vector3.UP, 6: Vector3.DOWN, 2: Vector3.RIGHT, 5: Vector3.LEFT, 3: Vector3.BACK, 4: Vector3.FORWARD}
const PUNTOS := {
	1: [Vector2.ZERO],
	2: [Vector2(-1, -1), Vector2(1, 1)],
	3: [Vector2(-1, -1), Vector2.ZERO, Vector2(1, 1)],
	4: [Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1)],
	5: [Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2.ZERO],
	6: [Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, 0), Vector2(1, 0)],
}


## Giro que deja la cara pedida hacia arriba.
static func giro_dado(cara: int, vuelta := 0.0) -> Quaternion:
	var n: Vector3 = CARAS[cara]
	var q := Quaternion.IDENTITY
	if n == Vector3.DOWN:
		q = Quaternion(Vector3.RIGHT, PI)
	elif n != Vector3.UP:
		q = Quaternion(n, Vector3.UP)
	return Quaternion(Vector3.UP, vuelta) * q


## Nube de tormenta: bolas de pocas caras, más oscuras por abajo.
static func _nube() -> ArrayMesh:
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var cs := PackedColorArray()
	for b: Array in [[Vector3(0, 0, 0), 0.34], [Vector3(0.34, -0.03, 0.05), 0.26], [Vector3(-0.34, -0.02, -0.02), 0.27],
			[Vector3(0.10, 0.10, -0.24), 0.24], [Vector3(-0.12, 0.06, 0.25), 0.23], [Vector3(0.55, -0.08, -0.03), 0.16],
			[Vector3(-0.56, -0.07, 0.06), 0.17], [Vector3(0.08, 0.22, 0.02), 0.22]]:
		var e := SphereMesh.new()
		e.radius = b[1]
		e.height = b[1] * 1.7
		e.radial_segments = 9
		e.rings = 5
		var arr := e.get_mesh_arrays()
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		for i: int in arr[Mesh.ARRAY_INDEX]:
			vs.append(v[i] + b[0])
			ns.append(n[i])
			cs.append(Color(0.20, 0.21, 0.32).lerp(Color(0.56, 0.58, 0.70), clampf(((v[i] + b[0]).y + 0.25) * 1.6, 0, 1)))
	return _hacer(vs, ns, cs)
