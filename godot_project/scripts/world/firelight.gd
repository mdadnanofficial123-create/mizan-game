extends OmniLight3D
## Light of a fire: it never stands still.

var bright := 1.5
var t := randf() * 100.0

func _process(delta: float) -> void:
	t += delta
	light_energy = bright * (0.82 + 0.12 * sin(t * 11.0) + 0.09 * sin(t * 17.3 + 1.0) + 0.07 * sin(t * 29.0))
