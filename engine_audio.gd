extends AudioStreamPlayer
class_name EngineAudioSynth
## Smooth, Deep, Click-Free Two-Layer Supercar Engine Audio (Zero-Lag Native WAV, PC + Web + Mobile):
##   - Zero whip/lash sounds (no harsh BOV/backfire noise bursts on launch or gear shifts!)
##   - 100% periodic raised-cosine combustion waves through a 2-pole warm exhaust resonator (zero loop clicks!)
##   - Layer 1 (self): Deep chesty exhaust body; Layer 2 (_roar_player): Smooth high-RPM intake/exhaust roar
##   - 0% per-frame GDScript DSP -> zero impact on FPS!

var rpm_ratio: float = 0.12
var speed_ratio: float = 0.0
var engine_type: int = 0 # 0=V10 GT3, 1=V12 Exotic, 2=V8 Deep Muscle
var nitro_on: bool = false
var drifting_on: bool = false
var active_engine: bool = false

var _roar_player: AudioStreamPlayer = null
var _sfx_player: AudioStreamPlayer = null
var _screech_player: AudioStreamPlayer = null
var _body_streams: Array[AudioStreamWAV] = []
var _roar_streams: Array[AudioStreamWAV] = []
var _impact_wav: AudioStreamWAV = null
var _cur_eng_type: int = -1
var _smooth_pitch: float = 0.72
var _smooth_vol: float = -18.0
var _smooth_roar_vol: float = -34.0
var _smooth_screech: float = -40.0

func _ready() -> void:
	# Bake 100% periodic, click-free 2-layer engine WAVs once at boot -> 0% CPU per frame!
	_body_streams = [
		_bake_engine_layer(0, false), # V10 GT3 deep exhaust body
		_bake_engine_layer(1, false), # V12 Exotic warm body
		_bake_engine_layer(2, false), # V8 Deep Muscle rumble
	]
	_roar_streams = [
		_bake_engine_layer(0, true),  # V10 GT3 smooth high-RPM roar
		_bake_engine_layer(1, true),  # V12 Exotic smooth high-RPM scream
		_bake_engine_layer(2, true),  # V8 Deep Muscle bark
	]
	_impact_wav = _bake_impact_wav()

	bus = "Master"
	stream = _body_streams[0]
	_cur_eng_type = 0
	volume_db = -24.0
	pitch_scale = 0.72

	_roar_player = AudioStreamPlayer.new()
	_roar_player.bus = "Master"
	_roar_player.stream = _roar_streams[0]
	_roar_player.volume_db = -36.0
	_roar_player.pitch_scale = 0.72
	add_child(_roar_player)

	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.bus = "Master"
	_sfx_player.volume_db = -4.0
	add_child(_sfx_player)

	_screech_player = AudioStreamPlayer.new()
	_screech_player.bus = "Master"
	_screech_player.stream = _bake_screech_loop()
	_screech_player.volume_db = -40.0
	add_child(_screech_player)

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

static func _bake_engine_layer(e_type: int, is_roar: bool) -> AudioStreamWAV:
	# 100% periodic continuous combustion waveform + 2-pole resonant exhaust muffler (ZERO clicks/whips!)
	var sr: int = 22050
	var base_hz: float = 56.0 if e_type == 0 else (64.0 if e_type == 1 else 44.0)
	var cycles: int = 24
	var n: int = int(round(float(cycles) * float(sr) / base_hz))
	var buf := PackedFloat32Array()
	buf.resize(n)

	# 2-pole resonant exhaust cavity filter
	var cutoff_hz: float = (780.0 if e_type == 1 else (660.0 if e_type == 0 else 520.0)) if is_roar else (270.0 if e_type == 2 else 340.0)
	var res_q: float = 0.52 if is_roar else 0.40
	var f_c: float = clampf(2.0 * sin(PI * cutoff_hz / float(sr)), 0.02, 0.85)
	var lp: float = 0.0
	var bp: float = 0.0

	# Pre-warm filter for 2 full passes so start and end of loop match identically
	for i in range(n * 2):
		var idx: int = i % n
		var t: float = float(idx) / float(n) # 0..1 exact integer cycles -> 100% seamless loop!
		var p: float = t * float(cycles) * TAU

		# Smooth raised-cosine combustion pressure wave (100% continuous, zero abrupt edges!)
		var c1: float = 0.5 + 0.5 * cos(p)
		var pulse_a: float = c1 * c1 * c1 # Smooth cylinder stroke
		var c2: float = 0.5 + 0.5 * cos(p + PI)
		var pulse_b: float = (c2 * c2 * c2) * (0.68 if e_type == 2 else 0.78)
		# Gentle organic multi-cylinder firing modulation (exact integer sub-cycles)
		var cyl_mod: float = 0.88 + 0.12 * sin(t * 6.0 * TAU)

		# Deep crankshaft sub-rumble + warm motorsport exhaust harmonics (all exact integer multiples)
		var crank_sub: float = sin(p * 0.5) * (0.50 if not is_roar else 0.10)
		var h1: float = sin(p) * 0.52
		var h15: float = sin(p * 1.5 + 0.35) * (0.32 if e_type == 0 else 0.18)
		var h2: float = sin(p * 2.0 + 0.7) * 0.40
		var h3: float = sin(p * 3.0 + 1.1) * (0.34 if is_roar else 0.16)
		var h4: float = sin(p * 4.0 + 0.4) * (0.22 if is_roar else 0.08)

		var raw: float = (pulse_a + pulse_b - 0.55) * cyl_mod * 1.25 + crank_sub + h1 + h15 + h2 + h3 + h4
		var sat: float = tanh(raw * (1.55 if is_roar else 1.35))

		# Warm resonant exhaust muffler filter
		var hp: float = sat - lp - res_q * bp
		bp += f_c * hp
		lp += f_c * bp

		if i >= n:
			var out_s: float = (bp * 0.68 + lp * 0.42) if is_roar else (lp * 0.88 + bp * 0.24)
			buf[idx] = clampf(tanh(out_s * 1.38) * 0.86, -0.90, 0.90)
	return _make_wav(buf, sr, true)

static func _bake_screech_loop() -> AudioStreamWAV:
	var sr: int = 16000
	var n: int = 8000
	var buf := PackedFloat32Array()
	buf.resize(n)
	for i in range(n):
		var t: float = float(i) / float(n)
		var mod: float = 1.0 + sin(t * 10.0 * TAU) * 0.08
		var s: float = sin(t * 360.0 * TAU * mod) * 0.42 + sin(t * 540.0 * TAU) * 0.24
		buf[i] = clampf(s * 0.36, -0.80, 0.80)
	return _make_wav(buf, sr, true)

static func _bake_impact_wav() -> AudioStreamWAV:
	var sr: int = 16000
	var n: int = 4400
	var buf := PackedFloat32Array()
	buf.resize(n)
	for i in range(n):
		var env: float = exp(-float(i) / 680.0)
		var body: float = sin(float(i) * 0.028) * 0.82 + sin(float(i) * 0.072) * 0.28
		buf[i] = tanh(body * env * 1.6) * 0.85
	return _make_wav(buf, sr, false)

func _play_one_shot(wav: AudioStreamWAV, vol_db: float = -6.0, pitch: float = 1.0) -> void:
	if _sfx_player and wav:
		_sfx_player.stream = wav
		_sfx_player.volume_db = vol_db
		_sfx_player.pitch_scale = pitch
		_sfx_player.play()

func trigger_backfire() -> void:
	pass # Eliminado para evitar latigazos/chasquidos al arrancar o cambiar marcha

func trigger_bov() -> void:
	pass # Eliminado para evitar latigazos al acelerar o soltar pedal

func trigger_fia_beep(_is_go: bool = false) -> void:
	pass # Solo sonido limpio del motor

func trigger_impact(intensity: float = 0.85) -> void:
	var v_db: float = lerpf(-14.0, -4.0, clampf(intensity, 0.15, 1.0))
	_play_one_shot(_impact_wav, v_db, randf_range(0.86, 1.04))

func trigger_thunder() -> void:
	pass # Solo sonido limpio del motor

func trigger_whoosh(_intensity: float = 0.85) -> void:
	pass # Eliminado para evitar latigazos de viento artificial

func _process(delta: float) -> void:
	var et: int = clampi(engine_type, 0, _body_streams.size() - 1)
	if et != _cur_eng_type and not _body_streams.is_empty():
		_cur_eng_type = et
		var was_playing: bool = playing
		stream = _body_streams[et]
		if _roar_player:
			_roar_player.stream = _roar_streams[et]
		if was_playing:
			play()
			if _roar_player:
				_roar_player.play()

	if not active_engine:
		if playing:
			_smooth_vol = move_toward(_smooth_vol, -42.0, delta * 60.0)
			volume_db = _smooth_vol
			if _smooth_vol <= -40.0:
				stop()
		if _roar_player and _roar_player.playing:
			_smooth_roar_vol = move_toward(_smooth_roar_vol, -42.0, delta * 70.0)
			_roar_player.volume_db = _smooth_roar_vol
			if _smooth_roar_vol <= -40.0:
				_roar_player.stop()
		if _screech_player and _screech_player.playing:
			_screech_player.stop()
		return

	if not playing:
		play()
	if _roar_player and not _roar_player.playing:
		_roar_player.play()

	var rpm: float = clampf(rpm_ratio, 0.0, 1.0)
	var spd: float = clampf(speed_ratio, 0.0, 1.0)
	# Smooth, continuous, muscular automotive pitch band (0.68..1.65)
	var target_pitch: float = lerpf(0.68, 1.48, rpm) + spd * 0.14 + (0.12 if nitro_on else 0.0)
	var target_body_vol: float = lerpf(-6.0, 0.8, clampf(rpm * 0.65 + spd * 0.35, 0.0, 1.0)) + (1.2 if nitro_on else 0.0)
	var roar_t: float = clampf((rpm - 0.20) / 0.80, 0.0, 1.0)
	var target_roar_vol: float = lerpf(-22.0, 0.2, roar_t) + (1.8 if nitro_on else 0.0)

	_smooth_pitch = lerpf(_smooth_pitch, target_pitch, clampf(delta * 10.0, 0.0, 1.0))
	_smooth_vol = lerpf(_smooth_vol, target_body_vol, clampf(delta * 9.0, 0.0, 1.0))
	_smooth_roar_vol = lerpf(_smooth_roar_vol, target_roar_vol, clampf(delta * 10.0, 0.0, 1.0))

	pitch_scale = clampf(_smooth_pitch, 0.60, 1.90)
	volume_db = clampf(_smooth_vol, -24.0, 2.4)
	if _roar_player:
		_roar_player.pitch_scale = clampf(_smooth_pitch * 1.05, 0.64, 2.00)
		_roar_player.volume_db = clampf(_smooth_roar_vol, -30.0, 2.2)

	# Tire screech loop only while drifting
	if _screech_player:
		if drifting_on and spd > 0.14:
			if not _screech_player.playing:
				_screech_player.play()
			_smooth_screech = lerpf(_smooth_screech, -8.5, clampf(delta * 12.0, 0.0, 1.0))
			_screech_player.volume_db = _smooth_screech
			_screech_player.pitch_scale = lerpf(0.85, 1.18, spd)
		elif _screech_player.playing:
			_smooth_screech = move_toward(_smooth_screech, -42.0, delta * 75.0)
			_screech_player.volume_db = _smooth_screech
			if _smooth_screech <= -40.0:
				_screech_player.stop()
