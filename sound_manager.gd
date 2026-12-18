extends Node

# ══════════════════════════════════════════════════════════════
#  SoundManager — Sistema de audio táctico tipo Audio Táctico
#  Pool polifónico de 16 canales para disparos simultáneos
# ══════════════════════════════════════════════════════════════

var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_idx: int = 0
var _bgm_player: AudioStreamPlayer = null
var _step_player: AudioStreamPlayer = null
var _ui_player: AudioStreamPlayer = null

# ── Efectos de disparo ──
var _m4a1_shot: AudioStream   = _safe_load("res://audio/m4a1_shot.ogg")
var _ak47_shot: AudioStream   = _safe_load("res://audio/ak47_shot.ogg")
var _p226_shot: AudioStream   = _safe_load("res://audio/p226_shot.ogg")
var _enemy_shot: AudioStream  = _safe_load("res://audio/enemy_shot.ogg")
var _sniper_shot: AudioStream = _safe_load("res://audio/sniper_shot.wav")
var _reload_sfx: AudioStream  = _safe_load("res://audio/reload.ogg")

# ── Música de fondo ──
var _ambient_bgm: AudioStream = _safe_load("res://audio/tactical_ambient.wav")

# ── UI / Feedback tipo CS ──
var _ui_select_sfx: AudioStream = _safe_load("res://audio/ui_select.wav")
var _ui_deploy_sfx: AudioStream = _safe_load("res://audio/ui_deploy.wav")

# Pitches por arma para realismo (CS usa variación de pitch leve)
const WEAPON_PITCH: Dictionary = {
	0: [0.97, 1.0, 1.02, 0.98, 1.01],   # M4A1
	1: [0.95, 0.98, 1.0,  0.97, 0.99],  # AK-47 (grave)
	2: [1.00, 1.03, 1.05, 1.01, 1.04],  # P226 (agudo)
	3: [0.93, 0.95, 0.97, 0.94, 0.96],  # Sniper (muy grave)
}
var _shot_counters: Dictionary = {0: 0, 1: 0, 2: 0, 3: 0}

static func _safe_load(path: String) -> AudioStream:
	if ResourceLoader.exists(path):
		return load(path)
	return null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	# Pool principal de 16 canales SFX
	for i in range(16):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_sfx_players.append(p)

	# Canal exclusivo de música táctica
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.bus = "Master"
	_bgm_player.stream = _ambient_bgm
	_bgm_player.volume_db = -10.0
	_bgm_player.finished.connect(_on_bgm_finished)
	add_child(_bgm_player)

	# Canal exclusivo para UI (no interrumpe SFX)
	_ui_player = AudioStreamPlayer.new()
	_ui_player.bus = "Master"
	_ui_player.volume_db = -4.0
	add_child(_ui_player)

	start_ambient_music()

# ══════════════════════════════════════════════════════════════
#  MÚSICA DE FONDO
# ══════════════════════════════════════════════════════════════
func start_ambient_music() -> void:
	if _bgm_player and not _bgm_player.playing:
		_bgm_player.play()

func _on_bgm_finished() -> void:
	if _bgm_player:
		_bgm_player.play()

func set_bgm_volume(vol_db: float) -> void:
	if _bgm_player:
		_bgm_player.volume_db = vol_db

# ══════════════════════════════════════════════════════════════
#  DISPAROS DE ARMAS (con variación de pitch por rafaga - CS style)
# ══════════════════════════════════════════════════════════════
func play_gunshot_weapon(weapon_type: int) -> void:
	var stream: AudioStream
	var vol: float
	var pitch: float

	# Variación de pitch por disparo para sonar más real
	var counter: int = _shot_counters.get(weapon_type, 0)
	var pitches: Array = WEAPON_PITCH.get(weapon_type, [1.0])
	pitch = pitches[counter % pitches.size()]
	_shot_counters[weapon_type] = (counter + 1) % pitches.size()

	match weapon_type:
		0: # M4A1
			stream = _m4a1_shot
			vol = 0.5
		1: # AK-47
			stream = _ak47_shot
			vol = 2.5
		2: # P226
			stream = _p226_shot
			vol = -0.5
		3: # Sniper
			stream = _sniper_shot
			vol = 4.0
		_:
			stream = _m4a1_shot
			vol = 0.0

	_play_stream(stream, vol, pitch)

	# Eco suave de bala (delay sintético tipo CS para espacios abiertos)
	if weapon_type == 1 or weapon_type == 3:  # AK y Sniper tienen eco
		_schedule_echo(stream, vol - 14.0, pitch * 0.98, 0.08)

func _schedule_echo(stream: AudioStream, vol: float, pitch: float, delay: float) -> void:
	if not stream:
		return
	await get_tree().create_timer(delay).timeout
	_play_stream(stream, vol, pitch)

# ══════════════════════════════════════════════════════════════
#  SONIDOS TÁCTICOS ESPECÍFICOS
# ══════════════════════════════════════════════════════════════
func play_laser_blast() -> void:
	play_gunshot_weapon(0)

func play_enemy_gunshot() -> void:
	# El enemigo suena más distante (volumen reducido)
	var pitch = randf_range(0.92, 1.06)
	match randi() % 3:
		0: _play_stream(_enemy_shot,  -4.0, pitch)
		1: _play_stream(_ak47_shot,   -6.0, pitch * 0.96)
		2: _play_stream(_m4a1_shot,   -5.5, pitch * 1.02)

func play_reload() -> void:
	_play_stream(_reload_sfx, 0.5, 1.0)

func play_pulse(_state = null) -> void:
	_play_stream(_reload_sfx, -3.0, 1.1)

func play_frequency_switch(_layer = null) -> void:
	play_reload()

func play_ui_select() -> void:
	if _ui_player and _ui_select_sfx:
		_ui_player.stream = _ui_select_sfx
		_ui_player.pitch_scale = randf_range(0.98, 1.02)
		_ui_player.play()

func play_ui_deploy() -> void:
	if _ui_player and _ui_deploy_sfx:
		_ui_player.stream = _ui_deploy_sfx
		_ui_player.pitch_scale = 1.0
		_ui_player.play()

func play_explosion() -> void:
	# Usar disparo de sniper como base de muerte confirmada
	_play_stream(_sniper_shot, -2.0, randf_range(0.5, 0.65))

func play_hit_marker() -> void:
	# Pitido tipo CS al acertar
	var hit_sfx = _safe_load("res://audio/ui_select.wav")
	if hit_sfx:
		_play_stream(hit_sfx, -3.0, randf_range(1.95, 2.15))

func play_bullet_impact_wall() -> void:
	# Impacto de proyectil en concreto/metal
	if _p226_shot:
		_play_stream(_p226_shot, -12.0, randf_range(1.8, 2.4))

# ══════════════════════════════════════════════════════════════
#  MOTOR INTERNO DEL POOL
# ══════════════════════════════════════════════════════════════
func _play_stream(stream: AudioStream, vol_db: float = 0.0, pitch: float = 1.0) -> void:
	if _sfx_players.is_empty() or not stream:
		return
	# Buscar canal libre; si todos están ocupados, usar el siguiente en round-robin
	var target_player: AudioStreamPlayer = null
	for p in _sfx_players:
		if not p.playing:
			target_player = p
			break
	if not target_player:
		target_player = _sfx_players[_sfx_idx]
		_sfx_idx = (_sfx_idx + 1) % _sfx_players.size()

	target_player.stream = stream
	target_player.volume_db = vol_db
	target_player.pitch_scale = pitch
	target_player.play()
