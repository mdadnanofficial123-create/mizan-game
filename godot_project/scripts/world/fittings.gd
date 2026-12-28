extends RefCounted
## Doors, and the simple shapes for the objects in data/props.json.

const Kit := preload("res://scripts/world/kit.gd")
const Joinery := preload("res://scripts/world/joinery.gd")
const Door := preload("res://scripts/world/door.gd")
const Prop := preload("res://scripts/world/prop.gd")
const Hinged := preload("res://scripts/world/hinged.gd")
const Fitted := preload("res://scripts/world/fitted.gd")
const Interiors := preload("res://scripts/world/interiors.gd")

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
## A cupboard from Blender: a hollow case and doors that hang on their hinges. All of it is solid, open or closed.
static func _cupboard(world: Node3D, id: String, at: Vector3, tones: Array, doors: Array) -> Node3D:
	Joinery.stamp(world, id + " case", at, 0.0, func(q: Node3D) -> void: Joinery.Indoor.model(q, id + "_case", tones))
	var all: Array[Node3D] = []
	for d: Array in doors:  # [model, hinge, how far it opens]
		var leaf := Hinged.new()
		leaf.position = at + d[1]
		leaf.wide = d[2]
		world.add_child(leaf)
		Joinery.stamp(leaf, "house leaf " + d[0], Vector3.ZERO, 0.0, func(q: Node3D) -> void: Joinery.Indoor.model(q, d[0], tones))
		Fitted.around(leaf, "leaf " + d[0], 0, 99.0, true)
		all.append(leaf)
	world.props[id].lid = all[0]
	world.props[id].leaves = all
	return all[0]

static func _bottle(parent: Node, pos: Vector3, color: Color, h := 0.24) -> void:
	Kit.put(parent, Kit.lathe([Vector2(0, 0), Vector2(0.045, 0), Vector2(0.045, h * 0.78), Vector2(0.026, h * 0.92), Vector2(0.026, h)], 9), Kit.mat(color, 0.25), pos)
	Kit.put(parent, Kit.lathe([Vector2(0.03, 0), Vector2(0.03, 0.025), Vector2(0, 0.02)], 8), Kit.mat(Color("f4f3ee")), pos + Vector3(0, h, 0))

static func _fridge(world: Node3D, white: Material) -> void:
	var c := Vector3(-11.72, 0.02, -19.42)
	var lid := _cupboard(world, "fridge", c, [(white as StandardMaterial3D).albedo_color], [["fridge_top", Vector3(-0.465, 0, 0.315), -1.9], ["fridge_low", Vector3(-0.465, 0, 0.315), -1.9]])
	world.props["fridge"].leaves.resize(1)  # The freezer stays shut.
	# What is in it are the goods of the shops, on four shelves and in the door.
	for g: Array in [["tomato", -0.30, 0.67, -0.02], ["cucumber", -0.12, 0.67, -0.05], ["carrot", 0.12, 0.67, -0.05], ["apple", 0.30, 0.67, 0.02],
		["pots", -0.24, 0.906, -0.08], ["eggs", 0.10, 0.906, 0.02], ["cheese", 0.31, 0.906, 0.0], ["butter", 0.10, 0.906, -0.18],
		["chicken_rice", -0.25, 1.246, -0.05], ["yogurt", 0.02, 1.246, 0.05], ["yogurt", 0.12, 1.246, 0.06], ["jam", 0.24, 1.246, 0.0], ["pickles", 0.35, 1.246, 0.0], ["salad", 0.05, 1.246, -0.17],
		["dates", -0.30, 1.586, 0.0], ["date_cake", -0.05, 1.586, -0.04], ["lemon", 0.22, 1.586, 0.0], ["honey", 0.36, 1.586, 0.02]]:
		_keep(world, "fridge", g[0], world, c + Vector3(g[1], g[2], g[3]))
	for g: Array in [["milk", 0.20, 0.745], ["milk", 0.30, 0.745], ["juice", 0.42, 0.745], ["water_bottle", 0.54, 0.745], ["cola", 0.65, 0.745], ["vinegar", 0.76, 0.745],
		["soda", 0.22, 1.125], ["soda", 0.32, 1.125], ["tomato_tin", 0.44, 1.125], ["honey", 0.56, 1.125], ["jam", 0.68, 1.125], ["butter", 0.30, 1.505], ["spices", 0.45, 1.505], ["spices", 0.52, 1.505], ["salt", 0.66, 1.505]]:
		_keep(world, "fridge", g[0], lid, Vector3(g[1], g[2], -0.043))
	var glow := OmniLight3D.new()
	glow.position = c + Vector3(0, 1.82, 0.0)
	glow.omni_range = 2.0
	glow.light_energy = 0.55
	glow.light_color = Color("eef6ff")
	glow.visible = false
	world.add_child(glow)
	world.props["fridge"].glow = glow

static func _wardrobe(world: Node3D, wood: Material) -> void:
	var c := Vector3(-18.92, 0.02, -19.52)  # So far from the corner that both doors open without meeting the wall.
	_cupboard(world, "wardrobe", c, [(wood as StandardMaterial3D).albedo_color, Color("c9a77d")], [["wardrobe_right", Vector3(0.682, 0, 0.285), 1.85], ["wardrobe_left", Vector3(-0.682, 0, 0.285), -1.85]])
	var hung := Joinery.stamp(world, "house clothes", c, 0.0, func(q: Node3D) -> void: Joinery.Indoor.model(q, "wardrobe_clothes", [Color("3f6f8c"), Color("e9dcc6"), Color("8c3b3b")]))
	hung.visible = false
	world.props["wardrobe"].inside.append(hung)
	for g: Array in [["shirt", -0.48, 0.14], ["shirt", -0.48, 0.195], ["towels", -0.20, 0.14], ["shoes", 0.08, 0.14], ["trainers", 0.32, 0.14], ["slippers", 0.54, 0.14], ["cap", -0.45, 1.882], ["scarf", -0.15, 1.882], ["cushion", 0.35, 1.882]]:
		_keep(world, "wardrobe", g[0], world, c + Vector3(g[1], g[2], 0.0))

## A thing that stands in a cupboard. Behind closed doors it is not drawn, and nobody can reach it.
static func _keep(world: Node3D, id: String, what: String, on: Node3D, at: Vector3) -> void:
	var n := Interiors.single(on, what, Transform3D(Basis(), at), 25.0)
	n.visible = false
	world.props[id].inside.append(n)

