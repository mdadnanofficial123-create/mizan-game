extends RefCounted
## Doors, and the simple shapes for the objects in data/props.json.

const Kit := preload("res://scripts/world/kit.gd")
const Joinery := preload("res://scripts/world/joinery.gd")
const Door := preload("res://scripts/world/door.gd")
const Prop := preload("res://scripts/world/prop.gd")

static func door(world: Node3D, id: String, pos: Vector3, width: float, height: float, count: int, m: Material, open := false, auto := false, yaw := 0.0) -> void:
	var d := Door.new()
	d.position = pos
	d.rotation.y = yaw
	world.add_child(d)
	d.setup(id, width, height, count, m, open, auto)
	world.doors[id] = d

static func glass() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.62, 0.8, 0.86, 0.35)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.08
	return m

static func build(world: Node3D) -> void:
	var data: Dictionary = GameState.load_json("res://data/props.json")
	for id: String in data:
		var p := Prop.new()
		world.add_child(p)
		p.setup(id, data[id])
		world.props[id] = p
	var white := Kit.mat(Color("f2f2ee"), 0.4)
	var wood := Kit.mat(Color("8a6748"))
	var dark := Kit.mat(Color("23272c"), 0.3)
	# Doors.
	door(world, "door_home", Vector3(-14, 0, -9), 1.4, 2.4, 1, Kit.mat(Color("1f7a78"), 0.6))
	door(world, "door_bedroom", Vector3(-19.95, 0, -14.5), 1.3, 2.4, 1, wood)
	door(world, "door_bathroom", Vector3(-11, 0, -17.85), 1.1, 2.4, 1, wood, false, false, PI / 2.0)
	world.doors["door_bathroom"].radius = 1.1
	door(world, "door_masjid", Vector3(19, 0, -11.5), 3.0, 3.2, 2, glass(), true)
	door(world, "door_shop", Vector3(13, 0, 7.5), 2.0, 2.6, 2, glass(), false, true)
	for x: float in [14.2, 23.8]:
		world.pane(Transform3D(Basis.IDENTITY, Vector3(x, 1.6, -11.5)), Vector3(2.6, 3.2, 0.06), "masjid")
	for x: float in [9.9, 16.1]:
		world.pane(Transform3D(Basis.IDENTITY, Vector3(x, 1.65, 7.5)), Vector3(2.6, 1.9, 0.1), "shop")
	_shelf(world, Vector3(-24.65, 0, -13.3), Vector3(0.4, 1.8, 1.3))
	_fridge(world, white)
	_wardrobe(world, wood)
	# Shop.
	Kit.box(world, Vector3(0.7, 2.0, 1.7), Vector3(8.5, 1.0, 9.6), Kit.mat(Color("3d86b3"), 0.4), true)
	Kit.box(world, Vector3(0.04, 1.6, 1.5), Vector3(8.87, 1.05, 9.6), Kit.mat(Color("cfe8ee"), 0.15, false, 0.35))
	for row in 4:
		Kit.box(world, Vector3(0.12, 0.02, 1.46), Vector3(8.92, 0.33 + row * 0.4, 9.6), Kit.mat(Color("f4f3ee")))
		for i in 11:
			_bottle(world, Vector3(8.93, 0.34 + row * 0.4, 8.95 + i * 0.13), [Color("e08a2e"), Color("c2453c"), Color("cfe6ee"), Color("6f9a45")][(i / 3 + row) % 4], 0.26)
	Kit.box(world, Vector3(0.3, 0.02, 0.22), Vector3(16.1, 1.01, 10.0), Kit.mat(Color("fbf7ea")))
	Kit.put(world, Kit.lathe([Vector2(0.09, 0), Vector2(0.09, 0.16), Vector2(0, 0.16)], 12), Kit.mat(Color("d9a441"), 0.4), Vector3(16.1, 1.0, 10.35))
	# Masjid.
	_shelf(world, Vector3(26.2, 0, -19.0), Vector3(0.4, 1.8, 1.8))
	world.props["swing"].lid = world.swings[0]
	# Light switches.
	for at: Array in [["light_living", Vector3(-11.7, 1.2, -9.14)], ["light_bedroom", Vector3(-18.4, 1.2, -14.6)], ["light_kitchen", Vector3(-16.3, 1.2, -14.6)], ["light_bathroom", Vector3(-10.84, 1.2, -16.4)], ["light_masjid", Vector3(21.6, 1.2, -11.67)]]:
		Kit.box(world, Vector3(0.1, 0.14, 0.03), at[1], white)
		world.props[at[0]].lamps.assign(world.room_lights[at[0]])

## A case for copies of the Qur'an along a side wall. `size` is depth, height, length.
static func _shelf(world: Node3D, pos: Vector3, size: Vector3) -> void:
	var out := signf(-pos.x) if pos.x > 0.0 else 1.0
	var n := Joinery.stamp(world, "quran case %s" % size, pos + Vector3(0, 0.03, 0), out * PI / 2.0, func(q: Node3D) -> void: Joinery.quran_case(q, Vector3(size.z, size.y + 0.15, size.x)))
	n.set_meta("inside", true)

## A hollow cabinet with a hinged front that `scripts/props.gd` swings open.
static func _cupboard(world: Node3D, id: String, pos: Vector3, size: Vector3, m: Material, inside: Material) -> Node3D:
	Kit.block(world, size + Vector3(0, 0, 0.12), pos + Vector3(0, size.y / 2.0, 0.06))  # The door stands out in front.
	var t := 0.04
	for s: float in [-1.0, 1.0]:
		Kit.box(world, Vector3(t, size.y, size.z), pos + Vector3(s * (size.x - t) / 2.0, size.y / 2.0, 0), m)
		Kit.box(world, Vector3(0.006, size.y - 0.1, size.z - 0.04), pos + Vector3(s * (size.x / 2.0 - t - 0.003), size.y / 2.0, 0), inside)
	for y: float in [t / 2.0 + 0.04, size.y - t / 2.0]:
		Kit.box(world, Vector3(size.x, t, size.z), pos + Vector3(0, y, 0), m)
	Kit.box(world, Vector3(size.x - t, size.y, t), pos + Vector3(0, size.y / 2.0, -size.z / 2.0 + t / 2.0), m)
	Kit.box(world, Vector3(size.x - t * 2, size.y - 0.1, 0.006), pos + Vector3(0, size.y / 2.0, -size.z / 2.0 + t + 0.003), inside)
	var lid := Node3D.new()
	lid.position = pos + Vector3(-size.x / 2.0, 0, size.z / 2.0 + 0.03)
	world.add_child(lid)
	Joinery.stamp(lid, "cupboard door %s" % id, Vector3(size.x / 2.0, size.y / 2.0, 0), 0.0, func(q: Node3D) -> void: _door(q, id, Vector2(size.x, size.y - 0.04), (m as StandardMaterial3D).albedo_color))
	Kit.box(lid, Vector3(size.x - 0.08, size.y - 0.14, 0.01), Vector3(size.x / 2.0, size.y / 2.0, -0.03), inside)
	world.props[id].lid = lid
	world.props[id].lid_angle = -1.9
	return lid

## The front of a cupboard, round the middle of the door.
static func _door(q: Node3D, id: String, s: Vector2, c: Color) -> void:
	Joinery._box(q, Vector3(s.x, s.y, 0.03), Vector3(0, 0, -0.01), c, 0.4, 0 if id == "fridge" else 4)
	if id == "fridge":
		for k: Vector2 in [Vector2(-s.y / 2.0, s.y * 0.13), Vector2(s.y * 0.137, s.y / 2.0)]:
			Joinery.cushion(q, Vector3(s.x, k.y - k.x, 0.07), Vector3(0, (k.x + k.y) / 2.0, 0.025), c, 0.16, 0)
		for k: Vector2 in [Vector2(-0.35, 0.10), Vector2(0.32, 0.62)]:
			Kit.limb(q, Vector3(s.x * 0.41, k.x, 0.085), Vector3(s.x * 0.41, k.y, 0.085), 0.012, 0.012, Kit.mat(Joinery.STEEL, 0.2), 8)
			for y: float in [k.x + 0.03, k.y - 0.03]:
				Kit.limb(q, Vector3(s.x * 0.41, y, 0.04), Vector3(s.x * 0.41, y, 0.085), 0.008, 0.008, Kit.mat(Joinery.STEEL, 0.2), 8)
		for k in 5:  # Notes and drawings under magnets.
			Joinery._box(q, Vector3(0.09, 0.09 + 0.04 * (k % 2), 0.002), Vector3(-0.3 + k * 0.12, 0.42 + 0.12 * (k % 2), 0.062), [Color("f4e08a"), Color("f6f2e6"), Color("bcd7e0"), Color("e3a9a0"), Color("cfe0b8")][k], 0.9, 0).rotation.z = (k - 2) * 0.06
		return
	var doors := 2 if s.x > 1.0 else 1
	for i in doors:
		var w := s.x / doors
		var x := (i - (doors - 1) / 2.0) * w
		Joinery.front(q, Vector2(w - 0.01, s.y * 0.60), Vector3(x, s.y * 0.19, 0.015), c, "right" if i == 0 else "left", Joinery.BRASS)
		Joinery.front(q, Vector2(w - 0.01, s.y * 0.36), Vector3(x, -s.y * 0.31, 0.015), c, "")

static func _bottle(parent: Node, pos: Vector3, color: Color, h := 0.24) -> void:
	Kit.put(parent, Kit.lathe([Vector2(0, 0), Vector2(0.045, 0), Vector2(0.045, h * 0.78), Vector2(0.026, h * 0.92), Vector2(0.026, h)], 9), Kit.mat(color, 0.25), pos)
	Kit.put(parent, Kit.lathe([Vector2(0.03, 0), Vector2(0.03, 0.025), Vector2(0, 0.02)], 8), Kit.mat(Color("f4f3ee")), pos + Vector3(0, h, 0))

static func _carton(parent: Node, pos: Vector3, color: Color) -> void:
	Kit.box(parent, Vector3(0.08, 0.2, 0.08), pos + Vector3(0, 0.1, 0), Kit.mat(Color("f7f6f1")))
	Kit.box(parent, Vector3(0.082, 0.09, 0.082), pos + Vector3(0, 0.08, 0), Kit.mat(color))

static func _bowl(parent: Node, pos: Vector3, r: float, color: Color, fill: Color) -> void:
	Kit.put(parent, Kit.lathe([Vector2(0, 0), Vector2(r * 0.5, 0), Vector2(r, r * 0.6), Vector2(r * 0.92, r * 0.6), Vector2(0, r * 0.45)], 12), Kit.mat(color, 0.4), pos)
	Kit.blob(parent, pos + Vector3(0, r * 0.5, 0), Vector3(r * 0.85, r * 0.3, r * 0.85), Kit.mat(fill), 9, 0.06)

static func _fridge(world: Node3D, white: Material) -> void:
	var c := Vector3(-11.72, 0.02, -19.42)
	var lid := _cupboard(world, "fridge", c, Vector3(0.95, 1.95, 0.78), white, Kit.mat(Color("e9f1f3"), 0.4))
	var shelf := Kit.mat(Color(0.75, 0.88, 0.93), 0.15)
	for y: float in [0.5, 0.88, 1.24, 1.58]:
		Kit.box(world, Vector3(0.86, 0.015, 0.6), c + Vector3(0, y, 0.0), shelf)
	Kit.box(world, Vector3(0.84, 0.26, 0.5), c + Vector3(0, 0.24, 0.02), Kit.mat(Color("c9dfe4"), 0.2))
	for i in 7:
		Kit.blob(world, c + Vector3(-0.32 + i * 0.105, 0.4, 0.05 + 0.08 * (i % 2)), Vector3(0.055, 0.055, 0.055), Kit.mat([Color("c2453c"), Color("6f9a45"), Color("e08a2e")][i % 3]), 8)
	_bowl(world, c + Vector3(-0.22, 0.51, 0.05), 0.15, Color("3f6f8c"), Color("f1ead2"))
	_bowl(world, c + Vector3(0.2, 0.51, 0.0), 0.13, Color("d9d3c4"), Color("b5552e"))
	for i in 6:
		Kit.blob(world, c + Vector3(-0.32 + (i % 3) * 0.075, 0.93, 0.02 + (i / 3) * 0.08), Vector3(0.028, 0.037, 0.028), Kit.mat(Color("ead3b0")), 7)
	Kit.box(world, Vector3(0.26, 0.04, 0.18), c + Vector3(-0.245, 0.905, 0.06), Kit.mat(Color("8d9499")))
	_carton(world, c + Vector3(0.05, 0.89, 0.05), Color("3d86b3"))
	_carton(world, c + Vector3(0.16, 0.89, 0.08), Color("3d86b3"))
	Kit.put(world, Kit.lathe([Vector2(0, 0), Vector2(0.075, 0), Vector2(0.075, 0.05), Vector2(0, 0.05)], 14), Kit.mat(Color("eec85e")), c + Vector3(0.32, 0.89, 0.05))
	_bowl(world, c + Vector3(-0.2, 1.25, 0.04), 0.14, Color("e9e2cf"), Color("7a3b24"))
	for i in 3:
		Kit.put(world, Kit.lathe([Vector2(0, 0), Vector2(0.05, 0), Vector2(0.05, 0.11), Vector2(0, 0.12)], 10), Kit.mat([Color("a3263b"), Color("6f8f4a"), Color("f1ead2")][i], 0.3), c + Vector3(0.06 + i * 0.13, 1.25, 0.05))
	for i in 3:
		_bottle(world, c + Vector3(-0.3 + i * 0.12, 1.59, 0.05), [Color("e08a2e"), Color("cfe6ee"), Color("f1ead2")][i], 0.2)
	for y: float in [0.45, 1.05]:
		Kit.box(lid, Vector3(0.8, 0.07, 0.1), Vector3(0.475, y, -0.09), shelf)
	for i in 5:
		_bottle(lid, Vector3(0.17 + i * 0.145, 0.46, -0.09), [Color("e9e4d6"), Color("e08a2e"), Color("6f9a45"), Color("cfe6ee"), Color("e08a2e")][i], 0.2)
	for i in 4:
		_carton(lid, Vector3(0.2 + i * 0.17, 1.06, -0.09), [Color("d9a441"), Color("6f9a45"), Color("c2453c"), Color("3d86b3")][i])
	var glow := OmniLight3D.new()
	glow.position = c + Vector3(0, 1.75, 0.2)
	glow.omni_range = 2.0
	glow.light_energy = 0.55
	glow.light_color = Color("eef6ff")
	glow.visible = false
	world.add_child(glow)
	world.props["fridge"].glow = glow

static func _wardrobe(world: Node3D, wood: Material) -> void:
	var c := Vector3(-18.5, 0.02, -19.52)
	_cupboard(world, "wardrobe", c, Vector3(1.4, 2.15, 0.65), wood, Kit.mat(Color("c9a77d")))
	Kit.limb(world, c + Vector3(-0.64, 1.85, 0), c + Vector3(0.64, 1.85, 0), 0.015, 0.015, Kit.mat(Color("c9ced2"), 0.3), 6)
	for i in 7:
		var cloth := Kit.mat([Color("f1eee6"), Color("3f6f8c"), Color("1f7a78"), Color("d9a441"), Color("8c3b3b"), Color("5d6b4c"), Color("e9dcc6")][i])
		var x := -0.52 + i * 0.17
		Kit.box(world, Vector3(0.05, 1.0 if i in [0, 2, 6] else 0.65, 0.4), c + Vector3(x, 1.28 if i in [0, 2, 6] else 1.45, 0.02), cloth)
		Kit.box(world, Vector3(0.045, 0.12, 0.2), c + Vector3(x, 1.8, 0.02), cloth)
	for i in 3:
		Kit.box(world, Vector3(0.34, 0.09, 0.36), c + Vector3(-0.4, 0.13 + i * 0.09, 0.02), Kit.mat([Color("3f6f8c"), Color("e9dcc6"), Color("8c3b3b")][i]))
	for x: float in [0.1, 0.24, 0.42, 0.56]:
		Kit.box(world, Vector3(0.1, 0.08, 0.26), c + Vector3(x, 0.12, 0.05), Kit.mat(Color("6b452b") if x < 0.3 else Color("23272c")))
