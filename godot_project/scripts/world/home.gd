extends RefCounted
## The family's ground-floor flat: living room and prayer corner in front, bedroom, kitchen and
## bathroom behind, and three floors of neighbours above.

const Kit := preload("res://scripts/world/kit.gd")
const Joinery := preload("res://scripts/world/joinery.gd")
const Furnish := preload("res://scripts/world/furnish.gd")
const TvScreen := preload("res://scripts/world/tv_screen.gd")
const Interiors := preload("res://scripts/world/interiors.gd")
const WallClock := preload("res://scripts/world/wall_clock.gd")

const WALL := Color("e4ddd0")
const TILE := Color("1f7a78")

static func build(w: Node3D) -> void:
	var first := w.get_child_count()
	var m := Kit.mat(WALL)
	var inner := Kit.mat(Color("f3eee4"))
	var h := 3.0
	w._wall(Vector3(-25, 0, -9), Vector3(-11, 0, -9), h, m, [Vector2(10.3, 1.4)])
	w._wall(Vector3(-25, 0, -20), Vector3(-11, 0, -20), h, m)
	w._wall(Vector3(-25, 0, -20), Vector3(-25, 0, -9), h, m)
	w._wall(Vector3(-11, 0, -20), Vector3(-11, 0, -9), h, inner, [Vector2(1.6, 1.1)])
	w._wall(Vector3(-25, 0, -14.5), Vector3(-11, 0, -14.5), h, inner, [Vector2(4.4, 1.3), Vector2(9.6, 1.8)], 0.16)
	w._wall(Vector3(-17.6, 0, -20), Vector3(-17.6, 0, -14.5), h, inner, [], 0.16)
	Joinery.ground(w, Vector2(14, 11), Vector3(-18, 0, -14.5), Color("b08d68"))
	for i in 13:
		Kit.box(w, Vector3(14, 0.004, 0.02), Vector3(-18, 0.031, -19.6 + i * 0.86), Kit.mat(Color("8f6f4f")))
	Kit.box(w, Vector3(14.3, 0.2, 11.3), Vector3(-18, h + 0.1, -14.5), Kit.mat(Color("f5f2ec")), true)
	w.rooms.append(Rect2(-25, -20, 14, 11))
	# Bathroom, taken out of the stairwell block beside the flat.
	w._wall(Vector3(-11, 0, -9), Vector3(-7, 0, -9), h, m)
	Kit.box(w, Vector3(3.8, h, 6.7), Vector3(-8.95, h / 2, -12.5), m, true)
	w._wall(Vector3(-11, 0, -20), Vector3(-7, 0, -20), h, m)
	w._wall(Vector3(-7, 0, -20), Vector3(-7, 0, -15.8), h, m)
	for i in range(first, w.get_child_count()):  # Plastered, not bare concrete.
		if w.get_child(i) is MeshInstance3D and absf(w.get_child(i).position.y - h / 2.0) < 1.45:
			w.get_child(i).set_meta("skin", 1)
	Joinery.ground(w, Vector2(3.8, 4.1), Vector3(-9, 0, -17.9), Color("9dbcc0"), 0.034)
	Kit.box(w, Vector3(4.2, 0.2, 4.4), Vector3(-9, h + 0.1, -17.9), Kit.mat(Color("f5f2ec")), true)
	w.rooms.append(Rect2(-11, -20, 4, 4.1))
	Kit.box(w, Vector3(18.3, 9.4, 11.3), Vector3(-16, h + 4.9, -14.5), m)
	w._panes(Vector3(-16, h, -14.5), Vector3(18.3, 9.4, 11.3))
	Kit.box(w, Vector3(1.9, 0.12, 1.2), Vector3(-14, 2.7, -8.4), Kit.mat(TILE))
	w._room_light("light_living", Vector3(-18, 2.5, -11.7))
	w._room_light("light_bedroom", Vector3(-21.4, 2.5, -17.2), 6.0)
	w._room_light("light_kitchen", Vector3(-14.2, 2.5, -17.2), 6.0)
	w._room_light("light_bathroom", Vector3(-9, 2.5, -17.9), 4.5, 0.7)
	w._place("bed", Vector3(-22.6, 0, -17.4), 1.6, 1.5)
	w._place("kitchen", Vector3(-14.2, 0, -18.2), 1.7, 1.9)
	w._place("home_mat", Vector3(-22.5, 0, -11.4), 1.5, 1.6)
	for x: float in [-22.8, -19.7]:
		_window(w, Vector3(x, 1.65, -9), 0.0, 1.5)
	_window(w, Vector3(-25, 1.65, -17), -PI / 2.0, 1.4)
	_window(w, Vector3(-15.25, 1.75, -20), PI, 0.9, false)
	# Skirting boards.
	for z: float in [-9.14, -14.4, -14.6, -19.86]:
		for part: Vector2 in ([Vector2(-19.8, 10.2), Vector2(-12.2, 2.2)] if z == -9.14 else [Vector2(-22.8, 4.2), Vector2(-17.4, 3.7), Vector2(-12.3, 2.4)]):
			var out := 1.0 if z in [-14.4, -19.86] else -1.0  # Into the room.
			Joinery.stamp(w, "home skirting %s" % part.y, Vector3(part.x, 0.03, snappedf(z, 0.01) - out * 0.02), -out * PI / 2.0, func(d: Node3D) -> void: Joinery.Indoor.model(d, "skirting", [Color("d9cfbd")], Vector3.ZERO, 0.0, Vector3(1, 1, part.y)))
	for r: Array in [[Vector3(-18, 0, -11.75), 7.0, 2.75, Vector2(4.0, 1.4)], [Vector3(-9, 0, -17.9), 2.0, 2.05, Vector2(9, 0)]]:
		var q := Joinery.stamp(w, "home shell %s" % r[1], r[0], 0.0, func(d: Node3D) -> void: Joinery.shell(d, r[1], r[2], h, WALL, r[3], 0 if r[1] > 3.0 else 3, -0.4))
		q.set_meta("inside", true)
	Joinery.stamp(w, "lamp lantern", Vector3(-18, h, -11.7), 0.0, func(d: Node3D) -> void: Joinery.pendant(d, 0.34, "lantern"))
	Joinery.stamp(w, "home lamp", Vector3(-21.4, h, -17.2), 0.0, func(d: Node3D) -> void: Joinery.pendant(d, 0.25, "crown"))
	Joinery.stamp(w, "home lamp 2", Vector3(-15.9, h, -16.5), 0.0, func(d: Node3D) -> void: Joinery.pendant(d, 0.5, "shade"))
	_living(w)
	_prayer_corner(w)
	_bedroom(w)
	_kitchen(w)
	_bathroom(w)

## A window seen from both sides, with curtains inside. `yaw` turns +Z to face outside.
static func _window(w: Node3D, pos: Vector3, yaw: float, width: float, curtains := true) -> void:
	var n := Node3D.new()
	n.position = pos
	n.rotation.y = yaw
	w.add_child(n)
	# Outside it is a window like all others of the city.
	w.panes.append(Transform3D(n.basis.scaled_local(Vector3(width / 1.4, 1.3 / 1.5, 1.0)), pos + n.basis * Vector3(0, 0, 0.145)))
	w.pane_looks.append([1, Color("cfc6b6"), true])
	var inside := Joinery.stamp(n, "home window %s" % width, Vector3(0, 0, -0.126), PI, func(d: Node3D) -> void:
		Joinery.Indoor.model(d, "window_frame", [], Vector3.ZERO, 0.0, Vector3(width / 1.4, 1, 1)))
	var pane := Joinery.Indoor.model(inside, "day_pane", [], Vector3.ZERO, 0.0, Vector3(width / 1.4, 1, 1))
	pane.material_override = w.day_glass()
	if curtains:
		Joinery.stamp(n, "home curtains %s" % width, Vector3(0, 0.88, -0.13), PI, func(d: Node3D) -> void: Joinery.curtains(d, width, 1.86, Color("c9a56a")))

## A line of writing in a frame. `p` is its middle on the wall, `yaw` turns +Z to face the room.
static func writing(w: Node3D, p: Vector3, yaw: float, size: Vector2, back: Color, text: String) -> void:
	var n := Joinery.stamp(w, "home writing %s %s" % [size, back], p, yaw, func(d: Node3D) -> void: Joinery.Indoor.model(d, "text_frame", [back], Vector3.ZERO, 0.0, Vector3(size.x / 1.5, size.y / 0.55, 1)))
	var l := Label3D.new()
	l.text = text
	l.font_size = 64
	l.pixel_size = size.y / 150.0
	l.modulate = Color("d9a441")
	l.outline_size = 0
	l.position.z = 0.017
	n.add_child(l)

static func _living(w: Node3D) -> void:
	Furnish.put(w, "rugRectangle", Vector3(-17.5, 0.032, -12.0), 0.0, 3.4, {"carpet": "8c3b3b", "carpetDarker": "d3b98a"}, false)
	Furnish.put(w, "loungeSofa", Vector3(-17.4, 0.03, -13.88), 0.0, 2.4)
	for x: float in [-0.55, 0.55]:
		w.seats.append({"pos": Vector3(-17.4 + x, 0.03, -13.72), "yaw": 0.0, "high": 0.44, "pose": "sofa"})
	Furnish.put(w, "loungeChair", Vector3(-20.3, 0.03, -11.0), PI * 0.62, 1.15)
	var low := Furnish.put(w, "tableCoffee", Vector3(-17.5, 0.03, -12.1), 0.0, 1.2)
	Interiors.on(low, "book", Vector2(-0.34, 0.04), 0.4, 1)
	Interiors.on(low, "novel", Vector2(-0.05, -0.12), 0.0, 2)
	Interiors.on(low, "fruit_bowl", Vector2(0.28, 0.0), 0.0, 0)
	for x: float in [-18.1, -16.7]:
		Interiors.single(w, "cushion", Transform3D(Interiors.LEAN, Vector3(x, 0.63, -13.92)), 24.0, 1 if x < -17.4 else 2)
	Interiors.on(Furnish.put(w, "sideTable", Vector3(-15.85, 0.03, -14.1), 0.0, 0.6), "table_lamp", Vector2.ZERO, 0.0, 0)
	Furnish.put(w, "pottedPlant", Vector3(-24.5, 0.03, -9.6), 0.0, 0.5)
	Furnish.put(w, "coatRackStanding", Vector3(-11.5, 0.03, -10.1), 0.0, 0.5, {}, true, 1.7)
	Joinery.stamp(w, "home doormat", Vector3(-14, 0.031, -9.7), 0.0, func(d: Node3D) -> void: Joinery.Indoor.model(d, "doormat", [Color("6d5a45")]))
	Joinery.stamp(w, "shoe rack 1.6", Vector3(-15.65, 0.03, -9.33), PI, func(q: Node3D) -> void: Joinery.shoe_rack(q, 1.6))  # The middle place is free: systems/shoes.gd.
	# Television.
	var unit := Furnish.put(w, "cabinetTelevision", Vector3(-17.5, 0.03, -9.45), PI, 1.9, {}, true, 0.55)
	Furnish.put(w, "speaker", Vector3(-18.8, 0.03, -9.4), PI, 0.24, {}, true, 0.95)
	var dark := Kit.mat(Color("17191c"), 0.25)
	var set_ := Joinery.stamp(w, "television", Vector3(-17.5, 0.03 + Interiors.top_of(unit), -9.42), PI, func(d: Node3D) -> void: Joinery.Indoor.model(d, "television", []))
	Joinery._solid(set_, "television")
	var view := SubViewport.new()
	view.size = Vector2i(320, 180)
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var show := TvScreen.new()
	show.set_process(false)
	view.add_child(show)
	w.add_child(view)
	var quad := QuadMesh.new()
	quad.size = Vector2(1.54, 0.866)
	var screen := Kit.put(set_, quad, dark, Vector3(0, 0.60, 0.031))
	var glow := OmniLight3D.new()
	glow.position = Vector3(-17.5, 1.2, -10.1)
	glow.omni_range = 3.5
	glow.light_energy = 0.7
	glow.light_color = Color("a9cdf0")
	glow.visible = false
	w.add_child(glow)
	screen.set_meta("keep", true)
	w.tv = {"view": view, "show": show, "screen": screen, "glow": glow, "dark": dark}
	var clock := WallClock.new()
	clock.position = Vector3(-11.125, 2.05, -12.3)
	clock.rotation.y = -PI / 2.0
	w.add_child(clock)
	Interiors.hang(w, "hills", Vector3(-18.1, 1.9, -14.42), 0.0)
	Interiors.hang(w, "flowers", Vector3(-16.8, 1.9, -14.42), 0.0, 0.75, 1)
	Interiors.hang(w, "sea", Vector3(-11.125, 1.75, -13.6), -PI / 2.0, 0.65, 2)

static func _prayer_corner(w: Node3D) -> void:
	for x: float in [-22.5, -21.35]:
		Joinery.stamp(w, "home prayer rug %s" % x, Vector3(x, 0.031, -11.6), 0.0, func(d: Node3D) -> void: Joinery.Indoor.model(d, "prayer_rug", [TILE if x < -22.0 else Color("7c2f3d")]))
	writing(w, Vector3(-22.4, 1.9, -14.42), 0.0, Vector2(1.5, 0.55), Color("1b2a3a"), "بِسْمِ اللَّهِ")
	# Folding stand with a Qur'an.
	var stand := Joinery.stamp(w, "rehal", Vector3(-23.6, 0.03, -12.6), PI, func(q: Node3D) -> void: Joinery.rehal(q))
	stand.set_meta("inside", true)
	stand.add_to_group("rehal")  # One can read here: quran.gd.

static func _bedroom(w: Node3D) -> void:
	w.set_meta("bed", {"edge": Vector3(-23.62, 0.03, -18.55), "middle": Vector3(-24.1, 0.03, -18.55), "out": PI / 2.0, "feet": 0.0})
	Furnish.put(w, "bedSingle", Vector3(-24.1, 0.03, -18.75), 0.0, 1.25, {"carpet": "4f7a8c"})
	var night := Furnish.put(w, "cabinetBedDrawerTable", Vector3(-23.05, 0.03, -19.6), 0.0, 0.5)
	Interiors.on(night, "table_lamp", Vector2(-0.06, -0.05), 0.0, 1)
	Interiors.on(night, "alarm_clock", Vector2(0.15, 0.06), 0.1, 0)
	Furnish.put(w, "rugRounded", Vector3(-21.7, 0.032, -17.0), 0.0, 2.0, {"carpet": "d9c48f", "carpetDarker": "4f7a8c"}, false)
	var desk := Furnish.put(w, "desk", Vector3(-21.0, 0.03, -19.5), 0.0, 1.3)
	Furnish.put(w, "chairDesk", Vector3(-21.35, 0.03, -18.75), PI * 0.9, 0.52, {"carpet": "d0a24a"}, false)
	Interiors.on(desk, "desk_lamp", Vector2(-0.45, -0.18), 0.5, 1)
	Interiors.on(desk, "book", Vector2(-0.2, -0.18), 0.2, 2)
	Interiors.on(desk, "notebook", Vector2(0.05, 0.1), 0.15, 0)
	Interiors.on(desk, "pens", Vector2(0.42, -0.15))
	var case := Furnish.put(w, "bookcaseOpen", Vector3(-24.65, 0.03, -15.0), PI / 2.0, 0.75, {}, true, 1.6)
	Interiors.library(case, case.get_meta("size"), 3)
	Interiors.on(case, "teddy", Vector2(0.1, 0.02), 0.2, 0)
	Interiors.single(w, "football", Transform3D(Basis(), Vector3(-23.9, 0.031, -15.4)))
	Interiors.hang(w, "stars", Vector3(-22.4, 1.8, -14.58), PI, 0.85, 1)
	Interiors.hang(w, "sea", Vector3(-17.68, 1.8, -17.2), -PI / 2.0, 0.9)

static func _kitchen(w: Node3D) -> void:
	var z := -19.42
	var green := {"wood": "7f9a86", "woodDark": "5d7565"}
	var run := []
	for i in 5:
		var x := -17.0 + i * 0.93
		run.append(Furnish.put(w, ["kitchenCabinetDrawer", "kitchenSink", "kitchenCabinet", "kitchenStove", "kitchenCabinetDrawer"][i], Vector3(x, 0.03, z), 0.0, 0.93, green))
	for i in 5:
		if i in [0, 1]:
			Furnish.put(w, "kitchenCabinetUpper", Vector3(-17.0 + i * 0.93, 1.6, -19.66), 0.0, 0.93, green, false)
	Furnish.put(w, "hoodModern", Vector3(-14.21, 1.75, -19.6), 0.0, 0.8, {}, false)
	Interiors.on(run[4], "microwave", Vector2(0, -0.06), 0.0, 0)
	Interiors.on(run[2], "toaster", Vector2(0.1, -0.12), 0.1, 0)
	Interiors.single(w, "pots", Transform3D(Basis(), Vector3(-14.35, 0.03 + Interiors.top_of(run[3], Vector2(-0.14, -0.08)), -19.5)))
	for i in 3:
		Interiors.on(run[0], "kitchen_jar", Vector2(-0.33 + i * 0.125, -0.2), i * 0.2, i)
	Interiors.on(run[0], "cutting_board", Vector2(0.24, 0.05), 0.1)
	var table := Furnish.put(w, "table", Vector3(-15.9, 0.03, -16.5), 0.0, 1.5, {}, true, 0.74)
	for c: Array in [[-16.3, -17.25, 0.0], [-15.5, -17.25, 0.0], [-16.3, -15.75, PI], [-15.5, -15.75, PI]]:
		w.seats.append({"pos": Vector3(c[0], 0.03, c[1]), "yaw": c[2], "high": 0.47})
		Furnish.put(w, "chairCushion", Vector3(c[0], 0.03, c[1]), c[2], 0.42, {"carpet": "b5552e"}, false, 0.95)
	Interiors.on(table, "fruit_bowl", Vector2(0, 0.05), 0.5, 1)
	for x: float in [-0.45, 0.45]:
		Interiors.on(table, "plates", Vector2(x, -0.25))
		Interiors.on(table, "mug", Vector2(x + 0.2, -0.12), x, 1)
	Furnish.put(w, "trashcan", Vector3(-12.6, 0.03, -19.55), 0.0, 0.32)
	Furnish.put(w, "plantSmall1", Vector3(-15.42, 0.03 + Interiors.top_of(run[2], Vector2(-0.28, -0.24)), -19.66), 0.0, 0.16, {}, false)
	Interiors.on(Furnish.put(w, "sideTable", Vector3(-11.45, 0.03, -15.3), -PI / 2.0, 0.9, {}, true, 0.82), "radio", Vector2(0, -0.05))

## The toilet faces east, neither towards nor away from the qibla.
static func _bathroom(w: Node3D) -> void:
	var glaze := Color("cfe0df")
	for t: Array in [[Vector3(-9.0, 0.7, -19.875), 0.0, 3.74], [Vector3(-9.0, 0.7, -15.85), PI, 3.74], [Vector3(-7.125, 0.7, -17.87), -PI / 2.0, 3.98]]:
		Joinery.stamp(w, "home tiles %s" % t[2], t[0], t[1], func(d: Node3D) -> void: Joinery.Indoor.model(d, "tile_panel", [glaze], Vector3.ZERO, 0.0, Vector3(t[2], 1.4, 2)))
	# A low tap with a stool, between the shower and the toilet.
	w.home_tap = preload("res://scripts/world/masjid.gd").tap(w, Vector3(-7.17, 0.03, -17.85))
	w.home_tap["home"] = true
	Joinery.stamp(w, "home drain", Vector3(-7.5, 0.034, -17.85), 0.0, func(d: Node3D) -> void: Joinery.Indoor.model(d, "drain", []))
	Furnish.put(w, "bathroomSink", Vector3(-8.9, 0.03, -19.55), 0.0, 0.7, {}, true, 0.98)
	Joinery.stamp(w, "home mirror", Vector3(-8.9, 1.75, -19.875), 0.0, func(d: Node3D) -> void: Joinery.Indoor.model(d, "wall_mirror", []))
	Furnish.put(w, "toilet", Vector3(-7.55, 0.03, -16.45), -PI / 2.0, 0.5, {}, true, 0.8)
	var wet := Vector3(-7.71, 0.03, -19.34)
	Joinery.stamp(w, "shower", wet, 0.0, func(d: Node3D) -> void: Joinery.Indoor.model(d, "shower", []))
	w.pane(Transform3D(Basis(Vector3.UP, PI / 2.0), wet + Vector3(-0.563, 1.05, 0.0)), Vector3(0.94, 1.90, 0.012))
	Furnish.put(w, "washer", Vector3(-10.45, 0.03, -19.5), 0.0, 0.7, {}, true, 0.85)
	Joinery.stamp(w, "home towels", Vector3(-9.45, 1.4, -15.84), PI, func(d: Node3D) -> void: Joinery.Indoor.model(d, "towel_rail", [TILE, Color("d0a24a")]))
	Joinery.stamp(w, "home bath mat", Vector3(-8.9, 0.034, -18.9), 0.0, func(d: Node3D) -> void: Joinery.Indoor.model(d, "doormat", [Color("f1eee6")], Vector3.ZERO, 0.0, Vector3(0.9, 1, 1)))
