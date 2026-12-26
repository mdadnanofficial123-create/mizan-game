extends RefCounted
## Doors, and the simple shapes for the objects in data/props.json.

const Kit := preload("res://scripts/world/kit.gd")
const Door := preload("res://scripts/world/door.gd")
const Prop := preload("res://scripts/world/prop.gd")

static func door(world: Node3D, id: String, pos: Vector3, width: float, height: float, count: int, m: Material, open := false, auto := false) -> void:
	var d := Door.new()
	d.position = pos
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
	door(world, "door_masjid", Vector3(19, 0, -11.5), 3.0, 3.2, 2, glass(), true)
	door(world, "door_shop", Vector3(13, 0, 7.5), 2.0, 2.6, 2, glass(), false, true)
	for x: float in [14.2, 23.8]:
		Kit.box(world, Vector3(2.6, 3.2, 0.06), Vector3(x, 1.6, -11.5), glass(), true)
	for x: float in [9.9, 16.1]:
		Kit.box(world, Vector3(2.6, 1.9, 0.05), Vector3(x, 1.65, 7.5), glass())
	# Living room.
	Kit.box(world, Vector3(1.8, 0.45, 0.4), Vector3(-20.4, 0.22, -9.4), wood, true)
	world.props["tv"].screen = Kit.box(world, Vector3(1.4, 0.8, 0.05), Vector3(-20.4, 0.95, -9.38), dark)
	_shelf(world, Vector3(-24.65, 0, -13.3), Vector3(0.4, 1.8, 1.3), wood)
	# Kitchen and bedroom.
	_cupboard(world, "fridge", Vector3(-11.75, 0, -19.4), Vector3(0.85, 1.9, 0.7), white)
	_cupboard(world, "wardrobe", Vector3(-18.5, 0, -19.55), Vector3(1.3, 2.1, 0.6), wood)
	Kit.box(world, Vector3(0.7, 0.03, 0.45), Vector3(-15.8, 0.92, -19.4), Kit.mat(Color("9aa3a8"), 0.25))
	Kit.limb(world, Vector3(-15.8, 0.92, -19.6), Vector3(-15.8, 1.2, -19.5), 0.02, 0.02, Kit.mat(Color("c9ced2"), 0.25), 6)
	Kit.box(world, Vector3(1.3, 0.05, 0.6), Vector3(-21.0, 0.74, -19.6), wood, true)
	Kit.block(world, Vector3(1.3, 0.7, 0.6), Vector3(-21.0, 0.36, -19.6))
	for x: float in [-0.58, 0.58]:
		Kit.box(world, Vector3(0.06, 0.72, 0.5), Vector3(-21.0 + x, 0.36, -19.6), wood)
	for i in 3:
		Kit.box(world, Vector3(0.24, 0.04, 0.3), Vector3(-21.2, 0.79 + i * 0.04, -19.6), Kit.mat([Color("a3463f"), Color("3d6f8c"), Color("d9a441")][i]))
	# Shop.
	Kit.box(world, Vector3(0.7, 2.0, 1.7), Vector3(8.5, 1.0, 9.6), Kit.mat(Color("3d86b3"), 0.4), true)
	Kit.box(world, Vector3(0.04, 1.6, 1.5), Vector3(8.87, 1.05, 9.6), Kit.mat(Color("cfe8ee"), 0.15, false, 0.35))
	Kit.box(world, Vector3(0.3, 0.02, 0.22), Vector3(16.1, 1.01, 10.0), Kit.mat(Color("fbf7ea")))
	Kit.put(world, Kit.lathe([Vector2(0.09, 0), Vector2(0.09, 0.16), Vector2(0, 0.16)], 12), Kit.mat(Color("d9a441"), 0.4), Vector3(16.1, 1.0, 10.35))
	# Masjid.
	Kit.box(world, Vector3(1.5, 0.75, 0.35), Vector3(16.5, 0.37, -11.15), wood, true)
	for i in 5:
		Kit.box(world, Vector3(0.18, 0.08, 0.26), Vector3(15.95 + i * 0.27, 0.8, -11.1), Kit.mat([Color("23272c"), Color("6b452b"), Color("8d9499"), Color("3d4654"), Color("a3463f")][i]))
	_shelf(world, Vector3(26.2, 0, -19.0), Vector3(0.4, 1.8, 1.8), wood)
	world.props["swing"].lid = world.swings[0]
	# Light switches.
	for at: Array in [["light_living", Vector3(-11.7, 1.2, -9.14)], ["light_bedroom", Vector3(-18.4, 1.2, -14.6)], ["light_kitchen", Vector3(-16.3, 1.2, -14.6)], ["light_masjid", Vector3(21.6, 1.2, -11.67)]]:
		Kit.box(world, Vector3(0.1, 0.14, 0.03), at[1], white)
		world.props[at[0]].lamps.assign(world.room_lights[at[0]])

static func _shelf(world: Node3D, pos: Vector3, size: Vector3, m: Material) -> void:
	Kit.box(world, size, pos + Vector3(0, size.y / 2.0, 0), m, true)
	var out := signf(-pos.x) if pos.x > 0.0 else 1.0
	for row in 3:
		for i in 6:
			Kit.box(world, Vector3(0.1, 0.32, 0.12), pos + Vector3(out * (size.x / 2.0), 0.55 + row * 0.45, (i - 2.5) * 0.17), Kit.mat([Color("1f7a78"), Color("7c2f3d"), Color("d9a441")][(i + row) % 3]))

## A box with a hinged front that `scripts/props.gd` swings open.
static func _cupboard(world: Node3D, id: String, pos: Vector3, size: Vector3, m: Material) -> void:
	Kit.box(world, size, pos + Vector3(0, size.y / 2.0, 0), m, true)
	Kit.box(world, Vector3(size.x - 0.08, size.y - 0.1, 0.01), pos + Vector3(0, size.y / 2.0, size.z / 2.0 + 0.006), Kit.mat(Color("4b5157")))
	var lid := Node3D.new()
	lid.position = pos + Vector3(-size.x / 2.0, 0, size.z / 2.0 + 0.04)
	world.add_child(lid)
	Kit.box(lid, Vector3(size.x, size.y - 0.04, 0.05), Vector3(size.x / 2.0, size.y / 2.0, 0), m)
	Kit.box(lid, Vector3(0.03, 0.35, 0.05), Vector3(size.x - 0.09, size.y * 0.52, 0.04), Kit.mat(Color("8d9499"), 0.3))
	world.props[id].lid = lid
	world.props[id].lid_angle = -1.7
