extends AudioStreamPlayer
class_name DynamicMusicSynth
## Desactivado por solicitud: solo sonidos reales del carro activos (0% CPU).

var intensity: float = 0.0
var music_enabled: bool = false
var racing_active: bool = false

func _ready() -> void:
	set_process(false)
