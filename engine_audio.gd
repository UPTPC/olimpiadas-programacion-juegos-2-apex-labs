extends AudioStreamPlayer
class_name EngineAudioSynth
## Deep Two-Layer Realistic Supercar Audio Engine (Zero-Lag Native WAV, PC + Web + Mobile!):
##   - Layer 1 (self): Deep chesty combustion pulse + warm resonant exhaust muffler cavity (low-pass)
##   - Layer 2 (_roar_player): Throaty mid-high intake & exhaust bark that swells in at high RPM/Nitro
##   - Realistic pitch range (0.65..1.68) across gears so it NEVER sounds thin or buzzy!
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
var _backfire_wav: AudioStreamWAV = null
var _bov_wav: AudioStreamWAV = null
var _impact_wav: AudioStreamWAV = null
var _cur_eng_type: int = -1
var _smooth_pitch: float = 0.72
var _smooth_vol: float = -18.0
var _smooth_roar_vol: float = -34.0
var _smooth_screech: float = -40.0

func _ready() -> void:
	# Bake 2-layer realistic combustion & exhaust WAVs once at boot -> 0% CPU per frame!
	_body_streams = [
		_bake_engine_layer(0, false), # V10 GT3 deep exhaust body
		_bake_engine_layer(1, false), # V12 Exotic warm body
		_bake_engine_layer(2, false), # V8 Deep Muscle rumble
	]
	_roar_streams = [
		_bake_engine_layer(0, true),  # V10 GT3 high-RPM intake/bark
		_bake_engine_layer(1, true),  # V12 Exotic high-RPM scream
		_bake_engine_layer(2, true),  # V8 Deep Muscle supercharger/bark
	]
	_backfire_wav = _bake_backfire_wav()
	_bov_wav = _bake_bov_wav()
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
	_sfx_player.volume_db = -2.0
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
	# Physically-inspired cylinder firing pulse train + 2-pole resonant exhaust muffler filter
	var sr: int = 22050
	var base_hz: float = 54.0 if e_type == 0 else (62.0 if e_type == 1 else 42.0)
	var cycles: int = 36
	var n: int = int(round(float(cycles) * float(sr) / base_hz))
	var buf := PackedFloat32Array()
	buf.resize(n)

	# 2-pole resonant exhaust cavity filter coefficients
	var cutoff_hz: float = (860.0 if e_type == 1 else (720.0 if e_type == 0 else 580.0)) if is_roar else (290.0 if e_type == 2 else 360.0)
	var res_q: float = 0.58 if is_roar else 0.42
	var f_c: float = clampf(2.0 * sin(PI * cutoff_hz / float(sr)), 0.02, 0.85)
	var lp: float = 0.0
	var bp: float = 0.0
	var rng_s: int = 733199 + e_type * 4099 + (777 if is_roar else 0)
	var air_lp: float = 0.0

	# Pre-warm filter so loop start matches loop end seamlessly
	for i in range(n + 512):
		var idx: int = i % n
		var t: float = float(idx) / float(n)
		var cyc_pos: float = t * float(cycles)
		var cyc_idx: int = int(cyc_pos)
		var frac: float = cyc_pos - float(cyc_idx) # 0..1 within single firing stroke

		# Organic uneven cylinder firing amplitude (real V8/V10/V12 uneven exhaust burble!)
		var cyl_var: float = 0.82 + 0.18 * sin(float(cyc_idx) * (2.1 if e_type == 2 else (1.57 if e_type == 0 else 1.05)))
		# Sharp asymmetric combustion pressure pulse (fast ignition rise + exponential exhaust decay)
		var pulse_a: float = exp(-frac * (6.2 if is_roar else 4.2)) * sin(minf(frac * 9.0, 1.0) * PI * 0.5)
		var frac_b: float = fposmod(frac + (0.48 if e_type == 2 else 0.50), 1.0)
		var pulse_b: float = exp(-frac_b * (7.0 if is_roar else 4.8)) * 0.65

		# Sub-harmonic crankshaft rumble + firing harmonics
		var p: float = cyc_pos * TAU
		var crank_sub: float = sin(p * 0.5) * (0.52 if not is_roar else 0.12)
		var body_h: float = sin(p) * 0.48 + sin(p * 2.0 + 0.6) * 0.36 + sin(p * 1.5 + 0.3) * (0.30 if e_type == 0 else 0.18)

		# Mechanical exhaust airflow rasp
		rng_s = (rng_s * 1664525 + 1013904223) & 0x7fffffff
		var wn: float = float(rng_s) * 9.3132257e-10 - 1.0
		air_lp = lerpf(air_lp, wn, 0.28 if is_roar else 0.14)

		var raw: float = (pulse_a + pulse_b) * cyl_var * 1.35 + crank_sub + body_h + air_lp * (0.42 if is_roar else 0.20)
		# Warm manifold saturation before resonator
		var sat: float = tanh(raw * (1.75 if is_roar else 1.45))

		# State-variable resonant exhaust muffler filter (gives chesty real-car depth!)
		var hp: float = sat - lp - res_q * bp
		bp += f_c * hp
		lp += f_c * bp

		if i >= 512:
			var out_s: float = (bp * 0.72 + lp * 0.38) if is_roar else (lp * 0.86 + bp * 0.26)
			buf[idx] = clampf(tanh(out_s * 1.45) * 0.88, -0.92, 0.92)
	return _make_wav(buf, sr, true)

static func _bake_screech_loop() -> AudioStreamWAV:
	var sr: int = 16000
	var n: int = 8000
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng_s: int = 445566
	var lp: float = 0.0
	for i in range(n):
		var t: float = float(i) / float(n)
		rng_s = (rng_s * 1664525 + 1013904223) & 0x7fffffff
		var wn: float = float(rng_s) * 9.3132257e-10 - 1.0
		lp = lerpf(lp, wn, 0.35)
		var mod: float = 1.0 + sin(t * 14.0 * TAU) * 0.14
		var s: float = (sin(t * 420.0 * TAU * mod) * 0.38 + sin(t * 610.0 * TAU) * 0.20 + lp * 0.48)
		buf[i] = clampf(s * 0.42, -0.85, 0.85)
	return _make_wav(buf, sr, true)

static func _bake_backfire_wav() -> AudioStreamWAV:
	# Deep punchy twin-pop exhaust crackle on gear upshift
	var sr: int = 16000
	var n: int = 3800
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng_s: int = 112233
	var lp: float = 0.0
	for i in range(n):
		var env1: float = exp(-float(i) / 340.0)
		var env2: float = exp(-maxf(0.0, float(i - 950)) / 320.0) if i >= 950 else 0.0
		var env: float = env1 + env2 * 0.72
		rng_s = (rng_s * 1664525 + 1013904223) & 0x7fffffff
		var wn: float = float(rng_s) * 9.3132257e-10 - 1.0
		lp = lerpf(lp, wn, 0.26)
		var thump: float = sin(float(i) * 0.036) * env * 0.75
		buf[i] = tanh((lp * 1.9 + thump) * env * 1.8) * 0.88
	return _make_wav(buf, sr, false)

static func _bake_bov_wav() -> AudioStreamWAV:
	var sr: int = 16000
	var n: int = 4200
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng_s: int = 778899
	var prev: float = 0.0
	for i in range(n):
		var env: float = exp(-float(i) / 1100.0)
		rng_s = (rng_s * 1664525 + 1013904223) & 0x7fffffff
		var wn: float = float(rng_s) * 9.3132257e-10 - 1.0
		var hp: float = wn - prev * 0.82
		prev = wn
		var flutter: float = 0.55 + 0.45 * sin(float(i) * 0.022)
		buf[i] = clampf(hp * flutter * env * 0.60, -0.85, 0.85)
	return _make_wav(buf, sr, false)

static func _bake_impact_wav() -> AudioStreamWAV:
	var sr: int = 16000
	var n: int = 4800
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng_s: int = 334455
	for i in range(n):
		var env: float = exp(-float(i) / 720.0)
		rng_s = (rng_s * 1664525 + 1013904223) & 0x7fffffff
		var wn: float = float(rng_s) * 9.3132257e-10 - 1.0
		var body: float = sin(float(i) * 0.030) * 0.78 + sin(float(i) * 0.095) * 0.25 + wn * 0.42
		buf[i] = tanh(body * env * 1.8) * 0.90
	return _make_wav(buf, sr, false)

func _play_one_shot(wav: AudioStreamWAV, vol_db: float = -4.0, pitch: float = 1.0) -> void:
	if _sfx_player and wav:
		_sfx_player.stream = wav
		_sfx_player.volume_db = vol_db
		_sfx_player.pitch_scale = pitch
		_sfx_player.play()

func trigger_backfire() -> void:
	_play_one_shot(_backfire_wav, -2.5, randf_range(0.86, 1.12))

func trigger_bov() -> void:
	_play_one_shot(_bov_wav, -8.5, randf_range(0.92, 1.10))

func trigger_fia_beep(_is_go: bool = false) -> void:
	pass # Solo sonidos reales del carro

func trigger_impact(intensity: float = 0.85) -> void:
	var v_db: float = lerpf(-12.0, -1.5, clampf(intensity, 0.15, 1.0))
	_play_one_shot(_impact_wav, v_db, randf_range(0.84, 1.06))

func trigger_thunder() -> void:
	pass # Solo sonidos reales del carro

func trigger_whoosh(intensity: float = 0.85) -> void:
	_play_one_shot(_bov_wav, lerpf(-14.0, -7.0, clampf(intensity, 0.25, 1.0)), 0.58)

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
	# Keep pitch in realistic deep automotive band (0.65..1.68) so it stays muscular and NEVER thin!
	var target_pitch: float = lerpf(0.66, 1.52, rpm) + spd * 0.14 + (0.14 if nitro_on else 0.0)
	var target_body_vol: float = lerpf(-5.5, 1.0, clampf(rpm * 0.65 + spd * 0.35, 0.0, 1.0)) + (1.5 if nitro_on else 0.0)
	# Layer 2 (throaty intake/exhaust bark) swells smoothly when revving above idle!
	var roar_t: float = clampf((rpm - 0.22) / 0.78, 0.0, 1.0)
	var target_roar_vol: float = lerpf(-22.0, 0.5, roar_t) + (2.0 if nitro_on else 0.0)

	_smooth_pitch = lerpf(_smooth_pitch, target_pitch, clampf(delta * 12.0, 0.0, 1.0))
	_smooth_vol = lerpf(_smooth_vol, target_body_vol, clampf(delta * 10.0, 0.0, 1.0))
	_smooth_roar_vol = lerpf(_smooth_roar_vol, target_roar_vol, clampf(delta * 11.0, 0.0, 1.0))

	pitch_scale = clampf(_smooth_pitch, 0.58, 1.95)
	volume_db = clampf(_smooth_vol, -24.0, 2.8)
	if _roar_player:
		_roar_player.pitch_scale = clampf(_smooth_pitch * 1.06, 0.62, 2.05)
		_roar_player.volume_db = clampf(_smooth_roar_vol, -30.0, 2.5)

	# Tire screech loop only while drifting
	if _screech_player:
		if drifting_on and spd > 0.14:
			if not _screech_player.playing:
				_screech_player.play()
			_smooth_screech = lerpf(_smooth_screech, -6.5, clampf(delta * 12.0, 0.0, 1.0))
			_screech_player.volume_db = _smooth_screech
			_screech_player.pitch_scale = lerpf(0.85, 1.22, spd)
		elif _screech_player.playing:
			_smooth_screech = move_toward(_smooth_screech, -42.0, delta * 75.0)
			_screech_player.volume_db = _smooth_screech
			if _smooth_screech <= -40.0:
				_screech_player.stop()
