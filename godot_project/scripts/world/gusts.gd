extends CPUParticles3D
## Smoke from a damaged engine never comes evenly: it comes in gusts, and with more damage the pauses go. While the vehicle drives,
## the smoke is drawn out behind it.

const Smoke := preload("res://scripts/world/smoke.gd")

var much := 1.0  # From 0 to 1: how bad the damage is.
var steady := false  # It burns: no pauses.
var time := randf() * 50.0
var was := Vector3.INF
var v := Vector3.ZERO

func _process(delta: float) -> void:
	time += delta
	var here := global_position
	if was != Vector3.INF and delta > 0.0:
		v = v.lerp(((here - was) / delta).limit_length(45.0), minf(1.0, delta * 8.0))
	was = here
	Smoke.trails(self, v)
	if steady:
		return
	var gust := 0.5 + 0.3 * sin(time * 1.9) + 0.2 * sin(time * 4.7 + 1.3) + 0.15 * sin(time * 0.6)
	emitting = gust + much > 0.62
	color.a = clampf(0.35 + 0.65 * much, 0.0, 1.0) * lerpf(clampf(0.35 + gust, 0.3, 1.0), 1.0, much * 0.7)
