extends AudioStreamPlayer
class_name PoliceSirenSynth
## Lightweight Authentic US Police Wail/Yelp Siren Synthesizer with Distance Proximity!

var siren_active: bool = false
var proximity: float = 0.0 # 0.0=far, 1.0=right behind player

var _playback: AudioStreamGeneratorPlayback = null
var _sample_rate: float = 11025.0
var _buf: PackedVector2Array = PackedVector2Array()
var _phase: float = 0.0
var _lfo: float = 0.0

func _ready() -> void:
	if OS.has_feature("web"):
		return
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = _sample_rate
	gen.buffer_length = 0.10
	stream = gen
	volume_db = -14.0
	play()
	_playback = get_stream_playback() as AudioStreamGeneratorPlayback

func _process(_delta: float) -> void:
	if not _playback:
		return
	var frames: int = _playback.get_frames_available()
	if frames <= 0:
		return
	if _buf.size() != frames:
		_buf.resize(frames)
	if not siren_active or proximity <= 0.02:
		_buf.fill(Vector2.ZERO)
		_playback.push_buffer(_buf)
		return

	var inv_sr: float = 1.0 / _sample_rate
	var lfo_inc: float = 1.85 * inv_sr
	var gain: float = clampf(proximity, 0.0, 1.0) * 0.28
	for i in range(frames):
		_lfo += lfo_inc
		var sweep: float = sin(_lfo * TAU) * 0.5 + 0.5
		var freq: float = lerpf(640.0, 1480.0, sweep)
		_phase += freq * inv_sr; if _phase >= 1.0: _phase -= 1.0
		var sig: float = (sin(_phase * TAU) * 0.72 + (2.0 * _phase - 1.0) * 0.28) * gain
		_buf[i] = Vector2(sig, sig)
	_playback.push_buffer(_buf)
