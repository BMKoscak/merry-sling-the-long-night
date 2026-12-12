extends OmniLight3D
## Organic firelight flicker.

var _base := 0.0
var _t := 0.0

func _ready() -> void:
	_base = light_energy
	_t = randf() * 100.0

func _process(dt: float) -> void:
	_t += dt
	light_energy = _base * (0.82 + 0.12 * sin(_t * 9.0) + 0.08 * sin(_t * 23.0 + 1.3) + 0.05 * sin(_t * 41.0))
