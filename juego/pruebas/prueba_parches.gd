extends "res://pruebas/base.gd"
## Un parche es código: solo entra si es nuestro, está entero, encaja y es más nuevo.

const Version := preload("res://version.gd")

var A: GDScript = null
var Act: GDScript = null
var _k: CryptoKey
var _pub := ""


func _firmar(cab: Dictionary, k: CryptoKey = null) -> String:
	var t := JSON.stringify(cab)
	var f := Crypto.new().sign(HashingContext.HASH_SHA256, t.sha256_buffer(), k if k else _k)
	return JSON.stringify({"cabecera": t, "firma": Marshalls.raw_to_base64(f)})


func _cab(pck: PackedByteArray, cambios := {}) -> Dictionary:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(pck)
	return {"numero": Version.NUMERO + 1, "nombre": "9.9.9", "base": A.BASE, "tam": pck.size(),
		"sha256": h.finish().hex_encode()}.merged(cambios, true)


func prueba_solo_entra_lo_autentico() -> void:
	A = load("res://arranque.gd")
	Act = load("res://red/actualizador.gd")
	_k = Crypto.new().generate_rsa(2048)
	_pub = _k.save_to_string(true)
	var pck := "contenido".to_utf8_buffer()
	A.descartar()
	var bueno := _firmar(_cab(pck))
	cierto(Act.instalar(bueno, pck) != "", "firmado con otra clave que la del juego")
	cierto(Act.instalar(bueno.replace("9.9.9", "9.9.8"), pck, _pub) != "", "cabecera retocada")
	cierto(Act.instalar(bueno, "contenidO".to_utf8_buffer(), _pub) != "", "contenido cambiado")
	cierto(Act.instalar(bueno, pck.slice(0, 4), _pub) != "", "contenido cortado")
	cierto(Act.instalar(_firmar(_cab(pck, {"base": A.BASE + 1})), pck, _pub) != "", "para otro APK")
	cierto(Act.instalar(_firmar(_cab(pck, {"numero": Version.NUMERO})), pck, _pub) != "", "la misma versión")
	cierto(Act.instalar(_firmar(_cab(pck, {"numero": 1})), pck, _pub) != "", "una versión anterior")
	for basura: String in ["", "{", "[]", "{\"cabecera\":1,\"firma\":2}", "{\"cabecera\":\"{}\",\"firma\":\"AAAA\"}"]:
		cierto(Act.instalar(basura, pck, _pub) != "", "basura: %s" % basura)
	cierto(not FileAccess.file_exists(A.META), "nada de lo rechazado se guarda")
	igual(Act.instalar(bueno, pck, _pub), "", "el bueno entra")
	igual(FileAccess.get_file_as_bytes(A.PCK), pck, "y se guarda entero")
	A.descartar()
	cierto(not FileAccess.file_exists(A.PCK), "se puede volver al APK")


func prueba_de_movil_a_movil() -> void:
	# Un móvil sirve por TCP y otro recibe. Con una firma ajena debe cortar sin guardar nada.
	var pck := Crypto.new().generate_random_bytes(300000)
	var srv := TCPServer.new()
	igual(srv.listen(24692), OK, "puerto libre")
	var act: Node = root.get_node("Actualizador")
	var res: Array = []
	act.terminado.connect(func(e: String) -> void: res.append(e))
	act.pedir_a("127.0.0.1")
	var datos: PackedByteArray = Act.empaquetar(_firmar(_cab(pck)), pck)
	var s: StreamPeerTCP = null
	# La primera conexión se corta a mitad: debe volver a intentarlo por su cuenta.
	var cortada := false
	act._limite = Time.get_ticks_msec() + 300
	var fin := Time.get_ticks_msec() + 5000
	while res.is_empty() and Time.get_ticks_msec() < fin:
		if s == null and srv.is_connection_available():
			s = srv.take_connection()
			if not cortada:
				cortada = true
				s.disconnect_from_host()
				s = null
			else:
				s.put_partial_data(datos)
		await process_frame
	igual(res.size(), 1, "termina")
	cierto(res.size() == 1 and "auténtica" in res[0], "por no ser auténtico: %s" % [res])
	cierto(not FileAccess.file_exists(A.META), "sin guardar nada")
	srv.stop()
