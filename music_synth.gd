extends AudioStreamPlayer
class_name DynamicMusicSynth
## Epic Orchestral Menu & Garage Soundtrack (CC0 Public Domain — "A Legend Will Rise"):
##   - Starts immediately at full, crisp volume on Login & Garage showroom screens
##   - Smoothly fades out when the race begins so ONLY the real car engine plays on track
##   - Native OGG Vorbis stream -> 0% GDScript DSP CPU!

const MENU_MUSIC_PATH: String = "res://audio/epic_menu_music.ogg"

var intensity: float = 0.0
var music_enabled: bool = true
var racing_active: bool = false
var _cur_vol_db: float = -2.0

func _ready() -> void:
	bus = "Master"
	stream = ResourceLoader.load(MENU_MUSIC_PATH, "", ResourceLoader.CACHE_MODE_REPLACE) as AudioStreamOggVorbis
	volume_db = -2.0
	if music_enabled and not racing_active and stream:
		play()

func _process(delta: float) -> void:
	var should_play: bool = music_enabled and (not racing_active) and (stream != null)
	if should_play:
		if not playing:
			play()
		_cur_vol_db = lerpf(_cur_vol_db, -0.5, clampf(delta * 5.0, 0.0, 1.0))
		volume_db = _cur_vol_db
	else:
		if playing:
			_cur_vol_db = move_toward(_cur_vol_db, -42.0, delta * 36.0)
			volume_db = _cur_vol_db
			if _cur_vol_db <= -40.0:
				stop()
