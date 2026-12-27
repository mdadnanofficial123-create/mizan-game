extends CPUParticles3D
## Smoke from a damaged engine never comes evenly: it comes in gusts, and with more damage the pauses go.

var much := 1.0  # From 0 to 1: how bad the damage is.
var time := randf() * 50.0

func _process(delta: float) -> void:
	time += delta
	var gust := 0.5 + 0.3 * sin(time * 1.9) + 0.2 * sin(time * 4.7 + 1.3) + 0.15 * sin(time * 0.6)
	emitting = gust + much > 0.62
	color.a = clampf(0.35 + 0.65 * much, 0.0, 1.0) * lerpf(clampf(0.35 + gust, 0.3, 1.0), 1.0, much * 0.7)
