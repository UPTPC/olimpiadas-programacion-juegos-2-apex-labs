extends AudioStreamPlayer
class_name EngineAudioSynth
## Multi-Layer Procedural Motorsport Audio Synthesizer:
##   - V10 / V12 harmonic engine roar tracking RPM & gear pitch
##   - Turbocharger whine on NITRO boost
##   - Realistic tire screech during high-speed drifting
##   - High-speed wind rush (>180 km/h)
##   - Exhaust backfire crackle / pop on gear shifts

var rpm_ratio: float = 0.12
var speed_ratio: float = 0.0
var engine_type: int = 0 # 0=V10 GT3, 1=V12 High-Rev Exotic, 2=V8 Deep Muscle/Drift
var nitro_on: bool = false
var drifting_on: bool = false
var active_engine: bool = false

var _playback: AudioStreamGeneratorPlayback = null
var _phase1: float = 0.0
var _phase2: float = 0.0
var _phase3: float = 0.0
var _phase_turbo: float = 0.0
var _phase_screech: float = 0.0
var _backfire_env: float = 0.0
var _impact_env: float = 0.0
var _impact_phase: float = 0.0
var _impact_metal_phase: float = 0.0
var _bov_env: float = 0.0
var _bov_flutter_phase: float = 0.0
var _bov_hp_prev: float = 0.0
var _beep_env: float = 0.0
var _beep_freq: float = 440.0
var _beep_phase: float = 0.0
var _thunder_env: float = 0.0
var _thunder_lp: float = 0.0
var _thunder_phase: float = 0.0
var _whoosh_env: float = 0.0
var _whoosh_lp: float = 0.0
var _whoosh_phase: float = 0.0
var _wind_lp: float = 0.0
var _sample_rate: float = 22050.0

func _ready() -> void:
	if OS.has_feature("web"):
		return
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = _sample_rate
	gen.buffer_length = 0.10
	stream = gen
	volume_db = -12.0
	play()
	_playback = get_stream_playback() as AudioStreamGeneratorPlayback

func trigger_backfire() -> void:
	_backfire_env = 1.0

func trigger_bov() -> void:
	_bov_env = 1.0
	_bov_flutter_phase = 0.0

func trigger_fia_beep(is_go: bool = false) -> void:
	_beep_freq = 880.0 if is_go else 440.0
	_beep_env = 1.0 if is_go else 0.78
	_beep_phase = 0.0

func trigger_impact(intensity: float = 0.85) -> void:
	_impact_env = clampf(maxf(_impact_env, intensity), 0.15, 1.0)

func trigger_thunder() -> void:
	_thunder_env = 1.0

func trigger_whoosh(intensity: float = 0.85) -> void:
	_whoosh_env = clampf(maxf(_whoosh_env, intensity), 0.25, 1.0)
	_whoosh_phase = 0.0

func _process(_delta: float) -> void:
	if not _playback:
		return
	var frames: int = _playback.get_frames_available()
	if frames <= 0:
		return

	var rpm: float = clampf(rpm_ratio, 0.0, 1.0)
	var spd: float = clampf(speed_ratio, 0.0, 1.0)
	# Unique Acoustic Engine Signatures per Supercar (V10 GT3 / V12 High-Rev / V8 Deep Muscle)
	var base_freq: float = lerpf(58.0, 240.0, rpm) if engine_type == 0 else (lerpf(74.0, 310.0, rpm) if engine_type == 1 else lerpf(42.0, 175.0, rpm))
	var h2_mult: float = 1.5 if engine_type == 0 else (2.0 if engine_type == 1 else 1.25)
	var h3_mult: float = 2.5 if engine_type == 0 else (3.0 if engine_type == 1 else 2.0)
	var turbo_freq: float = lerpf(540.0, 1320.0, rpm)
	var screech_freq: float = lerpf(920.0, 1340.0, spd)
	if not active_engine:
		for _i in range(frames):
			var bp: float = 0.0
			if _beep_env > 0.005:
				_beep_phase = fmod(_beep_phase + _beep_freq / _sample_rate, 1.0)
				bp = sin(_beep_phase * TAU) * _beep_env * 0.42
				_beep_env *= 0.99945 if _beep_freq > 600.0 else 0.9989
			_playback.push_frame(Vector2(bp, bp))
		return
	var eng_gain: float = 0.28 * (1.25 if nitro_on else 1.0)
	var wind_gain: float = maxf(0.0, spd - 0.45) * 0.28

	for _i in range(frames):
		_phase1 = fmod(_phase1 + base_freq / _sample_rate, 1.0)
		_phase2 = fmod(_phase2 + (base_freq * h2_mult) / _sample_rate, 1.0)
		_phase3 = fmod(_phase3 + (base_freq * h3_mult) / _sample_rate, 1.0)
		_phase_turbo = fmod(_phase_turbo + turbo_freq / _sample_rate, 1.0)
		_phase_screech = fmod(_phase_screech + screech_freq / _sample_rate, 1.0)

		# Rich V10/V12 engine harmonics
		var s1: float = sin(_phase1 * TAU) * 0.50 + (2.0 * _phase1 - 1.0) * 0.28
		var s2: float = sin(_phase2 * TAU) * 0.34
		var s3: float = sin(_phase3 * TAU) * 0.16 * rpm
		var s_turbo: float = sin(_phase_turbo * TAU) * (0.20 if nitro_on else 0.025)

		# Tire drift screech (modulated narrow-band squeal)
		var screech: float = 0.0
		if drifting_on:
			var n_jit: float = randf_range(-0.25, 0.25)
			screech = (sin(_phase_screech * TAU) * 0.65 + n_jit * 0.35) * 0.16

		# Filtered aerodynamic wind rush at high speed
		var rnd: float = randf_range(-1.0, 1.0)
		_wind_lp = lerpf(_wind_lp, rnd, 0.12)
		var wind: float = _wind_lp * wind_gain

		# Exhaust backfire pop on upshift
		var pop: float = 0.0
		if _backfire_env > 0.005:
			pop = rnd * _backfire_env * 0.48
			_backfire_env *= 0.9965

		# Turbo Blow-Off Valve (BOV) air flutter ("psshhh / stu-tu-tu") on upshift / lift-off!
		var bov: float = 0.0
		if _bov_env > 0.004:
			_bov_flutter_phase = fmod(_bov_flutter_phase + 28.0 / _sample_rate, 1.0)
			var hp_air: float = rnd - _bov_hp_prev * 0.82
			_bov_hp_prev = rnd
			var flutter: float = 0.55 + 0.45 * sin(_bov_flutter_phase * TAU)
			bov = hp_air * flutter * _bov_env * 0.30
			_bov_env *= 0.99925

		# Official FIA Start Lights Beep (440 Hz red / 880 Hz GO!)
		var beep: float = 0.0
		if _beep_env > 0.005:
			_beep_phase = fmod(_beep_phase + _beep_freq / _sample_rate, 1.0)
			beep = sin(_beep_phase * TAU) * _beep_env * 0.42
			_beep_env *= 0.99945 if _beep_freq > 600.0 else 0.9989

		# Metallic collision crunch + low-end chassis thud
		var crash: float = 0.0
		if _impact_env > 0.005:
			_impact_phase = fmod(_impact_phase + 74.0 / _sample_rate, 1.0)
			_impact_metal_phase = fmod(_impact_metal_phase + 318.0 / _sample_rate, 1.0)
			var thud: float = sin(_impact_phase * TAU) * 0.50
			var metal: float = sin(_impact_metal_phase * TAU) * 0.22
			var scrape: float = rnd * 0.38
			crash = (thud + metal + scrape) * _impact_env * 0.68
			_impact_env *= 0.9991

		# Deep procedural rolling storm thunder rumble
		var thunder: float = 0.0
		if _thunder_env > 0.004:
			_thunder_phase = fmod(_thunder_phase + 44.0 / _sample_rate, 1.0)
			_thunder_lp = lerpf(_thunder_lp, rnd, 0.035)
			thunder = (_thunder_lp * 1.45 + sin(_thunder_phase * TAU) * 0.35) * _thunder_env * 0.58
			_thunder_env *= 0.99993

		# Aerodynamic Doppler "whoosh" sweep when passing rivals or traffic at high speed!
		var whoosh: float = 0.0
		if _whoosh_env > 0.005:
			var w_freq: float = lerpf(62.0, 210.0, _whoosh_env)
			_whoosh_phase = fmod(_whoosh_phase + w_freq / _sample_rate, 1.0)
			_whoosh_lp = lerpf(_whoosh_lp, rnd, 0.08 + _whoosh_env * 0.14)
			var bell: float = sin(_whoosh_env * PI)
			whoosh = (_whoosh_lp * 0.75 + sin(_whoosh_phase * TAU) * 0.25) * bell * 0.44
			_whoosh_env *= 0.9994

		var sample: float = clampf((s1 + s2 + s3 + s_turbo) * eng_gain + screech + wind + pop + bov + beep + crash + thunder + whoosh, -0.94, 0.94)
		_playback.push_frame(Vector2(sample, sample))
