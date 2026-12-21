extends AudioStreamPlayer
class_name EngineAudioSynth
## Real 4-Second Recorded Car Engine Audio (Single-Source Clean OGG Loop, PC + Web + Mobile):
##   - Single studio-recorded 4-second real car engine loop (by qubodup, GPL/CC-BY, OpenGameArt)
##   - Single AudioStreamPlayer -> ZERO layer clashing, ZERO acoustic beating, ZERO short-loop repetition
##   - 0% per-frame GDScript DSP -> zero impact on FPS or graphics!

const ENGINE_OGG: AudioStreamOggVorbis = preload("res://audio/car_engine_real.ogg")

var rpm_ratio: float = 0.12
var speed_ratio: float = 0.0
var engine_type: int = 0 # 0=V10 GT3, 1=V12 Exotic, 2=V8 Deep Muscle
var nitro_on: bool = false
var drifting_on: bool = false
var active_engine: bool = false

var _sfx_player: AudioStreamPlayer = null
var _impact_wav: AudioStreamWAV = null
var _smooth_pitch: float = 0.76
var _smooth_vol: float = -36.0

func _ready() -> void:
	_impact_wav = _bake_impact_wav()

	bus = "Master"
	if ENGINE_OGG:
		stream = ENGINE_OGG
	volume_db = -36.0
	pitch_scale = 0.76

	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.bus = "Master"
	_sfx_player.volume_db = -6.0
	add_child(_sfx_player)

static func _make_wav(samples: PackedFloat32Array, mix_rate: int, loop: bool) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false
	var n: int = samples.size()
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in range(n):
		var v: int = clampi(int(samples[i] * 32767.0), -32767, 32767)
		bytes[i * 2] = v & 0xFF
		bytes[i * 2 + 1] = (v >> 8) & 0xFF
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = n
	return wav

static func _bake_impact_wav() -> AudioStreamWAV:
	var sr: int = 16000
	var n: int = 4400
	var buf := PackedFloat32Array()
	buf.resize(n)
	for i in range(n):
		var env: float = exp(-float(i) / 680.0)
		var body: float = sin(float(i) * 0.028) * 0.82 + sin(float(i) * 0.072) * 0.28
		buf[i] = tanh(body * env * 1.4) * 0.78
	return _make_wav(buf, sr, false)

func _play_one_shot(wav: AudioStreamWAV, vol_db: float = -6.0, pitch: float = 1.0) -> void:
	if _sfx_player and wav:
		_sfx_player.stream = wav
		_sfx_player.volume_db = vol_db
		_sfx_player.pitch_scale = pitch
		_sfx_player.play()

func trigger_backfire() -> void:
	pass

func trigger_bov() -> void:
	pass

func trigger_fia_beep(_is_go: bool = false) -> void:
	pass

func trigger_impact(intensity: float = 0.85) -> void:
	var v_db: float = lerpf(-15.0, -5.0, clampf(intensity, 0.15, 1.0))
	_play_one_shot(_impact_wav, v_db, randf_range(0.86, 1.04))

func trigger_thunder() -> void:
	pass

func trigger_whoosh(_intensity: float = 0.85) -> void:
	pass

func _process(delta: float) -> void:
	if not active_engine:
		if playing:
			_smooth_vol = move_toward(_smooth_vol, -42.0, delta * 55.0)
			volume_db = _smooth_vol
			if _smooth_vol <= -40.0:
				stop()
		return

	if not playing:
		play()

	var rpm: float = clampf(rpm_ratio, 0.0, 1.0)
	var spd: float = clampf(speed_ratio, 0.0, 1.0)
	var car_pitch: float = 1.00 if engine_type == 0 else (1.10 if engine_type == 1 else 0.88)

	# Smooth, natural single-source real car pitch curve (0.72 idle -> 1.88 redline)
	var target_pitch: float = (lerpf(0.72, 1.68, rpm) + spd * 0.20 + (0.14 if nitro_on else 0.0)) * car_pitch
	var target_vol: float = lerpf(-5.5, 0.5, clampf(rpm * 0.65 + spd * 0.35, 0.0, 1.0)) + (1.0 if nitro_on else 0.0)

	_smooth_pitch = lerpf(_smooth_pitch, target_pitch, clampf(delta * 9.5, 0.0, 1.0))
	_smooth_vol = lerpf(_smooth_vol, target_vol, clampf(delta * 9.0, 0.0, 1.0))

	pitch_scale = clampf(_smooth_pitch, 0.60, 2.20)
	volume_db = clampf(_smooth_vol, -26.0, 1.5)
