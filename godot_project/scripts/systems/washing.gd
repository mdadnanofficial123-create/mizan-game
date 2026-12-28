extends Node
## Washing on the lines is taken in when it rains and hangs there again when everything is dry. Nobody sees it pop: it happens while
## the player looks elsewhere, from afar piece by piece, and right before his eyes not at all until he turns away.

const NEAR := 28.0  # Closer than this one would see that nobody touches it.
const FAR := 97.0  # From here on it is not drawn.

var game: Node3D
var lines := []
var tick := 0.0

func _physics_process(delta: float) -> void:
	tick -= delta
	if tick > 0.0 or game.crowd == null or game.weather == null:
		return
	tick = 1.0
	if lines.is_empty():
		lines = get_tree().get_nodes_in_group("washing")
	var wet: bool = game.weather.raining() or game.nature.rain > 0.1
	var dry: bool = not wet and game.nature.wet < 0.25 and PrayerClock.hour > 6.5 and PrayerClock.hour < 19.0
	if not wet and not dry:
		return  # It hangs, or lies in the basket, as it did.
	var eye := get_viewport().get_camera_3d()
	if eye == null:
		return
	for l: Node3D in lines:
		if l.out == dry:
			continue
		var far := l.global_position.distance_to(eye.global_position)
		var seen: bool = far < FAR and game.crowd.watched(l.global_position)
		if not seen or far > NEAR:
			l.set_out(dry, seen)
