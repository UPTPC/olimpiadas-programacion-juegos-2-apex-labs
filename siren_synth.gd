extends AudioStreamPlayer
class_name PoliceSirenSynth
## Desactivado por solicitud: solo sonidos reales del carro activos (0% CPU).

var siren_active: bool = false
var proximity: float = 0.0

func _ready() -> void:
	set_process(false)
