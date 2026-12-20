extends AudioStreamPlayer
class_name DynamicMusicSynth
## Lightweight Procedural Need-for-Speed / Synthwave Dynamic Soundtrack:
##   - Driving 128 BPM bassline + neon synth arpeggio + punchy kick
##   - Dynamically intensifies during Nitro, Police Pursuit, or Final Lap!
##   - Toggle Mute anytime with [V].

var intensity: float = 0.0 # 0.0=cruise, 1.0=pursuit/nitro/final lap
var music_enabled: bool = false
var racing_active: bool = false

var _playback: AudioStreamGeneratorPlayback = null
var _sample_rate: float = 11025.0
var _buf: PackedVector2Array = PackedVector2Array()
var _t: float = 0.0
var _bass_phase: float = 0.0
var _arp_phase: float = 0.0
var _kick_env: float = 0.0
var _last_step: int = -1

const BASS_NOTES: Array[float] = [55.0, 55.0, 65.41, 73.42, 55.0, 55.0, 82.41, 73.42] # A1, C2, D2, E2
const ARP_NOTES: Array[float]  = [220.0, 261.63, 329.63, 440.0, 329.63, 261.63, 293.66, 392.0]

func _ready() -> void:
	if OS.has_feature("web"):
		return
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = _sample_rate
	gen.buffer_length = 0.12
	stream = gen
	volume_db = -15.0
	play()
	_playback = get_stream_playback() as AudioStreamGeneratorPlayback

func _process(_delta: float) -> void:
	if not _playback:
		return
	var frames: int = mini(_playback.get_frames_available(), 384)
	if frames <= 0:
		return
	if _buf.size() != frames:
		_buf.resize(frames)
	if not music_enabled or not racing_active:
		_buf.fill(Vector2.ZERO)
		_playback.push_buffer(_buf)
		return

	var inv_sr: float = 1.0 / _sample_rate
	var inv_step: float = 1.0 / 0.1171875 # 128 BPM 16th-note
	var inten: float = clampf(intensity, 0.0, 1.0)
	var arp_mult: float = 1.0 if inten < 0.6 else 1.5
	var arp_amp: float = 0.06 + inten * 0.09

	for i in range(frames):
		_t += inv_sr
		var step_i: int = int(_t * inv_step)
		if step_i != _last_step:
			_last_step = step_i
			if step_i % 4 == 0:
				_kick_env = 1.0

		var b_freq: float = BASS_NOTES[(step_i >> 2) % 8]
		var a_freq: float = ARP_NOTES[step_i & 7] * arp_mult

		_bass_phase += b_freq * inv_sr; if _bass_phase >= 1.0: _bass_phase -= 1.0
		_arp_phase += a_freq * inv_sr; if _arp_phase >= 1.0: _arp_phase -= 1.0

		var bass: float = ((2.0 * _bass_phase - 1.0) * 0.55 + sin(_bass_phase * TAU) * 0.45) * 0.24
		var arp: float = (1.0 if _arp_phase < 0.35 else -1.0) * arp_amp
		var kick: float = sin(_kick_env * 18.0) * _kick_env * 0.34
		_kick_env *= 0.9964

		var s: float = clampf(bass + arp + kick, -0.85, 0.85)
		_buf[i] = Vector2(s, s)
	_playback.push_buffer(_buf)
