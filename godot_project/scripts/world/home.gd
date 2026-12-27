extends RefCounted
## The family's ground-floor flat: living room and prayer corner in front, bedroom, kitchen and
## bathroom behind, and three floors of neighbours above.

const Kit := preload("res://scripts/world/kit.gd")
const Joinery := preload("res://scripts/world/joinery.gd")
const Furnish := preload("res://scripts/world/furnish.gd")
const TvScreen := preload("res://scripts/world/tv_screen.gd")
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
	w._flat(Vector2(14, 11), Vector3(-18, 0, -14.5), Color("b08d68"), 0.03)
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
	w._flat(Vector2(3.8, 4.1), Vector3(-9, 0, -17.9), Color("9dbcc0"), 0.034)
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
			Kit.box(w, Vector3(part.y, 0.1, 0.02), Vector3(part.x, 0.08, z), Kit.mat(Color("d9cfbd")))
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
	var frame := Kit.mat(Color("f7f5ee"))
	# Outside it is a window like all others of the city.
	w.panes.append(Transform3D(n.basis.scaled_local(Vector3(width / 1.4, 1.3 / 1.5, 1.0)), pos + n.basis * Vector3(0, 0, 0.145)))
	w.pane_looks.append([1, Color("cfc6b6"), true])
	Kit.box(n, Vector3(width, 1.3, 0.02), Vector3(0, 0, -0.135), w.day_glass())
	for z: float in [-0.15]:
		for y: float in [-0.68, 0.68]:
			Kit.box(n, Vector3(width + 0.16, 0.08, 0.06), Vector3(0, y, z), frame)
		for x: float in [-width / 2.0 - 0.04, 0.0, width / 2.0 + 0.04]:
			Kit.box(n, Vector3(0.06, 1.3, 0.05), Vector3(x, 0, z), frame)
	if curtains:
		var q := Joinery.stamp(n, "home curtains %s" % width, Vector3(0, 0.88, -0.16), PI, func(d: Node3D) -> void: Joinery.curtains(d, width, 1.86, Color("c9a56a")))
		q.set_meta("inside", true)

## A framed picture or line of writing on a wall. `yaw` turns +Z to face the room.
static func frame(w: Node3D, pos: Vector3, yaw: float, size: Vector2, back: Color, text := "", kind := "") -> void:
	var n := Node3D.new()
	n.position = pos
	n.rotation.y = yaw
	w.add_child(n)
	if kind == "hills":
		var what: String = ["hills", "sea", "flowers"][absi(int(pos.x * 3.0 + pos.z * 5.0)) % 3]
		n.set_meta("inside", true)
		Joinery.picture(n, size, what)
		return
	Kit.box(n, Vector3(size.x + 0.08, size.y + 0.08, 0.03), Vector3.ZERO, Kit.mat(Color("6f4d34")))
	Kit.box(n, Vector3(size.x, size.y, 0.032), Vector3(0, 0, 0.003), Kit.mat(back))
	if text != "":
		var l := Label3D.new()
		l.text = text
		l.font_size = 64
		l.pixel_size = size.y / 150.0
		l.modulate = Color("d9a441")
		l.outline_size = 0
		l.position.z = 0.022
		n.add_child(l)

static func _living(w: Node3D) -> void:
	Furnish.put(w, "rugRectangle", Vector3(-17.5, 0.032, -12.0), 0.0, 3.4, {"carpet": "8c3b3b", "carpetDarker": "d3b98a"}, false)
	Furnish.put(w, "loungeSofa", Vector3(-17.4, 0.03, -13.88), 0.0, 2.4)
	for x: float in [-0.55, 0.55]:
		w.seats.append({"pos": Vector3(-17.4 + x, 0.03, -13.72), "yaw": 0.0, "high": 0.44, "pose": "sofa"})
	Furnish.put(w, "loungeChair", Vector3(-20.3, 0.03, -11.0), PI * 0.62, 1.15)
	Furnish.put(w, "tableCoffee", Vector3(-17.5, 0.03, -12.1), 0.0, 1.2)
	Furnish.put(w, "books", Vector3(-17.75, 0.46, -12.1), 0.4, 0.26, {}, false)
	Kit.put(w, Kit.lathe([Vector2(0, 0), Vector2(0.09, 0.01), Vector2(0.17, 0.09), Vector2(0.15, 0.09), Vector2(0, 0.03)], 14), Kit.mat(TILE, 0.4), Vector3(-17.2, 0.45, -12.05))
	for i in 5:
		Kit.blob(w, Vector3(-17.2 + cos(i * 1.4) * 0.07, 0.53, -12.05 + sin(i * 1.4) * 0.07), Vector3(0.045, 0.045, 0.045), Kit.mat(Color("c2453c") if i % 2 == 0 else Color("7fa045")), 7)
	for x: float in [-18.1, -16.7]:
		Furnish.put(w, "pillow", Vector3(x, 0.56, -13.95), 0.15 * signf(x + 17.4), 0.42, {"carpet": "d0a24a"}, false)
	Furnish.put(w, "sideTable", Vector3(-15.85, 0.03, -14.1), 0.0, 0.6)
	Furnish.put(w, "lampRoundTable", Vector3(-15.85, 0.46, -14.1), 0.0, 0.26, {}, false)
	Furnish.put(w, "pottedPlant", Vector3(-24.5, 0.03, -9.6), 0.0, 0.5)
	Furnish.put(w, "coatRackStanding", Vector3(-11.5, 0.03, -10.1), 0.0, 0.5, {}, true, 1.7)
	Furnish.put(w, "rugDoormat", Vector3(-14, 0.032, -9.7), 0.0, 1.0, {"wood": "6d5a45"}, false)
	# Television.
	Furnish.put(w, "cabinetTelevision", Vector3(-17.5, 0.03, -9.45), PI, 1.9, {}, true, 0.55)
	Furnish.put(w, "speaker", Vector3(-18.8, 0.03, -9.4), PI, 0.24, {}, true, 0.95)
	var dark := Kit.mat(Color("17191c"), 0.25)
	Kit.box(w, Vector3(1.62, 0.95, 0.05), Vector3(-17.5, 1.16, -9.38), dark)
	Kit.box(w, Vector3(0.5, 0.03, 0.22), Vector3(-17.5, 0.6, -9.42), dark)
	Kit.box(w, Vector3(0.08, 0.12, 0.05), Vector3(-17.5, 0.65, -9.38), dark)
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
	var screen := Kit.put(w, quad, dark, Vector3(-17.5, 1.17, -9.41))
	screen.rotation.y = PI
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
	clock.position = Vector3(-11.14, 2.05, -12.3)
	clock.rotation.y = -PI / 2.0
	w.add_child(clock)
	frame(w, Vector3(-18.0, 1.9, -14.4), 0.0, Vector2(0.9, 0.6), Color("bcd7e0"), "", "hills")
	frame(w, Vector3(-16.8, 1.95, -14.4), 0.0, Vector2(0.45, 0.6), Color("efe4d0"), "", "hills")
	frame(w, Vector3(-11.14, 1.75, -13.6), -PI / 2.0, Vector2(0.6, 0.45), Color("d9c7a8"), "", "hills")

static func _prayer_corner(w: Node3D) -> void:
	for x: float in [-22.5, -21.35]:
		w._flat(Vector2(0.85, 1.45), Vector3(x, 0, -11.6), TILE if x < -22.0 else Color("7c2f3d"), 0.045)
		w._flat(Vector2(0.72, 0.05), Vector3(x, 0, -12.2), Color("d9a441"), 0.048)
		w._flat(Vector2(0.72, 0.05), Vector3(x, 0, -11.0), Color("d9a441"), 0.048)
		Kit.put(w, Kit.extrude(PackedVector2Array([Vector2(-0.24, 0), Vector2(0.24, 0), Vector2(0.24, 0.5), Vector2(0, 0.78), Vector2(-0.24, 0.5)]), 0.006), Kit.mat(Color("d9c48f")), Vector3(x, 0.046, -11.35)).rotation.x = -PI / 2.0
	frame(w, Vector3(-22.4, 1.9, -14.4), 0.0, Vector2(1.5, 0.55), Color("1b2a3a"), "بِسْمِ اللَّهِ")
	# Folding stand with a Qur'an.
	var stand := Joinery.stamp(w, "rehal", Vector3(-23.6, 0.03, -12.6), PI, func(q: Node3D) -> void: Joinery.rehal(q))
	stand.set_meta("inside", true)

static func _bedroom(w: Node3D) -> void:
	w.set_meta("bed", {"edge": Vector3(-23.62, 0.03, -18.55), "middle": Vector3(-24.1, 0.03, -18.55), "out": PI / 2.0, "feet": 0.0})
	Furnish.put(w, "bedSingle", Vector3(-24.1, 0.03, -18.75), 0.0, 1.25, {"carpet": "4f7a8c"})
	Furnish.put(w, "cabinetBedDrawerTable", Vector3(-23.05, 0.03, -19.6), 0.0, 0.5)
	Furnish.put(w, "lampRoundTable", Vector3(-23.05, 0.52, -19.6), 0.0, 0.24, {}, false)
	Furnish.put(w, "rugRounded", Vector3(-21.7, 0.032, -17.0), 0.0, 2.0, {"carpet": "d9c48f", "carpetDarker": "4f7a8c"}, false)
	Furnish.put(w, "desk", Vector3(-21.0, 0.03, -19.5), 0.0, 1.3)
	Furnish.put(w, "chairDesk", Vector3(-21.35, 0.03, -18.75), PI * 0.9, 0.52, {"carpet": "d0a24a"}, false)
	Furnish.put(w, "books", Vector3(-21.35, 0.71, -19.55), 0.2, 0.3, {}, false)
	Kit.box(w, Vector3(0.28, 0.012, 0.2), Vector3(-20.85, 0.715, -19.4), Kit.mat(Color("fbf7ea"))).rotation.y = 0.2
	Kit.limb(w, Vector3(-20.65, 0.725, -19.4), Vector3(-20.6, 0.725, -19.25), 0.007, 0.007, Kit.mat(Color("d9a441")), 5)
	Furnish.put(w, "bookcaseOpen", Vector3(-24.65, 0.03, -15.0), PI / 2.0, 0.75, {}, true, 1.6)
	Furnish.put(w, "bear", Vector3(-24.6, 1.02, -15.0), PI / 2.0, 0.3, {}, false)
	Furnish.put(w, "books", Vector3(-24.6, 0.55, -15.0), PI / 2.0, 0.3, {}, false)
	Kit.blob(w, Vector3(-23.9, 0.14, -15.4), Vector3.ONE * 0.11, Kit.mat(Color("f3f1ea")), 10)
	frame(w, Vector3(-22.4, 1.8, -14.6), PI, Vector2(0.8, 0.55), Color("f0d9a8"), "", "hills")
	frame(w, Vector3(-17.7, 1.8, -17.2), -PI / 2.0, Vector2(0.9, 0.6), Color("a9d3df"), "", "hills")

static func _kitchen(w: Node3D) -> void:
	var z := -19.42
	var green := {"wood": "7f9a86", "woodDark": "5d7565"}
	for i in 5:
		var x := -17.0 + i * 0.93
		Furnish.put(w, ["kitchenCabinetDrawer", "kitchenSink", "kitchenCabinet", "kitchenStove", "kitchenCabinetDrawer"][i], Vector3(x, 0.03, z), 0.0, 0.93, green)
	for i in 5:
		if i in [0, 1]:
			Furnish.put(w, "kitchenCabinetUpper", Vector3(-17.0 + i * 0.93, 1.6, -19.66), 0.0, 0.93, green, false)
	Furnish.put(w, "hoodModern", Vector3(-14.21, 1.75, -19.6), 0.0, 0.8, {}, false)
	Furnish.put(w, "kitchenMicrowave", Vector3(-13.28, 1.0, -19.5), 0.0, 0.55, {}, false)
	Furnish.put(w, "toaster", Vector3(-15.0, 1.0, -19.5), 0.1, 0.32, {}, false)
	var pot := Kit.mat(Color("8d2f2f"), 0.4)
	Kit.put(w, Kit.lathe([Vector2(0, 0), Vector2(0.14, 0), Vector2(0.14, 0.15), Vector2(0.15, 0.16), Vector2(0.03, 0.2), Vector2(0.03, 0.23), Vector2(0, 0.23)], 14), pot, Vector3(-14.35, 1.0, -19.5))
	for i in 3:
		Kit.put(w, Kit.lathe([Vector2(0, 0), Vector2(0.045, 0), Vector2(0.045, 0.14), Vector2(0, 0.15)], 10), Kit.mat([Color("b5552e"), Color("d0a24a"), Color("6f8f4a")][i], 0.5), Vector3(-17.3 + i * 0.13, 1.0, -19.65))
	Furnish.put(w, "table", Vector3(-15.9, 0.03, -16.5), 0.0, 1.5, {}, true, 0.74)
	for c: Array in [[-16.3, -17.25, 0.0], [-15.5, -17.25, 0.0], [-16.3, -15.75, PI], [-15.5, -15.75, PI]]:
		w.seats.append({"pos": Vector3(c[0], 0.03, c[1]), "yaw": c[2], "high": 0.47})
		Furnish.put(w, "chairCushion", Vector3(c[0], 0.03, c[1]), c[2], 0.42, {"carpet": "b5552e"}, false, 0.95)
	Kit.put(w, Kit.lathe([Vector2(0, 0), Vector2(0.1, 0), Vector2(0.2, 0.1), Vector2(0.18, 0.1), Vector2(0, 0.03)], 14), Kit.mat(Color("e9e2cf"), 0.4), Vector3(-15.9, 0.77, -16.5))
	for i in 5:
		Kit.blob(w, Vector3(-15.9 + cos(i * 1.3) * 0.08, 0.87, -16.5 + sin(i * 1.3) * 0.08), Vector3(0.05, 0.05, 0.05), Kit.mat(Color("e08a2e") if i % 2 == 0 else Color("e6c33a")), 8)
	for x: float in [-16.35, -15.45]:
		Kit.put(w, Kit.lathe([Vector2(0, 0), Vector2(0.12, 0), Vector2(0.13, 0.015), Vector2(0, 0.01)], 14), Kit.mat(Color("f4f3ee"), 0.4), Vector3(x, 0.77, -16.75))
	Furnish.put(w, "trashcan", Vector3(-12.6, 0.03, -19.55), 0.0, 0.32)
	Furnish.put(w, "plantSmall1", Vector3(-15.75, 1.04, -19.72), 0.0, 0.16, {}, false)
	Furnish.put(w, "radio", Vector3(-11.5, 0.86, -15.3), -PI / 2.0, 0.4, {}, false)
	Furnish.put(w, "sideTable", Vector3(-11.45, 0.03, -15.3), -PI / 2.0, 0.9, {}, true, 0.82)

## The toilet faces east, neither towards nor away from the qibla.
static func _bathroom(w: Node3D) -> void:
	var tiles := Kit.mat(Color("cfe0df"), 0.4)
	Kit.box(w, Vector3(3.74, 1.4, 0.03), Vector3(-9.0, 0.7, -19.86), tiles)
	Kit.box(w, Vector3(3.74, 1.4, 0.03), Vector3(-9.0, 0.7, -15.87), tiles)
	Kit.box(w, Vector3(0.03, 1.4, 3.98), Vector3(-7.14, 0.7, -17.87), tiles)
	# A low tap with a stool, between the shower and the toilet.
	w.home_tap = preload("res://scripts/world/masjid.gd").tap(w, Vector3(-7.17, 0.03, -17.85))
	w.home_tap["home"] = true
	Kit.box(w, Vector3(0.45, 0.012, 0.45), Vector3(-7.5, 0.036, -17.85), Kit.mat(Color("8fa3a6"), 0.4))
	for i in 5:
		Kit.box(w, Vector3(0.38, 0.012, 0.025), Vector3(-7.5, 0.042, -18.0 + i * 0.075), Kit.mat(Color("3b4046"), 0.4))
	Furnish.put(w, "bathroomSink", Vector3(-8.9, 0.03, -19.55), 0.0, 0.7, {}, true, 0.98)
	Kit.box(w, Vector3(0.75, 0.9, 0.03), Vector3(-8.9, 1.75, -19.84), Kit.mat(Color("d9e8ec"), 0.05))
	Furnish.put(w, "toilet", Vector3(-7.55, 0.03, -16.45), -PI / 2.0, 0.5, {}, true, 0.8)
	Furnish.put(w, "shower", Vector3(-7.75, 0.03, -19.25), 0.0, 1.15, {}, true, 2.1)
	Furnish.put(w, "washer", Vector3(-10.45, 0.03, -19.5), 0.0, 0.7, {}, true, 0.85)
	Kit.limb(w, Vector3(-10.0, 1.4, -15.95), Vector3(-8.9, 1.4, -15.95), 0.015, 0.015, Kit.mat(Color("c9ced2"), 0.3), 6)
	Kit.box(w, Vector3(0.45, 0.7, 0.03), Vector3(-9.7, 1.07, -15.97), Kit.mat(TILE))
	Kit.box(w, Vector3(0.45, 0.6, 0.03), Vector3(-9.2, 1.12, -15.97), Kit.mat(Color("d0a24a")))
	w._flat(Vector2(0.9, 0.55), Vector3(-8.9, 0, -18.9), Color("f1eee6"), 0.05)
