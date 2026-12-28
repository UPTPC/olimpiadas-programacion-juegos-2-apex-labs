extends Node
## Turso (libSQL) Cloud Database & Player Auth Client for APEX VELOCITY: GRAND PRIX
## Works natively on Android, WebGL2 (itch.io), and Desktop via Turso Hrana HTTP v2 Pipeline API.
##
## HOW TO CONNECT YOUR TURSO DATABASE:
##   1. Paste your Turso Database URL below (e.g. "libsql://apex-velocity-tuusuario.turso.io")
##   2. Paste your Turso Auth Token below (from `turso db tokens create apex-velocity`)
##   3. Export & upload — every player who registers or logs in is automatically stored in Turso!

const TURSO_DB_URL: String = "" # Ej: "libsql://apex-velocity-usuario.turso.io"
const TURSO_AUTH_TOKEN: String = "" # Pega aquí tu Auth Token de Turso

const LOCAL_DB_PATH: String = "user://apex_players_db.json"
const CONFIG_OVERRIDE_PATH: String = "user://turso_config.json"

signal auth_completed(ok: bool, mode: String, message: String, profile: Dictionary)

var _http: HTTPRequest = null
var _busy: bool = false
var _table_ready: bool = false
var _runtime_url: String = ""
var _runtime_token: String = ""

func _ready() -> void:
	_load_credentials()

func _load_credentials() -> void:
	_runtime_url = TURSO_DB_URL.strip_edges()
	_runtime_token = TURSO_AUTH_TOKEN.strip_edges()
	if FileAccess.file_exists(CONFIG_OVERRIDE_PATH):
		var f := FileAccess.open(CONFIG_OVERRIDE_PATH, FileAccess.READ)
		if f:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			f.close()
			if parsed is Dictionary:
				var d: Dictionary = parsed as Dictionary
				var u: String = str(d.get("url", "")).strip_edges()
				var t: String = str(d.get("token", "")).strip_edges()
				if not u.is_empty():
					_runtime_url = u
				if not t.is_empty():
					_runtime_token = t

func is_cloud_configured() -> bool:
	return not _runtime_url.is_empty() and not _runtime_token.is_empty()

func _get_pipeline_url() -> String:
	var base: String = _runtime_url
	if base.begins_with("libsql://"):
		base = "https://" + base.substr(9)
	while base.ends_with("/"):
		base = base.substr(0, base.length() - 1)
	if not base.ends_with("/v2/pipeline"):
		base += "/v2/pipeline"
	return base

func _hash_password(username: String, password: String) -> String:
	return ("%s::%s::apex_velocity_gp_2026" % [username.to_upper(), password]).sha256_text()

func _get_platform_tag() -> String:
	if OS.has_feature("android"):
		return "android"
	elif OS.has_feature("web"):
		return "web_itch"
	return OS.get_name().to_lower()

func _now_iso() -> String:
	return Time.get_datetime_string_from_system(true, false)

# ==================== LOCAL CACHE / FALLBACK DB ====================
func _load_local_db() -> Dictionary:
	if not FileAccess.file_exists(LOCAL_DB_PATH):
		return {}
	var f := FileAccess.open(LOCAL_DB_PATH, FileAccess.READ)
	if not f:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	return parsed as Dictionary if parsed is Dictionary else {}

func _save_local_db(db: Dictionary) -> void:
	var f := FileAccess.open(LOCAL_DB_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(db))
		f.close()

func _local_register(user: String, pass_hash: String) -> Dictionary:
	var db: Dictionary = _load_local_db()
	if db.has(user):
		return {"ok": false, "msg": "Ese usuario ya existe. Usa INICIAR SESIÓN."}
	var prof: Dictionary = {
		"username": user,
		"password_hash": pass_hash,
		"cash": 15000,
		"gold": 120,
		"races_played": 0,
		"best_lap_sec": 0.0,
		"platform": _get_platform_tag(),
		"created_at": _now_iso(),
		"last_login": _now_iso(),
		"source": "local",
	}
	db[user] = prof
	_save_local_db(db)
	return {"ok": true, "msg": "¡Piloto registrado! Bienvenido, %s." % user, "profile": prof}

func _local_login(user: String, pass_hash: String) -> Dictionary:
	var db: Dictionary = _load_local_db()
	if not db.has(user):
		return {"ok": false, "msg": "Usuario no encontrado. Pulsa REGISTRARSE primero."}
	var prof: Dictionary = db[user] as Dictionary
	if str(prof.get("password_hash", "")) != pass_hash:
		return {"ok": false, "msg": "Contraseña incorrecta. Intenta de nuevo."}
	prof["last_login"] = _now_iso()
	db[user] = prof
	_save_local_db(db)
	return {"ok": true, "msg": "Sesión iniciada: %s" % user, "profile": prof}

# ==================== PUBLIC AUTH API ====================
func register_player(raw_user: String, raw_pass: String) -> void:
	var user: String = raw_user.strip_edges().to_upper()
	var pwd: String = raw_pass.strip_edges()
	if user.length() < 3:
		emit_signal("auth_completed", false, "register", "El usuario debe tener al menos 3 caracteres.", {})
		return
	if pwd.length() < 4:
		emit_signal("auth_completed", false, "register", "La contraseña debe tener al menos 4 caracteres.", {})
		return
	var ph: String = _hash_password(user, pwd)
	if not is_cloud_configured():
		var res: Dictionary = _local_register(user, ph)
		emit_signal("auth_completed", bool(res["ok"]), "register", str(res["msg"]), res.get("profile", {}))
		return
	_send_turso_register(user, ph)

func login_player(raw_user: String, raw_pass: String) -> void:
	var user: String = raw_user.strip_edges().to_upper()
	var pwd: String = raw_pass.strip_edges()
	if user.length() < 3 or pwd.length() < 4:
		emit_signal("auth_completed", false, "login", "Ingresa tu usuario y contraseña (mín. 4 caracteres).", {})
		return
	var ph: String = _hash_password(user, pwd)
	if not is_cloud_configured():
		var res: Dictionary = _local_login(user, ph)
		emit_signal("auth_completed", bool(res["ok"]), "login", str(res["msg"]), res.get("profile", {}))
		return
	_send_turso_login(user, ph)

func sync_player_stats(raw_user: String, cash: int, gold: int, races_played: int, best_lap_sec: float = 0.0) -> void:
	var user: String = raw_user.strip_edges().to_upper()
	if user.is_empty() or user == "INVITADO":
		return
	var db: Dictionary = _load_local_db()
	if db.has(user):
		var prof: Dictionary = db[user] as Dictionary
		prof["cash"] = cash
		prof["gold"] = gold
		prof["races_played"] = races_played
		if best_lap_sec > 0.0:
			var prev: float = float(prof.get("best_lap_sec", 0.0))
			if prev <= 0.0 or best_lap_sec < prev:
				prof["best_lap_sec"] = best_lap_sec
		prof["last_login"] = _now_iso()
		db[user] = prof
		_save_local_db(db)
	if not is_cloud_configured():
		return
	var reqs: Array = [
		{
			"type": "execute",
			"stmt": {
				"sql": "UPDATE players SET cash = ?, gold = ?, races_played = ?, best_lap_sec = CASE WHEN ? > 0 AND (best_lap_sec = 0 OR ? < best_lap_sec) THEN ? ELSE best_lap_sec END, last_login = CURRENT_TIMESTAMP WHERE username = ?",
				"args": [
					{"type": "integer", "value": str(cash)},
					{"type": "integer", "value": str(gold)},
					{"type": "integer", "value": str(races_played)},
					{"type": "float", "value": best_lap_sec},
					{"type": "float", "value": best_lap_sec},
					{"type": "float", "value": best_lap_sec},
					{"type": "text", "value": user},
				]
			}
		},
		{"type": "close"}
	]
	_fire_background_pipeline(reqs)

# ==================== TURSO HTTP v2 PIPELINE ====================
func _ensure_table_stmt() -> Dictionary:
	return {
		"type": "execute",
		"stmt": {
			"sql": "CREATE TABLE IF NOT EXISTS players (id INTEGER PRIMARY KEY AUTOINCREMENT, username TEXT UNIQUE NOT NULL, password_hash TEXT NOT NULL, cash INTEGER DEFAULT 15000, gold INTEGER DEFAULT 120, races_played INTEGER DEFAULT 0, best_lap_sec REAL DEFAULT 0.0, platform TEXT DEFAULT 'unknown', created_at TEXT DEFAULT CURRENT_TIMESTAMP, last_login TEXT DEFAULT CURRENT_TIMESTAMP)"
		}
	}

func _send_turso_register(user: String, pass_hash: String) -> void:
	if _busy:
		return
	_busy = true
	var reqs: Array = []
	if not _table_ready:
		reqs.append(_ensure_table_stmt())
	reqs.append({
		"type": "execute",
		"stmt": {
			"sql": "INSERT INTO players (username, password_hash, platform) VALUES (?, ?, ?)",
			"args": [
				{"type": "text", "value": user},
				{"type": "text", "value": pass_hash},
				{"type": "text", "value": _get_platform_tag()},
			]
		}
	})
	reqs.append({"type": "close"})
	_execute_auth_pipeline(reqs, "register", user, pass_hash)

func _send_turso_login(user: String, pass_hash: String) -> void:
	if _busy:
		return
	_busy = true
	var reqs: Array = []
	if not _table_ready:
		reqs.append(_ensure_table_stmt())
	reqs.append({
		"type": "execute",
		"stmt": {
			"sql": "SELECT username, password_hash, cash, gold, races_played, best_lap_sec FROM players WHERE username = ? LIMIT 1",
			"args": [{"type": "text", "value": user}]
		}
	})
	reqs.append({
		"type": "execute",
		"stmt": {
			"sql": "UPDATE players SET last_login = CURRENT_TIMESTAMP, platform = ? WHERE username = ? AND password_hash = ?",
			"args": [
				{"type": "text", "value": _get_platform_tag()},
				{"type": "text", "value": user},
				{"type": "text", "value": pass_hash},
			]
		}
	})
	reqs.append({"type": "close"})
	_execute_auth_pipeline(reqs, "login", user, pass_hash)

func _execute_auth_pipeline(reqs: Array, mode: String, user: String, pass_hash: String) -> void:
	if _http and is_instance_valid(_http):
		_http.queue_free()
	_http = HTTPRequest.new()
	_http.timeout = 15.0
	add_child(_http)
	var body_str: String = JSON.stringify({"requests": reqs})
	var headers := PackedStringArray([
		"Authorization: Bearer %s" % _runtime_token,
		"Content-Type: application/json",
	])
	_http.request_completed.connect(func(result: int, code: int, _hdrs: PackedStringArray, body: PackedByteArray):
		_busy = false
		if result != HTTPRequest.RESULT_SUCCESS or code < 200 or code >= 300:
			# Fallback seguro a cuenta local si no hay conexión
			var fb: Dictionary = _local_register(user, pass_hash) if mode == "register" else _local_login(user, pass_hash)
			var fb_msg: String = str(fb["msg"]) + " (Modo offline)"
			emit_signal("auth_completed", bool(fb["ok"]), mode, fb_msg, fb.get("profile", {}))
			return
		var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
		if not (parsed is Dictionary) or not (parsed as Dictionary).has("results"):
			emit_signal("auth_completed", false, mode, "Respuesta inválida de Turso.", {})
			return
		var results: Array = (parsed as Dictionary)["results"]
		var offset: int = 0 if _table_ready else 1
		_table_ready = true
		if results.size() <= offset:
			emit_signal("auth_completed", false, mode, "Error procesando solicitud en Turso.", {})
			return
		var main_res: Dictionary = results[offset] as Dictionary
		if str(main_res.get("type", "")) == "error":
			var err_msg: String = str((main_res.get("error", {}) as Dictionary).get("message", "Error DB"))
			if err_msg.to_lower().find("unique") != -1:
				emit_signal("auth_completed", false, mode, "Ese nombre de piloto ya está registrado en Turso.", {})
			else:
				emit_signal("auth_completed", false, mode, "Turso: " + err_msg, {})
			return
		if mode == "register":
			var prof := {
				"username": user,
				"password_hash": pass_hash,
				"cash": 15000,
				"gold": 120,
				"races_played": 0,
				"best_lap_sec": 0.0,
				"source": "turso",
			}
			var ldb: Dictionary = _load_local_db()
			ldb[user] = prof
			_save_local_db(ldb)
			emit_signal("auth_completed", true, "register", "¡Registrado en Turso Cloud! Bienvenido, %s." % user, prof)
		else:
			var resp: Dictionary = main_res.get("response", {}) as Dictionary
			var res_obj: Dictionary = resp.get("result", {}) as Dictionary
			var rows: Array = res_obj.get("rows", []) as Array
			if rows.is_empty():
				emit_signal("auth_completed", false, "login", "Usuario no registrado. Pulsa CREAR CUENTA.", {})
				return
			var row: Array = rows[0] as Array
			var db_hash: String = str((row[1] as Dictionary).get("value", ""))
			if db_hash != pass_hash:
				emit_signal("auth_completed", false, "login", "Contraseña incorrecta.", {})
				return
			var prof := {
				"username": str((row[0] as Dictionary).get("value", user)),
				"password_hash": db_hash,
				"cash": int(str((row[2] as Dictionary).get("value", "15000"))),
				"gold": int(str((row[3] as Dictionary).get("value", "120"))),
				"races_played": int(str((row[4] as Dictionary).get("value", "0"))),
				"best_lap_sec": float(str((row[5] as Dictionary).get("value", "0.0"))),
				"source": "turso",
			}
			var ldb: Dictionary = _load_local_db()
			ldb[user] = prof
			_save_local_db(ldb)
			emit_signal("auth_completed", true, "login", "¡Sesión iniciada en Turso Cloud!", prof)
	)
	var err: Error = _http.request(_get_pipeline_url(), headers, HTTPClient.METHOD_POST, body_str)
	if err != OK:
		_busy = false
		emit_signal("auth_completed", false, mode, "Error de red al conectar con Turso.", {})

func _fire_background_pipeline(reqs: Array) -> void:
	var bg := HTTPRequest.new()
	bg.timeout = 10.0
	add_child(bg)
	bg.request_completed.connect(func(_r, _c, _h, _b): bg.queue_free())
	var headers := PackedStringArray([
		"Authorization: Bearer %s" % _runtime_token,
		"Content-Type: application/json",
	])
	bg.request(_get_pipeline_url(), headers, HTTPClient.METHOD_POST, JSON.stringify({"requests": reqs}))
