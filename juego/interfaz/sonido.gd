extends Node
## Efectos, mar de fondo y música.

var _voces: Array[AudioStreamPlayer] = []
var _musica := AudioStreamPlayer.new()
var _mar := AudioStreamPlayer.new()
var _siguiente := 0
var _cache := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 8:
		var v := AudioStreamPlayer.new()
		_voces.append(v)
		add_child(v)
	for par: Array in [[_musica, "musica", -13.0], [_mar, "mar", -17.0]]:
		var s: AudioStreamWAV = _sonido(par[1])
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = int(s.get_length() * s.mix_rate)
		par[0].stream = s
		par[0].volume_db = par[2]
		add_child(par[0])
	actualizar()


func _sonido(n: String) -> AudioStreamWAV:
	if not _cache.has(n):
		_cache[n] = load("res://sonidos/%s.wav" % n)
	return _cache[n]


func actualizar() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _musica.playing != Ajustes.musica:
		_musica.playing = Ajustes.musica
	if _mar.playing != Ajustes.efectos:
		_mar.playing = Ajustes.efectos


func tocar(n: String, vol := 0.0, tono := 1.0) -> void:
	if not Ajustes.efectos or DisplayServer.get_name() == "headless":
		return
	var v := _voces[_siguiente]
	_siguiente = (_siguiente + 1) % _voces.size()
	v.stream = _sonido(n)
	v.volume_db = vol
	v.pitch_scale = tono
	v.play()


func _notification(que: int) -> void:
	# En segundo plano no debe seguir sonando.
	if que == NOTIFICATION_APPLICATION_PAUSED:
		_musica.stream_paused = true
		_mar.stream_paused = true
	elif que == NOTIFICATION_APPLICATION_RESUMED:
		_musica.stream_paused = false
		_mar.stream_paused = false
