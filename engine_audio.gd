extends AudioStreamPlayer
class_name EngineAudioSynth
## Realistic Zero-Lag Supercar Audio Engine (Works on Desktop + Web + Mobile!):
##   - Pre-baked 16-bit PCM multi-cylinder V10/V12/V8 combustion & exhaust roar (tanh saturation)
##   - Native AudioServer pitch_scale & volume_db tracking RPM/Nitro (0% per-frame GDScript DSP!)
##   - Realistic exhaust backfire crackle, turbo blow-off, tire screech, and impact thud!

var rpm_ratio: float = 0.12
var speed_ratio: float = 0.0
var engine_type: int = 0 # 0=V10 GT3, 1=V12 High-Rev Exotic, 2=V8 Deep Muscle/Drift
var nitro_on: bool = false
var drifting_on: bool = false
var active_engine: bool = false

var _sfx_player: AudioStreamPlayer = null
var _screech_player: AudioStreamPlayer = null
var _eng_streams: Array[AudioStreamWAV] = []
var _backfire_wav: AudioStreamWAV = null
var _bov_wav: AudioStreamWAV = null
var _impact_wav: AudioStreamWAV = null
var _beep_lo_wav: AudioStreamWAV = null
var _beep_hi_wav: AudioStreamWAV = null
var _cur_eng_type: int = -1
var _smooth_pitch: float = 0.72
var _smooth_vol: float = -24.0
var _smooth_screech: float = -40.0

func _ready() -> void:
	# Bake realistic looping combustion waveforms once (~3 ms total) -> zero CPU cost per frame!
	_eng_streams = [
		_bake_engine_loop(0), # V10 GT3
		_bake_engine_loop(1), # V12 Exotic
		_bake_engine_loop(2), # V8 Deep Muscle
	]
	_backfire_wav = _bake_backfire_wav()
	_bov_wav = _bake_bov_wav()
	_impact_wav = _bake_impact_wav()
	_beep_lo_wav = _bake_beep_wav(440.0, 0.14)
	_beep_hi_wav = _bake_beep_wav(880.0, 0.24)

	bus = "Master"
	stream = _eng_streams[0]
	_cur_eng_type = 0
	volume_db = -18.0
	pitch_scale = 0.78

	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.bus = "Master"
	_sfx_player.volume_db = 0.0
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

static func _bake_engine_loop(e_type: int) -> AudioStreamWAV:
	# Seamless multi-cycle combustion waveform tuned with punchy 240-900 Hz exhaust bark (loud & clear on phone speakers!)
	var sr: int = 22050
	var base_hz: float = 82.0 if e_type == 0 else (96.0 if e_type == 1 else 68.0)
	var cycles: int = 28
	var n: int = int(round(float(cycles) * float(sr) / base_hz))
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng_s: int = 9876543 + e_type * 1337
	var lp_noise: float = 0.0
	for i in range(n):
		var t: float = float(i) / float(n) # 0..1 exact integer cycles -> click-free loop!
		var p: float = t * float(cycles) * TAU
		# Firing-order cylinder harmonics (deep rumble + aggressive mid-range GT3/F1 exhaust bark)
		var sub: float = sin(p * 0.5) * (0.36 if e_type == 2 else 0.24)
		var f1: float = sin(p) * 0.50
		var f15: float = sin(p * 1.5 + 0.4) * (0.42 if e_type == 0 else 0.28)
		var f2: float = sin(p * 2.0 + 0.9) * 0.48
		var f3: float = sin(p * 3.0 + 1.4) * (0.46 if e_type == 1 else 0.36)
		var f4: float = sin(p * 4.0 + 0.2) * 0.34
		var f5: float = sin(p * 5.0 + 1.8) * (0.32 if e_type == 0 else 0.22)
		var f6: float = sin(p * 6.0 + 0.7) * (0.28 if e_type == 1 else 0.18)
		var f7: float = sin(p * 7.0 + 2.1) * 0.18
		var f8: float = sin(p * 8.0 + 0.5) * 0.14
		# Filtered intake/exhaust combustion rasp
		rng_s = (rng_s * 1664525 + 1013904223) & 0x7fffffff
		var w_n: float = float(rng_s) * 9.3132257e-10 - 1.0
		lp_noise = lerpf(lp_noise, w_n, 0.32)
		var raw: float = sub + f1 + f15 + f2 + f3 + f4 + f5 + f6 + f7 + f8 + lp_noise * 0.34
		# Exhaust manifold soft-clipping saturation (real throaty roar, audible even on small phone speakers!)
		buf[i] = tanh(raw * 1.85) * 0.88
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
		var s: float = (sin(t * 420.0 * TAU * mod) * 0.42 + sin(t * 610.0 * TAU) * 0.24 + lp * 0.48)
		buf[i] = clampf(s * 0.45, -0.85, 0.85)
	return _make_wav(buf, sr, true)

static func _bake_backfire_wav() -> AudioStreamWAV:
	var sr: int = 16000
	var n: int = 3200
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng_s: int = 112233
	var lp: float = 0.0
	for i in range(n):
		var env: float = exp(-float(i) / 420.0)
		rng_s = (rng_s * 1664525 + 1013904223) & 0x7fffffff
		var wn: float = float(rng_s) * 9.3132257e-10 - 1.0
		lp = lerpf(lp, wn, 0.32)
		var thump: float = sin(float(i) * 0.045) * exp(-float(i) / 260.0) * 0.65
		buf[i] = tanh((lp * 1.8 + thump) * env * 1.9) * 0.85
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
		buf[i] = clampf(hp * flutter * env * 0.65, -0.85, 0.85)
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
		var body: float = sin(float(i) * 0.032) * 0.72 + sin(float(i) * 0.11) * 0.25 + wn * 0.45
		buf[i] = tanh(body * env * 1.8) * 0.90
	return _make_wav(buf, sr, false)

static func _bake_beep_wav(freq: float, dur: float) -> AudioStreamWAV:
	var sr: int = 16000
	var n: int = int(dur * float(sr))
	var buf := PackedFloat32Array()
	buf.resize(n)
	for i in range(n):
		var t: float = float(i) / float(sr)
		var env: float = minf(1.0, float(i) / 80.0) * minf(1.0, float(n - i) / 240.0)
		buf[i] = sin(t * freq * TAU) * env * 0.35
	return _make_wav(buf, sr, false)

func _play_one_shot(wav: AudioStreamWAV, vol_db: float = -6.0, pitch: float = 1.0) -> void:
	if _sfx_player and wav:
		_sfx_player.stream = wav
		_sfx_player.volume_db = vol_db
		_sfx_player.pitch_scale = pitch
		_sfx_player.play()

func trigger_backfire() -> void:
	_play_one_shot(_backfire_wav, -5.0, randf_range(0.88, 1.15))

func trigger_bov() -> void:
	_play_one_shot(_bov_wav, -10.0, randf_range(0.92, 1.12))

func trigger_fia_beep(_is_go: bool = false) -> void:
	pass # Solo sonidos reales del carro

func trigger_impact(intensity: float = 0.85) -> void:
	var v_db: float = lerpf(-14.0, -3.0, clampf(intensity, 0.15, 1.0))
	_play_one_shot(_impact_wav, v_db, randf_range(0.85, 1.08))

func trigger_thunder() -> void:
	pass # Solo sonidos reales del carro

func trigger_whoosh(intensity: float = 0.85) -> void:
	_play_one_shot(_bov_wav, lerpf(-16.0, -9.0, clampf(intensity, 0.25, 1.0)), 0.65)

func _process(delta: float) -> void:
	var et: int = clampi(engine_type, 0, _eng_streams.size() - 1)
	if et != _cur_eng_type and not _eng_streams.is_empty():
		_cur_eng_type = et
		var was_playing: bool = playing
		stream = _eng_streams[et]
		if was_playing:
			play()

	if not active_engine:
		if playing:
			_smooth_vol = move_toward(_smooth_vol, -42.0, delta * 60.0)
			volume_db = _smooth_vol
			if _smooth_vol <= -40.0:
				stop()
		if _screech_player and _screech_player.playing:
			_screech_player.stop()
		return

	if not playing:
		play()

	var rpm: float = clampf(rpm_ratio, 0.0, 1.0)
	var spd: float = clampf(speed_ratio, 0.0, 1.0)
	# Smooth realistic supercar pitch & exhaust roar curve across gears + Nitro overdrive (loud & clear on mobile!)
	var target_pitch: float = lerpf(0.76, 2.25, rpm) + spd * 0.26 + (0.22 if nitro_on else 0.0)
	var target_vol: float = lerpf(-6.5, 0.8, clampf(rpm * 0.75 + spd * 0.35, 0.0, 1.0)) + (1.8 if nitro_on else 0.0)
	_smooth_pitch = lerpf(_smooth_pitch, target_pitch, clampf(delta * 14.0, 0.0, 1.0))
	_smooth_vol = lerpf(_smooth_vol, target_vol, clampf(delta * 12.0, 0.0, 1.0))
	pitch_scale = clampf(_smooth_pitch, 0.60, 2.85)
	volume_db = clampf(_smooth_vol, -24.0, 2.8)

	# Tire screech loop only while drifting
	if _screech_player:
		if drifting_on and spd > 0.14:
			if not _screech_player.playing:
				_screech_player.play()
			_smooth_screech = lerpf(_smooth_screech, -6.0, clampf(delta * 12.0, 0.0, 1.0))
			_screech_player.volume_db = _smooth_screech
			_screech_player.pitch_scale = lerpf(0.85, 1.25, spd)
		elif _screech_player.playing:
			_smooth_screech = move_toward(_smooth_screech, -42.0, delta * 75.0)
			_screech_player.volume_db = _smooth_screech
			if _smooth_screech <= -40.0:
				_screech_player.stop()
