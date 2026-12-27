extends Control
## The island on paper, north up. M opens and closes it, the wheel comes closer, dragging moves it, a click sets your mark.
## Without the open city (the story of the neighbourhood) it shows only the streets round your home, and does not move.

const Style := preload("res://scripts/ui/style.gd")
const Art := preload("res://scripts/ui/map_art.gd")
const Railway := preload("res://scripts/world/railway.gd")
const SIDE := 262.0  # The legend.
const GLASS := Style.INK  # Panels.
const TEXT := Style.CREAM
const DIM := Color("b39c93")
const BLUE := Color("4aa7f0")
const FRIEND := Color("3f8f5b")
const SORE := Color("b8483e")  # Somebody you have wronged, or who does not trust you.
const MOST := 4.0  # Dots for a metre when closest.
const RULER := [2000, 1000, 500, 200, 100, 50, 20]

signal clicked(at: Variant)

var world: Node3D
var player: CharacterBody3D
var goals: Callable
var people := {}  # Family and neighbours, from the game.
var pointed := []  # What lies under the pointer: [distance, name]. Written last and in one box, so that no names cover each other.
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
	return Rect2(SIDE if legend else 0.0, 0, size.x - (SIDE if legend else 0.0), size.y) if world.wide else Rect2(size / 2.0 - Vector2.ONE * 103.0 * scale_now(), Vector2.ONE * 206.0 * scale_now())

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

## The button that folds the legend away.
func _knob() -> Rect2:
	return Rect2(SIDE - 42, 12, 30, 30) if legend else Rect2(12, 12, 98, 32)

func _click(at: Vector2) -> void:
	if _knob().has_point(at):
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
	pointed.clear()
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
			Style.pane(over, Rect2(at - Vector2(7.5, 7.5), Vector2(15, 15)), 1.0, 5, Color.WHITE)
			Style.pane(over, Rect2(at - Vector2(6, 6), Vector2(12, 12)), 1.0, 4, Color("2f7d6b"))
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
	var cone := PackedVector2Array([here])
	var tones := PackedColorArray([Color(BLUE, 0.5)])
	for i in 9:
		cone.append(here + ahead.rotated((i - 4) * 0.13) * 54.0)
		tones.append(Color(BLUE, 0.0))
	over.draw_polygon(cone, tones)
	over.draw_circle(here + Vector2(0, 1.5), 12.5, Color(0, 0, 0, 0.25), true, -1.0, true)
	over.draw_circle(here, 11.5, Color.WHITE, true, -1.0, true)
	over.draw_colored_polygon(PackedVector2Array([here + ahead * 8.6, here - ahead * 6.2 + ahead.orthogonal() * 6.0, here - ahead * 3.0, here - ahead * 6.2 - ahead.orthogonal() * 6.0]), Color("2478c8"))
	var all := yours()
	var stand: Array[Vector2] = []
	for p: Array in all:
		stand.append(o + p[1] * k)
	for turn in 12:  # People who stand together move apart a little, so that everybody can be seen.
		for i in stand.size():
			for j in i:
				var gap := stand[i] - stand[j]
				if gap.length() < 19.0:
					var off := (gap.normalized() if gap.length() > 0.1 else Vector2.from_angle(i * 2.4)) * (19.0 - gap.length()) * 0.5
					stand[i] += off
					stand[j] -= off
	for i in all.size():
		if paper().grow(-10.0).has_point(stand[i]):
			_face(stand[i], all[i], 9.0)
			_point(stand[i], all[i][0])
	_foot(k)
	_names()
	if world.wide and art.ready:
		_side(art)

## Everybody you share something with: [name, place, colour]. The family first, then friends, then those you have wronged.
func yours() -> Array:
	var out := []
	for id: String in people:
		var n: Node3D = people[id]
		var t := GameState.trust(id)
		if is_instance_valid(n) and n.visible and (id != "worker" or absf(t) >= 2.0):
			out.append([str(n.data["name"]), Vector2(n.global_position.x, n.global_position.z), Style.BRASS if t > -8.0 else SORE, 200.0 + t])
	var crowd: Node = player.get_parent().get("crowd")
	for n: Node3D in crowd.strangers if crowd else []:
		if is_instance_valid(n) and n.visible and n.has_meta("who"):
			var t := GameState.trust(str(n.get_meta("key", "")))
			if t >= 2.0 or t <= -4.0:
				out.append([str(n.get_meta("who")).get_slice(",", 0), Vector2(n.global_position.x, n.global_position.z), FRIEND if t > 0.0 else SORE, t])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[3] > b[3])
	return out

## A person: a disc with the first letter of the name.
func _face(at: Vector2, p: Array, r: float) -> void:
	over.draw_circle(at, r, Color.WHITE, true, -1.0, true)
	over.draw_circle(at, r - 1.6, p[2], true, -1.0, true)
	over.draw_string(get_theme_default_font(), at + Vector2(-r, r * 0.42), str(p[0]).left(1), HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, int(r * 1.25), Style.INK if p[2] == Style.BRASS else Color.WHITE)

func _point(at: Vector2, text: String) -> void:
	var d := at.distance_to(get_local_mouse_position())
	if d < 12.0:
		pointed.append([d, text])

## The names under the pointer, one below the other in one box, the closest first.
func _names() -> void:
	if pointed.is_empty():
		return
	pointed.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var rows := []
	for p: Array in pointed:
		if not p[1] in rows and rows.size() < 5:
			rows.append(p[1])
	var font := get_theme_default_font()
	var wide := 0.0
	for t: String in rows:
		wide = maxf(wide, font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x)
	var box := Rect2(get_local_mouse_position() + Vector2(14, -14 - rows.size() * 18.0), Vector2(wide + 20, rows.size() * 18.0 + 8))
	box.position = box.position.clamp(paper().position + Vector2(4, 4), paper().end - box.size - Vector2(4, 4))
	Style.pane(over, box, 0.94, 8, GLASS)
	for i in rows.size():
		over.draw_string(font, box.position + Vector2(10, 17 + i * 18.0), rows[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, TEXT if i == 0 else DIM)

func _island(art: RefCounted, k: float, o: Vector2) -> void:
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
				_point(at, one[2] + (", you cannot go in yet" if one[3] else ", not open yet"))
	var known: Dictionary = GameState.city.get("known", {})
	for id: String in world.venues:
		var v: Dictionary = world.venues[id]
		var at := o + Vector2(v["door"].x, v["door"].z) * k
		if not paper().has_point(at) or k < 0.45:
			continue
		if known.has(id):
			art.sign_at(over, Art.SIGN_OF.get(v["kind"], "grocer"), at, 6.5 if k < 0.9 else (8.0 if k < 2.0 else 11.0))
			_point(at, v["name"])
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
	var box := paper() if world.wide else paper().grow_side(SIDE_BOTTOM, 38.0)
	var x := box.position.x + 14.0
	for h: Array in ([["Wheel", "Zoom"], ["Drag", "Move"], ["Click", "Set mark"]] if world.wide else []) + [["M", "Close"]]:
		var key := font.get_string_size(h[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		var word := font.get_string_size(h[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		Style.pane(over, Rect2(x, box.end.y - 40, key + word + 30, 28), 0.86, 14, GLASS)
		Style.pane(over, Rect2(x + 4, box.end.y - 36, key + 12, 20), 1.0, 10, Color("e9eef1"))
		over.draw_string(font, Vector2(x + 10, box.end.y - 21.5), h[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, GLASS)
		over.draw_string(font, Vector2(x + key + 21, box.end.y - 21.5), h[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, TEXT)
		x += key + word + 36
	var more := said
	if more == "" and guide and guide.on:
		more = "To %s  ·  %d m  ·  right click clears it" % [guide.name_text, int(guide.left)]
	if more != "":
		var wide := font.get_string_size(more, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		Style.pane(over, Rect2(box.get_center().x - wide / 2.0 - 18, box.position.y + 14, wide + 36, 34), 0.9, 17, GLASS)
		over.draw_string(font, Vector2(box.get_center().x - wide / 2.0, box.position.y + 36), more, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("9fd0f7"))
	if world.wide:
		var metres: int = RULER.filter(func(m: int) -> bool: return m * k < 150.0)[0]
		var text := "%d m" % metres if metres < 1000 else "%d km" % (metres / 1000)
		var to := Vector2(box.end.x - 26, box.end.y - 21)
		Style.pane(over, Rect2(to.x - metres * k - 12, to.y - 21, metres * k + 24, 31), 0.86, 10, GLASS)
		over.draw_string(font, to - Vector2(metres * k, 6), text, HORIZONTAL_ALIGNMENT_CENTER, metres * k, 12, TEXT)
		over.draw_polyline(PackedVector2Array([to + Vector2(-metres * k, -4), to - Vector2(metres * k, 0), to, to + Vector2(0, -4)]), TEXT, 1.5)
		# The compass: north is up, and that is the way to the qibla.
		var c := Vector2(box.end.x - 40, box.position.y + 40)
		over.draw_circle(c, 24.0, Color(GLASS, 0.86), true, -1.0, true)
		over.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -14), c + Vector2(5, 0), c + Vector2(-5, 0)]), Color("f0685f"))
		over.draw_colored_polygon(PackedVector2Array([c + Vector2(0, 14), c + Vector2(5, 0), c + Vector2(-5, 0)]), Color("c9d2d8"))
		over.draw_string(font, c + Vector2(-40, 39), "Qibla", HORIZONTAL_ALIGNMENT_CENTER, 80, 11, Art.INK)

func _side(art: RefCounted) -> void:
	var font := get_theme_default_font()
	var knob := _knob()
	if not legend:
		Style.pane(over, knob, 0.9, 16, GLASS)
		over.draw_string(font, knob.position + Vector2(0, 21), "Legend", HORIZONTAL_ALIGNMENT_CENTER, knob.size.x, 13, TEXT)
		return
	over.draw_rect(Rect2(0, 0, SIDE, size.y), GLASS)
	Style.pane(over, knob, 1.0, 15, Color("4b2531"))
	over.draw_polyline(PackedVector2Array([knob.get_center() + Vector2(2.5, -5), knob.get_center() + Vector2(-2.5, 0), knob.get_center() + Vector2(2.5, 5)]), TEXT, 1.8, true)
	over.draw_string(font, Vector2(20, 34), "Jazirat al-Mizan", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, TEXT)
	# Everything fits whatever the height of the window: the rows move closer.
	var list: Array = art.data["signs"].keys().filter(func(id: String) -> bool: return str(art.data["signs"][id][3])[0] == str(art.data["signs"][id][3])[0].to_upper())
	var rows := (list.size() + 1) / 2
	var known := yours()
	var shown := known.slice(0, 10)
	var step := clampf((size.y - 66.0 - 5 * 32.0 - 14.0) / (rows + 4 + 2 + 3 + (shown.size() + 1) / 2 + 0.5), 13.0, 25.0)
	var y := [62.0]
	var head := func(text: String) -> void:
		over.draw_string(font, Vector2(20, y[0] + 8), text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, DIM)
		over.draw_line(Vector2(20 + font.get_string_size(text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 10, y[0] + 4), Vector2(SIDE - 20, y[0] + 4), Color(1, 1, 1, 0.1), 1.0)
		y[0] += 26.0
	# Two in each row: a picture of what is meant, and its name.
	var pairs := func(what: Array) -> void:
		for i in what.size():
			var at := Vector2(20 + (i % 2) * 118, y[0] + (i / 2) * step)
			what[i][1].call(at)
			over.draw_string(font, at + Vector2(29, 4), what[i][0], HORIZONTAL_ALIGNMENT_LEFT, 88, 12, TEXT)
		y[0] += (what.size() + 1) / 2 * step + 6.0
	head.call("Places")
	pairs.call(list.map(func(id: String) -> Array: return [str(art.data["signs"][id][3]).get_slice(",", 0), func(at: Vector2) -> void: art.sign_at(over, id, at + Vector2(10, 0), minf(9.0, step * 0.42))]))
	var road := func(kind: String, wide: float) -> Callable:
		return func(at: Vector2) -> void:
			over.draw_line(at, at + Vector2(21, 0), Color(Art.WAYS[kind][0]), wide + 2.0, true)
			over.draw_line(at, at + Vector2(21, 0), Color(Art.WAYS[kind][1]), wide, true)
	var rail := func(tone: Color) -> Callable:
		return func(at: Vector2) -> void:
			over.draw_line(at, at + Vector2(21, 0), tone, 2.0)
			for i in 4:
				over.draw_line(at + Vector2(3 + i * 5, -3.5), at + Vector2(3 + i * 5, 3.5), tone, 1.5)
	head.call("Roads and rail")
	pairs.call([["Motorway", road.call("motorway", 7.0)], ["Highway", road.call("highway", 6.0)], ["Avenue", road.call("avenue", 6.0)], ["Street", road.call("street", 4.0)], ["Alley", road.call("alley", 3.0)], ["Track", road.call("track", 2.0)], ["City Line", rail.call(Color("58aab6"))], ["Railway*", rail.call(Color("9aa0a8"))]])
	var dot := func(tone: Color) -> Callable:
		return func(at: Vector2) -> void:
			over.draw_circle(at + Vector2(10, 0), 6.0, Color.WHITE, true, -1.0, true)
			over.draw_circle(at + Vector2(10, 0), 4.6, tone, true, -1.0, true)
	head.call("Yours")
	pairs.call([["Your vehicle", dot.call(Color("33506e"))], ["Not found yet", dot.call(Color("a99f90"))], ["Bus stop", func(at: Vector2) -> void:
		Style.pane(over, Rect2(at + Vector2(3, -7), Vector2(14, 14)), 1.0, 4, Color("2f7d6b"))
		over.draw_string(font, at + Vector2(6.4, 4.2), "B", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE)], ["Goal", func(at: Vector2) -> void:
		at += Vector2(10, 0)
		over.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -7), at + Vector2(5.6, 0), at + Vector2(0, 7), at + Vector2(-5.6, 0)]), Style.BRASS)]])
	var field := func(tone: Color) -> Callable:
		return func(at: Vector2) -> void: Style.pane(over, Rect2(at + Vector2(0, -6), Vector2(21, 12)), 1.0, 4, tone)
	if shown.size() > 0:
		head.call("Your people" if known.size() <= shown.size() else "Your people, %d of %d" % [shown.size(), known.size()])
		pairs.call(shown.map(func(p: Array) -> Array: return [p[0], func(at: Vector2) -> void: _face(at + Vector2(10, 0), p, minf(8.0, step * 0.46))]))
	head.call("Land")
	pairs.call([["Forest", field.call(Color("8fae7c"))], ["Fields", field.call(Color("cbd59b"))], ["Desert", field.call(Color("ead09c"))], ["Marsh", field.call(Color("a9c4a4"))], ["Not open yet", field.call(Color("bd9f88").lerp(Color(0.95, 0.93, 0.87), 0.5))]])
	over.draw_string(font, Vector2(20, size.y - 10), "* not built yet", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, DIM)
