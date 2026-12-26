extends SceneTree
## Ejecutor mínimo: cada método `prueba_*` es un caso. Sale con código 1 si algo falla.

var fallos := 0
var comprobaciones := 0
var _caso := ""


func _initialize() -> void:
	_ejecutar.call_deferred()


func _ejecutar() -> void:
	var t0 := Time.get_ticks_msec()
	var casos := 0
	for m in get_method_list():
		if m.name.begins_with("prueba_"):
			_caso = m.name
			casos += 1
			await call(m.name)
	print("%s: %d casos, %d comprobaciones, %d fallos (%.1f s)" % [get_script().resource_path.get_file(), casos,
		comprobaciones, fallos, (Time.get_ticks_msec() - t0) / 1000.0])
	quit(1 if fallos > 0 or casos == 0 else 0)


func cierto(v: bool, que: String) -> void:
	comprobaciones += 1
	if not v:
		fallos += 1
		printerr("  FALLO %s: %s" % [_caso, que])


func igual(a: Variant, b: Variant, que: String) -> void:
	cierto(a == b, "%s: esperaba %s y es %s" % [que, b, a])
