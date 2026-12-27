extends Control
## The island on paper, north up. M opens and closes it, the wheel comes closer, dragging moves it, a click sets your mark.
## Without the open city (the story of the neighbourhood) it shows only the streets round your home, and does not move.

const Style := preload("res://scripts/ui/style.gd")
const Art := preload("res://scripts/ui/map_art.gd")
const Railway := preload("res://scripts/world/railway.gd")
const SIDE := 212.0  # The legend.
const MOST := 4.0  # Dots for a metre when closest.
const RULER := [2000, 1000, 500, 200, 100, 50, 20]

signal clicked(at: Variant)

var world: Node3D
var player: CharacterBody3D
var goals: Callable
var guide: Node
var freed := false
var zoom := 0.95
var centre := Vector2.ZERO  # The place in the middle of the map, in metres.
var legend := true
var frame: Control  # The drawing ends at the edge of the paper.
var sheet: Node2D
var over: Control
var pressed := Vector2.INF
var moved := false
var drawn := ""
var boxes: Array[Rect2] = []  # Where writing stands already.
var said := ""  # Why a click did nothing.
var serif: Font
var bold: Font

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	clip_contents = true
	serif = Style.serif()
	bold = Style.serif()
	bold.font_weight = 700
	sheet = Node2D.new()
	sheet.draw.connect(func() -> void: Art.of(world).draw_on(sheet, true))
	frame = Control.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.clip_contents = true
	add_child(frame)
	frame.add_child(sheet)
	over = Control.new()
	over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	over.draw.connect(_draw_over)
	add_child(over)
	visibility_changed.connect(_opened)
	hide()

func _opened() -> void:
	if visible and player:
		centre = Vector2(player.global_position.x, player.global_position.z)
		zoom = 0.95
		said = ""
		pressed = Vector2.INF

func _process(_delta: float) -> void:
	if visible and world:
		var art := Art.of(world)
		var state := "%s %d" % [art.ready, art.shapes]
		if state != drawn:
			drawn = state
			sheet.queue_redraw()
		sheet.transform = Transform2D(0.0, Vector2.ONE * scale_now(), 0.0, middle() - paper().position)
		frame.position = paper().position
		frame.size = paper().size
		queue_redraw()
		over.queue_redraw()
		if world.wide and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			freed = true
	elif freed:
		freed = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func paper() -> Rect2:
	return Rect2(0, 0, size.x - (SIDE if legend else 0.0), size.y) if world.wide else Rect2(size / 2.0 - Vector2.ONE * 103.0 * scale_now(), Vector2.ONE * 206.0 * scale_now())

func scale_now() -> float:
	return zoom if world.wide else (size.y - 70.0) / 206.0

## Where the crossing by the masjid (0, 0) lies on the screen.
func middle() -> Vector2:
	return paper().get_center() - centre * scale_now() if world.wide else size / 2.0 - Vector2(0, 2) * scale_now()

func least() -> float:
	return minf(paper().size.x / 5500.0, paper().size.y / 5000.0)

## Comes closer or goes away, and keeps the place under `at` where it is.
func closer(factor: float, at: Vector2) -> void:
	said = ""
	var under := (at - middle()) / zoom
	zoom = clampf(zoom * factor, least(), MOST)
	centre = under - (at - paper().get_center()) / zoom
	_keep()

func _keep() -> void:
	centre = centre.clamp(Vector2(-3000, -2500), Vector2(2500, 2500))

func _input(event: InputEvent) -> void:
	if not visible or world == null:
		return
	if event.is_action_pressed("ui_cancel"):  # Closes the map, and nothing else hears it.
		get_viewport().set_input_as_handled()
		hide()
		return
	if not world.wide:
		return
	if event is InputEventMouseButton:
		get_viewport().set_input_as_handled()
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed:
					closer(1.2 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.2, event.position)
			MOUSE_BUTTON_LEFT:
				if event.pressed:
					pressed = event.position
					moved = false
				elif pressed != Vector2.INF:
					pressed = Vector2.INF
					if not moved:
						_click(event.position)
			MOUSE_BUTTON_RIGHT:
				if event.pressed:
					clicked.emit(null)
	elif event is InputEventMouseMotion and pressed != Vector2.INF:
		get_viewport().set_input_as_handled()
		if moved or event.position.distance_to(pressed) > 5.0:
			moved = true
			said = ""
			centre -= event.relative / zoom
			_keep()

func _click(at: Vector2) -> void:
	if Rect2(size.x - SIDE, 0, SIDE, 34).has_point(at):
		legend = not legend
	elif paper().has_point(at):
		var p := (at - middle()) / zoom
		said = "" if Art.is_open(p) else "This part of the island is not open yet."
		if said == "":
			clicked.emit(p)
	get_tree().call_group("sound", "play", "click")

# --- Drawing -----------------------------------------------------------------

func _draw() -> void:
	if world:
		draw_rect(Rect2(Vector2.ZERO, size), Art.SEA if world.wide else Color(Style.INK, 0.82))
		if not world.wide:
			draw_rect(paper(), Art.LAND)

## Writes a name if nothing stands there yet. `at` is the middle of it.
func _write(font: Font, text: String, at: Vector2, big: int, tone: Color, must := false, halo := Color("fbf4e4")) -> bool:
	var s := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, big)
	var box := Rect2(at - Vector2(s.x / 2.0, s.y * 0.5), Vector2(s.x, s.y))
	if not paper().intersects(box) or (not must and boxes.any(func(b: Rect2) -> bool: return b.intersects(box))):
		return false
	boxes.append(box)
	var from := at + Vector2(-s.x / 2.0, big * 0.34)
	over.draw_string_outline(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, big, 5, halo)
	over.draw_string(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, big, tone)
	return true

func _draw_over() -> void:
	if world == null or player == null:
		return
	boxes.clear()
	var k := scale_now()
	var o := middle()
	var art := Art.of(world)
	if world.wide and art.ready:
		_island(art, k, o)
	else:
		for n: String in world.names:
			if not world.wide:
				_write(serif, n, o + world.names[n] * k, 14, Art.INK)
	for s: Dictionary in world.Streets.STOPS:
		var p: Vector3 = world.Streets.stop_place(s)
		var at := o + Vector2(p.x, p.z) * k
		if k > 0.45 and paper().has_point(at):
			over.draw_rect(Rect2(at - Vector2(5.5, 5.5), Vector2(11, 11)), Color("fbf4e4"))
			over.draw_rect(Rect2(at - Vector2(4.5, 4.5), Vector2(9, 9)), Color("2f7d6b"))
			over.draw_string(get_theme_default_font(), at + Vector2(-3.2, 3.8), "B", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color.WHITE)
	for s: Dictionary in GameState.city.get("vehicles", []) if world.wide else []:
		if s["at"].size() == 4:
			over.draw_circle(o + Vector2(s["at"][0], s["at"][2]) * k, 5.0, Color("fbf4e4"), true, -1.0, true)
			over.draw_circle(o + Vector2(s["at"][0], s["at"][2]) * k, 3.8, Color("33506e"), true, -1.0, true)
	if guide and guide.on and guide.path.size() > 1:
		var line := PackedVector2Array()
		for q: Vector2 in guide.path:
			line.append(o + q * k)
		over.draw_polyline(line, Color("123a5c"), 7.0, true)
		over.draw_polyline(line, Color("2f8fe0"), 4.2, true)
	for id: String in goals.call():
		if world.places.has(id):
			var p: Vector3 = world.places[id]["pos"]
			var at := o + Vector2(p.x, p.z) * k
			var edge := paper().grow(-12.0)
			at = at.clamp(edge.position, edge.end)
			over.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -10), at + Vector2(8, 0), at + Vector2(0, 10), at + Vector2(-8, 0)]), Style.INK)
			over.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -7.4), at + Vector2(5.8, 0), at + Vector2(0, 7.4), at + Vector2(-5.8, 0)]), Style.BRASS)
	var here := o + Vector2(player.global_position.x, player.global_position.z) * k
	var face: float = guide.facing() if guide else player.model.global_rotation.y
	var ahead := Vector2(sin(face), cos(face))
	over.draw_circle(here, 12.0, Color(Style.INK, 0.85), true, -1.0, true)
	over.draw_colored_polygon(PackedVector2Array([here + ahead * 10.0, here - ahead * 7.0 + ahead.orthogonal() * 7.0, here - ahead * 3.0, here - ahead * 7.0 - ahead.orthogonal() * 7.0]), Color.WHITE)
	_foot(k)
	if world.wide and art.ready:
		_side(art)

func _island(art: RefCounted, k: float, o: Vector2) -> void:
	var small := get_theme_default_font()
	var mouse := get_local_mouse_position()
	# Signs of the landmarks and stations. The names keep clear of them.
	var marks := []
	for m: Dictionary in art.layout["landmarks"]:
		marks.append([Vector2(m["at"][0], m["at"][1]), m["icon"], m["name"], 8.0 if k < 0.25 else 11.0])
	for t: Dictionary in art.layout["stations"] if k > 0.25 else []:
		marks.append([Vector2(t["at"][0], t["at"][1]), "train", t["name"] + " Station" if k > 0.9 and not "Station" in t["name"] else "", 8.0])
	for m: Array in marks:
		var at: Vector2 = o + m[0] * k
		if paper().grow(20).has_point(at):
			art.sign_at(over, m[1], at, m[3], 0.7)  # None of them is built yet.
			boxes.append(Rect2(at - Vector2.ONE * m[3], Vector2.ONE * m[3] * 2.0))
	for d: Dictionary in art.layout["districts"]:
		var mid := Vector2.ZERO
		for p: Array in d["outline"]:
			mid += Vector2(p[0], p[1]) / d["outline"].size()
		var open: bool = d["kind"] == "present" or d["id"] == "crescent"
		if k < 1.6:
			for off: float in [0.0, 20.0, -20.0, 36.0, -36.0]:
				var at := o + mid * k + Vector2(0, off)
				if _write(bold, str(d["name"]).to_upper(), at, 11 if k < 0.22 else (14 if k < 0.6 else 17), Art.INK if open else Color(Art.INK, 0.62)):
					if not open and k > 0.3:
						_write(serif, "not open yet", at + Vector2(0, 17), 11, Color("8a5f28"))
					break
	if k < 0.7:
		for z: Dictionary in art.layout["zones"]:
			var mid := Vector2.ZERO
			for p: Array in z["outline"]:
				mid += Vector2(p[0], p[1]) / z["outline"].size()
			_write(serif, z["name"], o + mid * k, 13, Color("3f5a37") if z["id"] != "desert" else Color("8a5f28"))
		for t: Array in [["Gulf of Salam", Vector2(1950, -560)], ["Western Sea", Vector2(-2600, -2050)], ["Southern Sea", Vector2(1650, 2150)], ["North Sound", Vector2(-60, -2230)]]:
			_write(serif, t[0], o + t[1] * k, 17, Color("2f5d70"), false, Color("93bfca"))
	else:
		for n: String in world.Outskirts.NAMES:
			_write(bold, n, o + world.Outskirts.NAMES[n] * k, 13, Art.INK)
	if k > 0.25:
		for m: Array in marks:
			if m[2] != "":
				_write(serif, m[2], o + m[0] * k + Vector2(0, m[3] + 10.0), 12, Color("5a3f34"))
	# Shops and services: dots from afar, signs closer in. First those of the island, then the rooms of the city, which know a guest.
	var reach := paper().size.length() / 2.0 / k
	if k > 0.3:
		for one: Array in art.near((paper().get_center() - o) / k, reach):
			var at: Vector2 = o + one[0] * k
			if not paper().has_point(at):
				continue
			if k < 0.9:
				over.draw_circle(at, 3.0, Color("fbf4e4"))
				over.draw_circle(at, 2.1, Color(art.data["signs"][one[1]][2], 1.0 if one[3] else 0.6))
			else:
				art.sign_at(over, one[1], at, 7.5 if k < 2.0 else 10.0, 1.0 if one[3] else 0.6)
				if at.distance_to(mouse) < 12.0:
					_write(small, one[2] + (", you cannot go in yet" if one[3] else ", not open yet"), at + Vector2(0, -18), 13, Art.INK, true)
	var known: Dictionary = GameState.city.get("known", {})
	for id: String in world.venues:
		var v: Dictionary = world.venues[id]
		var at := o + Vector2(v["door"].x, v["door"].z) * k
		if not paper().has_point(at) or k < 0.45:
			continue
		if known.has(id):
			art.sign_at(over, Art.SIGN_OF.get(v["kind"], "grocer"), at, 6.5 if k < 0.9 else (8.0 if k < 2.0 else 11.0))
			if at.distance_to(mouse) < 12.0:
				_write(small, v["name"], at + Vector2(0, -18), 14, Art.INK, true)
		else:  # A place you have not found yet.
			over.draw_circle(at, 4.2, Color("fbf4e4"), true, -1.0, true)
			over.draw_circle(at, 3.2, Color("a99f90"), true, -1.0, true)
	if k > 0.8:
		_streets(art, k, o)

## Names along the roads, turned with them and never upside down.
func _streets(art: RefCounted, k: float, o: Vector2) -> void:
	var said_at := {}
	var see := paper().grow(-10.0)
	for r: Array in art.names:
		if k < 1.7 and r[3] in ["street", "alley", "track"]:
			continue
		var line: PackedVector2Array = r[1]
		var m := line.size() / 2
		var at := o + line[m] * k
		if not see.has_point(at) or r[3] == "alley":
			continue
		var big := 11 if r[3] == "street" else 13
		var long := serif.get_string_size(r[0], HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
		if r[2] * k < long + 24.0 or said_at.get(r[0], []).any(func(p: Vector2) -> bool: return p.distance_to(at) < 320.0):
			continue
		var box := Rect2(at - Vector2(long, long) * 0.36, Vector2(long, long) * 0.72)
		if boxes.any(func(b: Rect2) -> bool: return b.intersects(box)):
			continue
		boxes.append(box)
		(said_at.get_or_add(r[0], []) as Array).append(at)
		var turn := (line[mini(m + 1, line.size() - 1)] - line[maxi(m - 1, 0)]).angle()
		if absf(turn) > PI / 2.0:
			turn += PI
		over.draw_set_transform(at, turn)
		over.draw_string_outline(serif, Vector2(-long / 2.0, big * 0.34), r[0], HORIZONTAL_ALIGNMENT_LEFT, -1, big, 4, Color("fbf4e4"))
		over.draw_string(serif, Vector2(-long / 2.0, big * 0.34), r[0], HORIZONTAL_ALIGNMENT_LEFT, -1, big, Color("6a5238"))
		over.draw_set_transform(Vector2.ZERO)

## What one can do here, where the way leads, and how long 100 m are.
func _foot(k: float) -> void:
	var font := get_theme_default_font()
	var text := "North is up, towards the qibla    B is a bus stop    " + ("Wheel: closer    Drag: move    Click: set your mark    " if world.wide else "") + "M or Esc closes"
	var box := paper() if world.wide else paper().grow_side(SIDE_BOTTOM, 34.0)
	Style.pane(over, Rect2(box.position.x + 10, box.end.y - 32, font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 20, 24), 0.8, 8, Style.INK)
	over.draw_string(font, Vector2(box.position.x + 20, box.end.y - 15), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Style.SOFT)
	var more := said
	if more == "" and guide and guide.on:
		more = "To %s, %d m    Right click takes the mark away" % [guide.name_text, int(guide.left)]
	if more != "":
		Style.pane(over, Rect2(box.position.x + 10, box.end.y - 62, font.get_string_size(more, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 20, 26), 0.85, 8, Style.INK)
		over.draw_string(font, Vector2(box.position.x + 20, box.end.y - 44), more, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("9fd0f7"))
	if world.wide:
		var metres: int = RULER.filter(func(m: int) -> bool: return m * k < 190.0)[0]
		var to := Vector2(box.end.x - 16, box.end.y - 16)
		over.draw_line(to, to - Vector2(metres * k, 0), Color("fbf4e4"), 5.0)
		over.draw_line(to, to - Vector2(metres * k, 0), Art.INK, 2.0)
		over.draw_string_outline(font, to - Vector2(metres * k, 7), "%d m" % metres, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 4, Color("fbf4e4"))
		over.draw_string(font, to - Vector2(metres * k, 7), "%d m" % metres, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Art.INK)

func _side(art: RefCounted) -> void:
	var font := get_theme_default_font()
	var x := size.x - SIDE
	var box := Rect2(x, 0, SIDE, size.y if legend else 34.0)
	over.draw_rect(box, Art.PAPER)
	over.draw_rect(box, Color("c99234"), false, 2.0)
	over.draw_string(bold, Vector2(x + 12, 24), "Jazirat al-Mizan" if legend else "Show the legend", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Art.INK)
	if not legend:
		return
	over.draw_string(font, Vector2(x + 12, 40), "Click here to hide this", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("8a7a64"))
	var list: Array = art.data["signs"].keys().filter(func(id: String) -> bool: return str(art.data["signs"][id][3])[0] == str(art.data["signs"][id][3])[0].to_upper())
	var y := 58.0
	for i in list.size():
		var at := Vector2(x + 20 + (i % 2) * 100, y + (i / 2) * 21)
		art.sign_at(over, list[i], at, 7.5)
		over.draw_string(font, at + Vector2(13, 4), str(art.data["signs"][list[i]][3]).get_slice(",", 0), HORIZONTAL_ALIGNMENT_LEFT, 80, 11, Art.INK)
	y += (list.size() + 1) / 2 * 21 + 4
	var row := func(at_y: float, text: String, draw_it: Callable) -> void:
		draw_it.call(Vector2(x + 14, at_y))
		over.draw_string(font, Vector2(x + 62, at_y + 4), text, HORIZONTAL_ALIGNMENT_LEFT, 145, 11, Art.INK)
	for w: Array in [["motorway", "Motorway", 8.0], ["highway", "Highway", 7.0], ["avenue", "Avenue", 7.0], ["street", "Street", 5.0], ["alley", "Alley, on foot", 4.0], ["track", "Track", 2.0]]:
		row.call(y, w[1], func(at: Vector2) -> void:
			over.draw_line(at, at + Vector2(38, 0), Color(Art.WAYS[w[0]][0]), w[2] + 2.0)
			over.draw_line(at, at + Vector2(38, 0), Color(Art.WAYS[w[0]][1]), w[2]))
		y += 17
	for w: Array in [["Railway, not built yet", "4c4a50"], ["City Line", "2f6f7a"]]:
		row.call(y, w[0], func(at: Vector2) -> void:
			over.draw_line(at, at + Vector2(38, 0), Color(w[1]), 2.0)
			for i in 5:
				over.draw_line(at + Vector2(4 + i * 7.5, -4), at + Vector2(4 + i * 7.5, 4), Color(w[1]), 1.5))
		y += 17
	y += 6
	for w: Array in [["Place you do not know yet", "a99f90"], ["Your vehicle", "33506e"]]:
		row.call(y, w[0], func(at: Vector2) -> void:
			over.draw_circle(at + Vector2(19, 0), 5.0, Color("fbf4e4"), true, -1.0, true)
			over.draw_circle(at + Vector2(19, 0), 3.8, Color(w[1]), true, -1.0, true))
		y += 17
	for w: Array in [["Forest", "8fae7c"], ["Fields", "cbd59b"], ["Desert", "ead09c"], ["Marsh", "a9c4a4"]]:
		row.call(y, w[0], func(at: Vector2) -> void: over.draw_rect(Rect2(at + Vector2(8, -6), Vector2(22, 12)), Color(w[1])))
		y += 16
	row.call(y, "Pale: not open yet", func(at: Vector2) -> void:
		over.draw_rect(Rect2(at + Vector2(0, -6), Vector2(19, 12)), Color("bd9f88"))
		over.draw_rect(Rect2(at + Vector2(19, -6), Vector2(19, 12)), Color("bd9f88").lerp(Color(0.95, 0.93, 0.87), 0.5)))
	var c := Vector2(x + SIDE - 26, size.y - 34)
	over.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -20), c + Vector2(6, 4), c, c + Vector2(-6, 4)]), Art.INK)
	over.draw_string(font, c + Vector2(-86, 0), "North, qibla", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Art.INK)
