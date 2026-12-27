extends Control
## The five prayers as one line of five parts, with their names. Shape and colour both carry the meaning:
## thin = still to come, thick with a mark above = now, full = prayed, broken = missed.

const Style := preload("res://scripts/ui/style.gd")
const PART := 35.0
const STEP := 38.5

func _ready() -> void:
	custom_minimum_size = Vector2(STEP * 5.0, 24)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	var font := get_theme_default_font()
	var now := PrayerClock.current()
	for i in PrayerClock.PRAYERS.size():
		var p: Dictionary = PrayerClock.PRAYERS[i]
		var x := 1.0 + i * STEP
		var tone := Color(Style.CREAM, 0.72)
		draw_rect(Rect2(x - 1, 3, PART + 2, 6), Color(0, 0, 0, 0.35))
		if GameState.prayed.has(p["id"]):
			tone = Style.TILE
			draw_rect(Rect2(x, 4, PART, 4), tone)
		elif not now.is_empty() and now["id"] == p["id"]:
			tone = Style.BRASS
			draw_rect(Rect2(x, 4, PART, 4), tone)
			draw_colored_polygon(PackedVector2Array([Vector2(x + PART / 2.0 - 4, -3), Vector2(x + PART / 2.0 + 4, -3), Vector2(x + PART / 2.0, 2)]), tone)
		elif PrayerClock.hour >= p["end"]:
			tone = Style.ROSE
			for part: float in [0.0, 0.6]:
				draw_rect(Rect2(x + PART * part, 4, PART * 0.4, 4), tone)
		else:
			draw_rect(Rect2(x, 5, PART, 2), Color(Style.CREAM, 0.6))
		var at := Vector2(x + (PART - font.get_string_size(p["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x) / 2.0, 21)
		draw_string_outline(font, at, p["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, 4, Color(Style.INK, 0.8))
		draw_string(font, at, p["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, tone)
