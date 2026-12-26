extends Control
## The five prayers as small marks. Shape and colour both carry the meaning:
## ring = still to come, large dot = now, filled dot = prayed, cross = missed.

const Style := preload("res://scripts/ui/style.gd")

func _ready() -> void:
	custom_minimum_size = Vector2(90, 14)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	var now := PrayerClock.current()
	for i in PrayerClock.PRAYERS.size():
		var p: Dictionary = PrayerClock.PRAYERS[i]
		var at := Vector2(7 + i * 18, 7)
		if GameState.prayed.has(p["id"]):
			draw_circle(at, 4.2, Style.TILE, true, -1.0, true)
		elif not now.is_empty() and now["id"] == p["id"]:
			draw_circle(at, 5.6, Style.BRASS, true, -1.0, true)
		elif PrayerClock.hour >= p["end"]:
			for s: float in [-1.0, 1.0]:
				draw_line(at + Vector2(-3.2, -3.2 * s), at + Vector2(3.2, 3.2 * s), Style.ROSE, 1.8, true)
		else:
			draw_arc(at, 3.8, 0, TAU, 20, Color(Style.CREAM, 0.7), 1.3, true)
