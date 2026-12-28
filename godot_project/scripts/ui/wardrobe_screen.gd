extends "res://scripts/ui/shelf_screen.gd"
## The wardrobe. The person turns to the room and wears at once what is looked at (clothes.gd); here are the outfits on their hangers, colours for
## the main piece, and the cap or scarf. Rows: {text, note, part: "outfit" | "dye" | "head", colors: [main, second, head], cut, worn}

signal looked(i: int)

const TITLES := {"outfit": "Outfits", "dye": "Colour", "head": "On the head"}

func _init() -> void:
	wide = 430.0
	high = 690.0

func fill(from: Control, heading: String, _about: String, list: Array, layout: String) -> Control:
	sheet = from
	_clear(heading, "")
	var v := _scroll()
	var at := int(layout) if layout != "" else 0
	var first: Control
	var boxes := {}
	for i in list.size():
		var r: Dictionary = list[i]
		var part: String = r["part"]
		if not boxes.has(part):
			v.add_child(_ink(TITLES[part], 12, Style.SOFT))
			var f := HFlowContainer.new()
			f.add_theme_constant_override("h_separation", 8)
			f.add_theme_constant_override("v_separation", 8)
			v.add_child(f)
			boxes[part] = f
		var b := _swatch(r, i) if part == "dye" else (_hanger(r, i) if part == "outfit" else _tile(r, i, Vector2(182, 40), func(on: Button, lit: bool) -> void:
			_edge(on, Rect2(Vector2.ZERO, on.size), lit)
			on.draw_string(get_theme_default_font(), Vector2(14, 25), str(r["text"]), HORIZONTAL_ALIGNMENT_LEFT, 160, 14, Style.CREAM)))
		boxes[part].add_child(b)
		if first == null or i == at:
			first = b
	_foot("Enter puts it on, Esc is done. A and D or the mouse turn you round.")
	return first

func _looked_at(_r: Dictionary, i: int) -> void:
	looked.emit(i)

func _swatch(r: Dictionary, i: int) -> Button:
	return _tile(r, i, Vector2(44, 44), func(on: Button, lit: bool) -> void:
		on.draw_circle(on.size / 2.0, 20.0 if lit else 17.0, Style.BRASS if lit or r.get("worn", false) else Color(1, 1, 1, 0.18), true, -1.0, true)
		on.draw_circle(on.size / 2.0, 16.0, Color(str(r["colors"][0])), true, -1.0, true))

func _hanger(r: Dictionary, i: int) -> Button:
	return _tile(r, i, Vector2(182, 140), func(on: Button, lit: bool) -> void:
		_edge(on, Rect2(Vector2.ZERO, on.size), lit, r.get("worn", false))
		_clothes(on, Vector2(on.size.x / 2.0, 14), r)
		on.draw_string(get_theme_default_font(), Vector2(6, on.size.y - 10), str(r["text"]), HORIZONTAL_ALIGNMENT_CENTER, on.size.x - 12, 13, Style.CREAM)
		if r.get("worn", false):
			on.draw_string(get_theme_default_font(), Vector2(10, 20), "On", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, GOOD))

## The piece on its hanger, in its own colours and its own cut: "long" to the ankles, or a "top" with trousers beside it.
func _clothes(on: Control, c: Vector2, r: Dictionary) -> void:
	var a := Color(str(r["colors"][0]))
	var b := Color(str(r["colors"][1]))
	on.draw_arc(c + Vector2(0, 4), 4.0, -PI, PI * 0.5, 12, Style.BRASS, 1.6, true)
	on.draw_polyline(PackedVector2Array([c + Vector2(-26, 20), c + Vector2(0, 9), c + Vector2(26, 20)]), Style.BRASS, 2.0, true)
	var long: bool = r["cut"] == "long"
	var low := 104.0 if long else 68.0
	if not long:  # Trousers over the bar, a little to the side.
		on.draw_colored_polygon(PackedVector2Array([c + Vector2(-13, 60), c + Vector2(13, 60), c + Vector2(15, 104), c + Vector2(3, 104), c + Vector2(0, 74), c + Vector2(-3, 104), c + Vector2(-15, 104)]), b)
	for side: float in [-1.0, 1.0]:  # Sleeves.
		on.draw_colored_polygon(PackedVector2Array([c + Vector2(side * 14, 15), c + Vector2(side * 27, 21), c + Vector2(side * 36, 62), c + Vector2(side * 27, 65), c + Vector2(side * 18, 38)]), a.darkened(0.14))
	var hem := 27.0 if long else 20.0
	on.draw_colored_polygon(PackedVector2Array([c + Vector2(-15, 14), c + Vector2(-6, 12), c + Vector2(0, 18), c + Vector2(6, 12), c + Vector2(15, 14), c + Vector2(20, 40), c + Vector2(hem, low), c + Vector2(-hem, low), c + Vector2(-20, 40)]), a)
	for x: float in [-8.0, 9.0]:  # Two folds.
		on.draw_line(c + Vector2(x * 0.7, 46), c + Vector2(x * 1.4, low - 3), a.darkened(0.18), 1.5, true)
	on.draw_line(c + Vector2(0, 19), c + Vector2(0, 44), a.lightened(0.22), 1.2, true)
	if str(r["colors"][2]) != "":
		var h := Color(str(r["colors"][2]))
		on.draw_colored_polygon(PackedVector2Array([c + Vector2(46, 22), c + Vector2(50, 12), c + Vector2(70, 12), c + Vector2(74, 22)]), h)
		on.draw_line(c + Vector2(46, 22), c + Vector2(74, 22), h.darkened(0.2), 2.0, true)
