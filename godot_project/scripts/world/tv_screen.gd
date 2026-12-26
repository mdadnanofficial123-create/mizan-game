extends Node2D
## What is on television: news, football, the sea, and a cooking programme. Drawn in code at 320 x 180.

const NAMES := ["News", "Football", "The sea", "Cooking"]
const HEADLINES := "New footbridge opens over the river     Food bank thanks its volunteers     Clear skies for the weekend     Library stays open late     "

var channel := 0
var t := 0.0

func _process(delta: float) -> void:
	t += delta
	queue_redraw()

func _text(at: Vector2, text: String, size: int, color := Color.WHITE) -> void:
	draw_string(ThemeDB.fallback_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func _draw() -> void:
	match channel:
		0: _news()
		1: _football()
		2: _sea()
		3: _cooking()
	_text(Vector2(8, 16), NAMES[channel], 11, Color(1, 1, 1, 0.8))

func _person(at: Vector2, s: float, shirt: Color, head_cover: Color) -> void:
	draw_circle(at + Vector2(0, 46) * s, 34 * s, shirt)
	draw_rect(Rect2(at + Vector2(-34, 46) * s, Vector2(68, 60) * s), shirt)
	draw_circle(at + Vector2(0, -2) * s, 20 * s, head_cover)
	draw_circle(at, 15 * s, Color("c98a62"))
	for x: float in [-5.0, 5.0]:
		draw_circle(at + Vector2(x, -2) * s, 1.8 * s, Color("2b1d18"))
	draw_circle(at + Vector2(0, 7) * s, (1.0 + 2.0 * absf(sin(t * 9.0) * sin(t * 2.3))) * s, Color("7a2f34"))

func _news() -> void:
	draw_rect(Rect2(0, 0, 320, 180), Color("17324f"))
	for i in 7:
		draw_rect(Rect2(i * 52 - fmod(t * 6.0, 52.0), 24, 26, 90), Color("214a70"))
	draw_rect(Rect2(196, 34, 100, 62), Color("7fb2c9"))
	for i in 4:
		draw_rect(Rect2(200 + i * 24, 66 - i % 2 * 14, 18, 30 + i % 2 * 14), Color("37536b"))
	_person(Vector2(96, 76), 1.0, Color("7c2f3d"), Color("efe4d0"))
	draw_rect(Rect2(0, 132, 320, 20), Color("0f2236"))
	draw_rect(Rect2(0, 152, 320, 28), Color("c23b2e"))
	var x := 320.0 - fmod(t * 34.0, 900.0)
	_text(Vector2(x, 171), HEADLINES, 14)

func _football() -> void:
	for i in 8:
		draw_rect(Rect2(i * 40, 0, 40, 180), Color("3f8a45") if i % 2 == 0 else Color("479650"))
	draw_line(Vector2(160, 0), Vector2(160, 180), Color(1, 1, 1, 0.7), 1.5)
	draw_arc(Vector2(160, 90), 28, 0, TAU, 32, Color(1, 1, 1, 0.7), 1.5)
	for x: float in [0.0, 284.0]:
		draw_rect(Rect2(x, 50, 36, 80), Color(1, 1, 1, 0.7), false, 1.5)
	var ball := Vector2(160 + sin(t * 0.7) * 120, 90 + sin(t * 1.13) * 60)
	for i in 16:
		var home := Vector2(30 + (i % 8) * 37, 30 + (i * 53) % 125)
		var p := home.lerp(ball, 0.28 + 0.2 * sin(t * 0.5 + i))
		p += Vector2(sin(t * 1.4 + i * 2.0), cos(t * 1.1 + i)) * 6.0
		draw_circle(p + Vector2(1, 3), 4.0, Color(0, 0, 0, 0.25))
		draw_circle(p, 4.0, Color("e8e6df") if i < 8 else Color("c23b2e"))
	draw_circle(ball, 2.6, Color.WHITE)
	draw_rect(Rect2(108, 8, 104, 16), Color(0.08, 0.1, 0.14, 0.85))
	@warning_ignore("integer_division")
	_text(Vector2(114, 20), "NOR 1 - 1 RIV  %d'" % (int(t / 4.0) % 90 + 1), 11)

func _sea() -> void:
	draw_rect(Rect2(0, 0, 320, 100), Color("f0b27a"))
	draw_circle(Vector2(210, 82), 22, Color("fff0c4"))
	for i in 9:
		var y := 92.0 + i * 11.0
		var line := PackedVector2Array()
		for x in 33:
			line.append(Vector2(x * 10, y + sin(x * 0.5 + t * (1.0 + i * 0.1) + i) * (2.0 + i * 0.4)))
		line.append_array([Vector2(320, 180), Vector2(0, 180)])
		draw_colored_polygon(line, Color("2f7f97").lerp(Color("123f58"), i / 9.0))
	for i in 3:
		var b := Vector2(fmod(t * 18.0 + i * 110.0, 360.0) - 20.0, 36 + i * 13)
		var flap := sin(t * 7.0 + i) * 4.0
		draw_polyline(PackedVector2Array([b + Vector2(-8, -flap), b, b + Vector2(8, -flap)]), Color("3a2c2c"), 1.6)

func _cooking() -> void:
	draw_rect(Rect2(0, 0, 320, 180), Color("e9d3b0"))
	for i in 8:
		draw_rect(Rect2(i * 42, 20, 38, 30), Color("d8b98c"))
	_person(Vector2(90, 74), 0.95, Color("f3f1ea"), Color("3f6f5c"))
	draw_rect(Rect2(0, 128, 320, 52), Color("8a6748"))
	draw_rect(Rect2(178, 98, 74, 32), Color("4a5056"))
	draw_rect(Rect2(168, 94, 94, 6), Color("6d747a"))
	var stir := sin(t * 3.0) * 16.0
	draw_line(Vector2(215 + stir, 96), Vector2(226 + stir * 0.4, 52), Color("6f4d34"), 4.0)
	for i in 5:
		var up := fmod(t * 22.0 + i * 13.0, 60.0)
		draw_circle(Vector2(196 + i * 10 + sin(t + i) * 4.0, 90 - up), 5.0 + up * 0.08, Color(1, 1, 1, 0.35 * (1.0 - up / 60.0)))
	for i in 4:
		draw_circle(Vector2(30 + i * 17, 140), 7, Color("c23b2e") if i % 2 == 0 else Color("e0a030"))
