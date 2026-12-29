extends Node
## LicenseManager — Activación anti-copia vinculada al dispositivo (máx. 2 dispositivos por compra en itch.io)
## - Verifica la compra contra tu servidor Cloudflare Worker (que consulta la API oficial de itch.io).
## - Guarda un recibo cifrado con el ID único del dispositivo (`OS.get_unique_id()`): si alguien copia el archivo
##   o la APK a otro teléfono/PC, no descifra ni activa ULTRA sin una compra válida.

const LICENSE_FILE := "user://apex_license_v1.dat"
const LICENSE_SALT := "ApexVel_DRM_2026_DeviceLock_v11!"
const ITCH_GAME_ID := "5675637"

## Pega aquí la URL de tu Cloudflare Worker cuando lo despliegues (ej: "https://apex-license.tuusuario.workers.dev/activate")
## Mientras esté vacía, las ediciones ULTRA/PC ya pagadas funcionan sin bloqueo para no afectar compradores.
const LICENSE_API_URL := ""

signal activation_finished(ok: bool, message: String, slots_used: int, slots_max: int)

var _is_activated: bool = false
var _licensed_email: String = ""
var _http: HTTPRequest = null
var _busy: bool = false

func _ready() -> void:
	_load_local_license()

func is_enforcement_active() -> bool:
	return not LICENSE_API_URL.strip_edges().is_empty()

func is_license_valid() -> bool:
	if not is_enforcement_active():
		return true
	return _is_activated

func get_licensed_email() -> String:
	return _licensed_email

func get_device_hash() -> String:
	var raw_id: String = OS.get_unique_id()
	if raw_id.is_empty():
		raw_id = OS.get_name() + "::" + OS.get_model_name() + "::" + str(OS.get_processor_count())
	return ("%s::%s" % [raw_id, LICENSE_SALT]).sha256_text()

func _get_device_key() -> String:
	return (get_device_hash() + "::" + LICENSE_SALT).sha256_text().left(32)

func _load_local_license() -> void:
	_is_activated = false
	_licensed_email = ""
	if not FileAccess.file_exists(LICENSE_FILE):
		return
	var cfg := ConfigFile.new()
	if cfg.load_encrypted_pass(LICENSE_FILE, _get_device_key()) != OK:
		return
	var saved_dev: String = str(cfg.get_value("license", "device_hash", ""))
	var saved_tok: String = str(cfg.get_value("license", "token", ""))
	if saved_dev == get_device_hash() and saved_tok.length() >= 16:
		_is_activated = true
		_licensed_email = str(cfg.get_value("license", "owner", ""))

func _save_local_license(owner_label: String, token: String) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("license", "device_hash", get_device_hash())
	cfg.set_value("license", "owner", owner_label)
	cfg.set_value("license", "token", token)
	cfg.set_value("license", "activated_at", Time.get_datetime_string_from_system(true, false))
	cfg.save_encrypted_pass(LICENSE_FILE, _get_device_key())
	_is_activated = true
	_licensed_email = owner_label

func activate_license(email_or_key: String) -> void:
	var clean: String = email_or_key.strip_edges()
	if clean.length() < 5:
		emit_signal("activation_finished", false, "Ingresa tu correo de compra de itch.io o tu Download Key.", 0, 2)
		return
	if not is_enforcement_active():
		emit_signal("activation_finished", true, "Edición ULTRA ya activa en este dispositivo.", 1, 2)
		return
	if _busy:
		return
	_busy = true
	if _http == null:
		_http = HTTPRequest.new()
		_http.timeout = 18.0
		add_child(_http)
		_http.request_completed.connect(_on_request_completed)

	var plat: String = "android" if OS.has_feature("android") else ("windows" if OS.has_feature("windows") else OS.get_name().to_lower())
	var payload := JSON.stringify({
		"game_id": ITCH_GAME_ID,
		"email_or_key": clean,
		"device_id": get_device_hash(),
		"platform": plat,
	})
	var headers := PackedStringArray([
		"Content-Type: application/json",
		"Accept: application/json",
	])
	var err: Error = _http.request(LICENSE_API_URL.strip_edges(), headers, HTTPClient.METHOD_POST, payload)
	if err != OK:
		_busy = false
		emit_signal("activation_finished", false, "Sin conexión a internet para verificar la licencia.", 0, 2)

func _on_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_busy = false
	if result != HTTPRequest.RESULT_SUCCESS:
		emit_signal("activation_finished", false, "No se pudo conectar al servidor de licencias. Revisa tu internet.", 0, 2)
		return
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if not (parsed is Dictionary):
		emit_signal("activation_finished", false, "Respuesta inválida del servidor (HTTP %d)." % response_code, 0, 2)
		return
	var d: Dictionary = parsed as Dictionary
	var ok: bool = bool(d.get("ok", false))
	var msg: String = str(d.get("message", "Licencia activada." if ok else "No se encontró una compra válida en itch.io."))
	var used: int = int(d.get("slots_used", 0))
	var max_s: int = int(d.get("slots_max", 2))
	if ok:
		var tok: String = str(d.get("license_token", ""))
		var owner_l: String = str(d.get("owner", "PROPIETARIO ULTRA"))
		if tok.length() >= 16:
			_save_local_license(owner_l, tok)
	emit_signal("activation_finished", ok, msg, used, max_s)
