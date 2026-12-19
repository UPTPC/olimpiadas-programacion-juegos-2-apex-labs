extends Node

# ══════════════════════════════════════════════════════════════
#  SoundManager — Gestor de audio UI para APEX VELOCITY: GP
# ══════════════════════════════════════════════════════════════

var _ui_player: AudioStreamPlayer = null
var _ui_select_sfx: AudioStream = _safe_load("res://audio/ui_select.wav")
var _ui_deploy_sfx: AudioStream = _safe_load("res://audio/ui_deploy.wav")

static func _safe_load(path: String) -> AudioStream:
	if ResourceLoader.exists(path):
		return load(path) as AudioStream
	return null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ui_player = AudioStreamPlayer.new()
	_ui_player.bus = "Master"
	_ui_player.volume_db = -4.0
	add_child(_ui_player)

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
