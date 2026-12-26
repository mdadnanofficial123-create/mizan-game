extends Node3D
## The home neighbourhood: two streets crossing at the origin, with the flats (north-west), the
## masjid (north-east), the park (south-west) and the shops (south-east). North (-Z) is the qibla.
## Every interactable spot is registered in `places` by the id used in CHAPTERS.json.

const Kit := preload("res://scripts/world/kit.gd")
const Fittings := preload("res://scripts/world/fittings.gd")
const Bench := preload("res://assets/ready/custom/park_bench.glb")
const Bin := preload("res://assets/ready/custom/dustbin.glb")

const EDGE := 34.0  # The player can walk this far from the centre.
const WALL := Color("e4ddd0")
const CONCRETE := Color("b9bcbd")
const ASPHALT := Color("4b4f55")
const PAVING := Color("a9a69e")
const PAINT := Color("ecebe4")
const GLASS := Color("5d7f94")
const GRASS := Color("6f9150")
const WOOD := Color("8a6748")
const TILE := Color("1f7a78")
const GOLD := Color("d9a441")

var places := {}
var litter: Array[Vector3] = [Vector3(-10.5, 0, 13), Vector3(-18.5, 0, 10), Vector3(-20.5, 0, 16.5), Vector3(-11.5, 0, 20), Vector3(-17, 0, 26)]
var spawn := Vector3(-20.0, 0.1, -16.4)
var rooms: Array[Rect2] = []
var room_lights := {}
var doors := {}
var swings: Array[Node3D] = []
var props := {}
## What the minimap draws: {at, size, color}, in walking order from the ground up.
var map_shapes: Array[Dictionary] = []
var landmarks := {"home": Vector2(-18, -14.5), "masjid": Vector2(19, -17), "shop": Vector2(13, 12), "water": Vector2(23, 8.6)}
var panes: Array[Transform3D] = []
var rng := RandomNumberGenerator.new()

func build() -> void:
	rng.seed = 7
	_streets()
	_home()
	_masjid(Vector3(19, 0, -17))
	_wudu_area(Vector3(9.4, 0, -15))
	_shop(Vector3(13, 0, 12))
	_water_station(Vector3(23, 0, 8.6))
	_park(Vector3(-19.5, 0, 20))
	_road_works(Vector3(31, 0, 0))
	_neighbours()
	_skyline()
	_windows()
	_bounds()
	Fittings.build(self)
	# Walls are drawn over floors on the minimap.
	map_shapes = map_shapes.filter(func(s: Dictionary) -> bool: return not s["wall"]) + map_shapes.filter(func(s: Dictionary) -> bool: return s["wall"])

func is_indoors(p: Vector3) -> bool:
	return rooms.any(func(r: Rect2) -> bool: return r.has_point(Vector2(p.x, p.z)))

func _place(id: String, pos: Vector3, radius := 1.8, height := 2.0) -> void:
	places[id] = {"pos": pos, "radius": radius, "height": height}

# --- Building blocks ---------------------------------------------------------

func _flat(size: Vector2, pos: Vector3, color: Color, lift: float) -> void:
	Kit.box(self, Vector3(size.x, 0.02, size.y), pos + Vector3(0, lift - 0.01, 0), Kit.mat(color, 0.95))
	if minf(size.x, size.y) > 1.0 and size.x < 200.0 and color != PAINT:
		_map(pos, size, Color(color, 0.95))

func _map(pos: Vector3, size: Vector2, color: Color, wall := false) -> void:
	map_shapes.append({"at": Vector2(pos.x, pos.z), "size": size, "color": color, "wall": wall})

## A straight wall from a to b. Each gap is Vector2(distance from a, width) and is `door` high.
func _wall(a: Vector3, b: Vector3, h: float, m: Material, gaps: Array = [], t := 0.25, door := 2.4) -> void:
	var length := a.distance_to(b)
	var along := (b - a) / length
	var at := 0.0
	for g: Vector2 in gaps + [Vector2(length, 0)]:
		_slab(a, along, at, g.x, 0.0, h, t, m)
		if g.y > 0.0:
			_slab(a, along, g.x, g.x + g.y, door, h, t, m)
		at = g.x + g.y

func _slab(a: Vector3, along: Vector3, from: float, to: float, low: float, high: float, t: float, m: Material) -> void:
	if to - from < 0.01:
		return
	var size := Vector3(absf(along.x) * (to - from) + absf(along.z) * t, high - low, absf(along.z) * (to - from) + absf(along.x) * t)
	Kit.box(self, size, a + along * (from + to) / 2.0 + Vector3(0, (low + high) / 2.0, 0), m, true)
	if low == 0.0:
		_map(a + along * (from + to) / 2.0, Vector2(size.x, size.z).max(Vector2(0.4, 0.4)), Color("f4efe4"), true)

## Rows of window panes on all four sides of a block, drawn together in _windows().
func _panes(c: Vector3, size: Vector3, first := 1.7, step := 3.1) -> void:
	for side in 4:
		var turn := Basis(Vector3.UP, side * PI / 2.0)
		var wide := size.x if side % 2 == 0 else size.z
		var deep := size.z if side % 2 == 0 else size.x
		var n := int((wide - 1.0) / 2.6)
		var y := first
		while y < size.y - 0.9:
			for i in n:
				panes.append(Transform3D(turn, c + turn * Vector3((i - (n - 1) / 2.0) * 2.6, y, deep / 2.0 + 0.02)))
			y += step

func _windows() -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(1.4, 1.5, 0.05)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = panes.size()
	for i in panes.size():
		mm.set_instance_transform(i, panes[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = Kit.mat(GLASS, 0.25)
	add_child(node)

func _block(c: Vector3, size: Vector3, color: Color, solid := true) -> void:
	Kit.box(self, size, c + Vector3(0, size.y / 2.0, 0), Kit.mat(color), solid)
	_panes(c, size)
	if c.y == 0.0:
		_map(c, Vector2(size.x, size.z), Color("8d8a84"))

func _lamp(pos: Vector3, power := 1.6, reach := 9.0) -> void:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = Color("ffd9a0")
	l.omni_range = reach
	l.light_energy = 0.0
	l.set_meta("power", power)
	l.add_to_group("lantern")
	add_child(l)

## Soft light for a room, on all day.
func _room_light(id: String, pos: Vector3, reach := 8.0, energy := 0.8) -> void:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = Color("ffeeda")
	l.light_energy = energy
	l.omni_range = reach
	add_child(l)
	room_lights.get_or_add(id, []).append(l)

func _street_lamp(pos: Vector3, over: Vector3) -> void:
	var metal := Kit.mat(Color("3b4046"), 0.5)
	Kit.limb(self, pos, pos + Vector3(0, 5.0, 0), 0.08, 0.05, metal, 8)
	Kit.limb(self, pos + Vector3(0, 5.0, 0), pos + over + Vector3(0, 5.15, 0), 0.05, 0.04, metal, 6)
	Kit.box(self, Vector3(0.5, 0.08, 0.5), pos + over + Vector3(0, 5.1, 0), Kit.mat(Color("ffe8bf"), 0.5, false, 0.8))
	Kit.block(self, Vector3(0.25, 3, 0.25), pos + Vector3(0, 1.5, 0))
	_lamp(pos + over + Vector3(0, 4.7, 0), 2.2, 11.0)

func _car(pos: Vector3, yaw: float, color: Color) -> void:
	var car := Node3D.new()
	car.position = pos
	car.rotation.y = yaw
	add_child(car)
	Kit.box(car, Vector3(1.75, 0.6, 4.1), Vector3(0, 0.62, 0), Kit.mat(color, 0.35))
	Kit.box(car, Vector3(1.5, 0.55, 2.1), Vector3(0, 1.18, -0.15), Kit.mat(Color("2c3a45"), 0.2))
	Kit.block(car, Vector3(1.8, 1.5, 4.2), Vector3(0, 0.75, 0))
	for x: float in [-0.8, 0.8]:
		for z: float in [-1.3, 1.3]:
			Kit.box(car, Vector3(0.22, 0.6, 0.6), Vector3(x, 0.31, z), Kit.mat(Color("1d1f22")))

func _tree(pos: Vector3, h := 3.4) -> void:
	Kit.limb(self, pos, pos + Vector3(0, h, 0), 0.16, 0.1, Kit.mat(Color("6d5138")), 7)
	for i in 3:
		Kit.blob(self, pos + Vector3(cos(i * 2.1) * 0.6, h + 0.3 + i * 0.35, sin(i * 2.1) * 0.6), Vector3.ONE * (1.35 - i * 0.15), Kit.mat(Color("557a3e") if i % 2 == 0 else Color("648a47")), 8, 0.08)
	Kit.block(self, Vector3(0.4, 3, 0.4), pos + Vector3(0, 1.5, 0))

func _bench(pos: Vector3, yaw: float) -> void:
	var b := Bench.instantiate() as Node3D
	b.position = pos
	b.rotation.y = yaw
	add_child(b)
	Kit.block(b, Vector3(1.8, 0.85, 0.6), Vector3(0, 0.42, 0))

# --- Streets -----------------------------------------------------------------

func _streets() -> void:
	_flat(Vector2(240, 240), Vector3.ZERO, PAVING, 0.0)
	_flat(Vector2(180, 7), Vector3.ZERO, ASPHALT, 0.012)
	_flat(Vector2(7, 180), Vector3.ZERO, ASPHALT, 0.016)
	for i in range(-11, 12):
		if absi(i) > 1:
			_flat(Vector2(1.5, 0.14), Vector3(i * 3.0, 0, 0), PAINT, 0.024)
			_flat(Vector2(0.14, 1.5), Vector3(0, 0, i * 3.0), PAINT, 0.024)
	for s: float in [-1.0, 1.0]:
		for i in 6:
			var k := -2.75 + i * 1.1
			_flat(Vector2(1.6, 0.55), Vector3(s * 4.8, 0, k), PAINT, 0.026)
			_flat(Vector2(0.55, 1.6), Vector3(k, 0, s * 4.8), PAINT, 0.026)
	for x: float in [-27.0, -12.0, 10.0, 24.0]:
		_street_lamp(Vector3(x, 0, -4.3), Vector3(0, 0, 1.2))
	for z: float in [-28.0, -14.0, 13.0, 27.0]:
		_street_lamp(Vector3(4.3, 0, z), Vector3(-1.2, 0, 0))
	_car(Vector3(-20, 0, 2.4), PI / 2, Color("c9ccd0"))
	_car(Vector3(-27, 0, 2.4), PI / 2, Color("7a2f34"))
	_car(Vector3(18, 0, -2.4), PI / 2, Color("33506e"))
	_car(Vector3(-2.4, 0, 22), 0, Color("dcd6c8"))
	_car(Vector3(2.4, 0, -24), 0, Color("4a5a4c"))

func _road_works(c: Vector3) -> void:
	for z: float in [-2.8, 0.0, 2.8]:
		Kit.box(self, Vector3(0.15, 0.5, 2.4), c + Vector3(1.6, 0.8, z), Kit.mat(Color("e8762c")), true)
		Kit.box(self, Vector3(0.17, 0.16, 2.4), c + Vector3(1.6, 0.8, z), Kit.mat(PAINT))
	_flat(Vector2(2.2, 2.6), c + Vector3(-0.4, 0, -1.2), Color("5a4636"), 0.03)
	Kit.blob(self, c + Vector3(0.2, 0.1, -2.8), Vector3(0.9, 0.6, 0.7), Kit.mat(Color("6b5442")), 9, 0.1)
	for p: Vector3 in [Vector3(-2.0, 0, -2.8), Vector3(-2.0, 0, 0.4)]:
		Kit.put(self, Kit.lathe([Vector2(0.24, 0), Vector2(0.2, 0.05), Vector2(0.04, 0.6), Vector2(0, 0.6)], 10), Kit.mat(Color("e8762c")), c + p)

# --- Home --------------------------------------------------------------------

## A ground-floor flat you can walk into, with three floors above.
## Living room and prayer corner in front, bedroom and kitchen behind.
func _home() -> void:
	var m := Kit.mat(WALL)
	var inner := Kit.mat(Color("f3eee4"))
	var h := 3.0
	_wall(Vector3(-25, 0, -9), Vector3(-11, 0, -9), h, m, [Vector2(10.3, 1.4)])
	_wall(Vector3(-25, 0, -20), Vector3(-11, 0, -20), h, m)
	_wall(Vector3(-25, 0, -20), Vector3(-25, 0, -9), h, m)
	_wall(Vector3(-11, 0, -20), Vector3(-11, 0, -9), h, m)
	_wall(Vector3(-25, 0, -14.5), Vector3(-11, 0, -14.5), h, inner, [Vector2(4.4, 1.3), Vector2(9.6, 1.8)], 0.16)
	_wall(Vector3(-17.6, 0, -20), Vector3(-17.6, 0, -14.5), h, inner, [], 0.16)
	_flat(Vector2(14, 11), Vector3(-18, 0, -14.5), Color("b08d68"), 0.03)
	Kit.box(self, Vector3(14.3, 0.2, 11.3), Vector3(-18, h + 0.1, -14.5), Kit.mat(Color("f5f2ec")), true)
	rooms.append(Rect2(-25, -20, 14, 11))
	# Stairwell beside the flat, and the floors above.
	_wall(Vector3(-11, 0, -9), Vector3(-7, 0, -9), h, m)
	Kit.box(self, Vector3(3.8, h, 10.8), Vector3(-8.95, h / 2, -14.55), m, true)
	Kit.box(self, Vector3(18.3, 9.4, 11.3), Vector3(-16, h + 4.9, -14.5), m)
	_panes(Vector3(-16, h, -14.5), Vector3(18.3, 9.4, 11.3))
	Kit.box(self, Vector3(1.9, 0.12, 1.2), Vector3(-14, 2.7, -8.4), Kit.mat(TILE))
	# Furniture stands in as plain shapes until step 4.
	Kit.box(self, Vector3(3.0, 0.45, 0.9), Vector3(-17.4, 0.22, -13.8), Kit.mat(Color("56707e")), true)
	Kit.box(self, Vector3(2.0, 0.5, 1.5), Vector3(-23.6, 0.25, -18.9), Kit.mat(Color("8fa3b5")), true)
	Kit.box(self, Vector3(4.7, 0.9, 0.7), Vector3(-15.0, 0.45, -19.4), Kit.mat(Color("d8cfc0")), true)
	_flat(Vector2(0.9, 1.5), Vector3(-22.5, 0, -11.6), TILE, 0.05)
	_room_light("light_living", Vector3(-18, 2.5, -11.7))
	_room_light("light_bedroom", Vector3(-21.4, 2.5, -17.2), 6.0)
	_room_light("light_kitchen", Vector3(-14.2, 2.5, -17.2), 6.0)
	_place("bed", Vector3(-22.4, 0, -17.4), 1.6, 1.5)
	_place("kitchen", Vector3(-14.2, 0, -18.2), 1.7, 1.9)
	_place("home_mat", Vector3(-22.5, 0, -11.4), 1.5, 1.6)

# --- Masjid ------------------------------------------------------------------

func _masjid(c: Vector3) -> void:
	var m := Kit.mat(Color("f0ece3"))
	var h := 4.6
	var hx := 7.5
	var hz := 5.5
	_wall(c + Vector3(-hx, 0, -hz), c + Vector3(hx, 0, -hz), h, m)
	_wall(c + Vector3(-hx, 0, -hz), c + Vector3(-hx, 0, hz), h, m)
	_wall(c + Vector3(hx, 0, -hz), c + Vector3(hx, 0, hz), h, m)
	_wall(c + Vector3(-hx, 0, hz), c + Vector3(hx, 0, hz), h, m, [Vector2(1.4, 2.6), Vector2(6.0, 3.0), Vector2(11.0, 2.6)], 0.3, 3.2)
	Kit.box(self, Vector3(hx * 2 + 0.8, 0.3, hz * 2 + 0.8), c + Vector3(0, h + 0.15, 0), m, true)
	_flat(Vector2(hx * 2, hz * 2), c, Color("7c2f3d"), 0.04)
	for i in 6:
		_flat(Vector2(hx * 2 - 0.6, 0.08), c + Vector3(0, 0, -4.4 + i * 1.35), GOLD, 0.048)
	Kit.box(self, Vector3(1.8, 2.8, 0.1), c + Vector3(0, 1.4, -hz + 0.18), Kit.mat(TILE, 0.45))
	var dome := []
	for i in 13:
		var a := i / 12.0 * PI / 2.0
		dome.append(Vector2(3.0 * cos(a), 0.6 + 2.7 * sin(a)))
	dome[12] = Vector2(0, 3.3)
	Kit.put(self, Kit.lathe([Vector2(3.0, 0), Vector2(3.0, 0.6)], 28), m, c + Vector3(0, h + 0.3, 0))
	Kit.put(self, Kit.lathe(dome, 28), Kit.mat(TILE, 0.45), c + Vector3(0, h + 0.3, 0))
	Kit.crescent(self, c + Vector3(0, h + 4.1, 0), 0.32, Kit.mat(GOLD, 0.3))
	var t := c + Vector3(hx + 2.2, 0, hz - 1.2)
	Kit.box(self, Vector3(2.0, 13.0, 2.0), t + Vector3(0, 6.5, 0), m, true)
	Kit.box(self, Vector3(2.6, 0.3, 2.6), t + Vector3(0, 10.6, 0), Kit.mat(TILE, 0.45))
	Kit.put(self, Kit.lathe([Vector2(1.1, 0), Vector2(0.8, 1.2), Vector2(0, 2.4)], 12), Kit.mat(TILE, 0.45), t + Vector3(0, 13, 0))
	_room_light("light_masjid", c + Vector3(-3.6, 3.4, 0), 9.0, 0.7)
	_room_light("light_masjid", c + Vector3(3.6, 3.4, 0), 9.0, 0.7)
	rooms.append(Rect2(c.x - hx, c.z - hz, hx * 2, hz * 2))
	var b := c + Vector3(-4.6, 0, hz + 1.4)
	b.x = 12.0
	Kit.box(self, Vector3(0.5, 1.0, 0.4), b + Vector3(0, 0.5, 0), Kit.mat(Color("3f6f8c")), true)
	_place("sadaqah", b, 1.5, 1.7)
	_place("carpet", c + Vector3(0, 0.05, 0.6), 4.2, 2.3)

## A row of taps under a canopy, against the west wall of the masjid.
func _wudu_area(c: Vector3) -> void:
	Kit.box(self, Vector3(0.25, 1.5, 6.4), c + Vector3(1.5, 0.75, 0), Kit.mat(TILE, 0.45), true)
	Kit.box(self, Vector3(3.2, 0.12, 6.8), c + Vector3(0.2, 2.7, 0), Kit.mat(CONCRETE))
	_flat(Vector2(0.8, 6.4), c + Vector3(0.95, 0, 0), Color("7fa9b3"), 0.03)
	for i in 5:
		var p := c + Vector3(1.3, 0.85, -2.5 + i * 1.25)
		Kit.limb(self, p, p + Vector3(-0.22, 0, 0), 0.03, 0.025, Kit.mat(Color("c9ced2"), 0.25), 6)
		Kit.box(self, Vector3(0.4, 0.4, 0.4), c + Vector3(0.35, 0.2, -2.5 + i * 1.25), Kit.mat(CONCRETE))
	for z: float in [-3.2, 3.2]:
		Kit.limb(self, c + Vector3(-1.2, 0, z), c + Vector3(-1.2, 2.7, z), 0.06, 0.06, Kit.mat(CONCRETE), 8)
	_lamp(c + Vector3(0, 2.4, 0), 1.3, 6.0)
	_place("wudu_area", c + Vector3(-0.3, 0, 0), 2.4, 2.0)

# --- Shop, water and park ----------------------------------------------------

func _shop(c: Vector3) -> void:
	var m := Kit.mat(Color("ddd3c0"))
	var h := 3.4
	_wall(c + Vector3(-5, 0, -4.5), c + Vector3(5, 0, -4.5), h, m, [Vector2(0.6, 2.6), Vector2(4.0, 2.0), Vector2(6.8, 2.6)], 0.25, 2.6)
	for x: float in [-3.1, 3.1]:
		Kit.box(self, Vector3(2.6, 0.7, 0.25), c + Vector3(x, 0.35, -4.5), m, true)
		Kit.block(self, Vector3(2.6, 2.6, 0.1), c + Vector3(x, 1.3, -4.5))
	_wall(c + Vector3(-5, 0, 4.5), c + Vector3(5, 0, 4.5), h, m)
	_wall(c + Vector3(-5, 0, -4.5), c + Vector3(-5, 0, 4.5), h, m)
	_wall(c + Vector3(5, 0, -4.5), c + Vector3(5, 0, 4.5), h, m)
	_flat(Vector2(10, 9), c, Color("cfd0cb"), 0.03)
	Kit.box(self, Vector3(10.4, 0.2, 9.4), c + Vector3(0, h + 0.1, 0), m, true)
	_block(c + Vector3(0, h + 0.2, 0), Vector3(10.2, 6.2, 9.2), Color("cbb79c"), false)
	Kit.box(self, Vector3(9.6, 0.7, 0.2), c + Vector3(0, 3.0, -4.75), Kit.mat(Color("2f7d4f")))
	Kit.box(self, Vector3(0.8, 1.0, 3.2), c + Vector3(3.2, 0.5, -0.6), Kit.mat(WOOD), true)
	for z: float in [1.4, 4.0]:
		Kit.box(self, Vector3(6.0, 1.9, 0.6), c + Vector3(-1.4, 0.95, z), Kit.mat(Color("8d9499")), true)
	_room_light("light_shop", c + Vector3(0, 2.8, -1), 9.0)
	rooms.append(Rect2(c.x - 5, c.z - 4.5, 10, 9))
	_place("shop", c + Vector3(1.8, 0, -0.6), 1.6, 1.9)
	_place("cat_food", c + Vector3(-3.4, 0, 0.3), 1.6, 2.3)

func _water_station(c: Vector3) -> void:
	Kit.box(self, Vector3(2.4, 2.3, 1.1), c + Vector3(0, 1.15, 0.7), Kit.mat(Color("3d86b3")), true)
	Kit.box(self, Vector3(2.0, 0.7, 0.06), c + Vector3(0, 1.75, 0.12), Kit.mat(PAINT))
	Kit.box(self, Vector3(2.8, 0.12, 2.2), c + Vector3(0, 2.4, 0.2), Kit.mat(CONCRETE))
	_lamp(c + Vector3(0, 2.2, -0.4), 1.2, 6.0)
	_place("water_station", c + Vector3(0, 0, -0.6), 1.9, 2.1)

func _park(c: Vector3) -> void:
	_flat(Vector2(26, 26), c, GRASS, 0.02)
	_flat(Vector2(26, 2.4), Vector3(c.x, 0, 13.2), Color("c9bda2"), 0.028)
	_flat(Vector2(2.4, 26), Vector3(-15.6, 0, c.z), Color("c9bda2"), 0.032)
	for p: Vector3 in [Vector3(-30, 0, 9), Vector3(-24, 0, 8.6), Vector3(-9, 0, 25), Vector3(-30.5, 0, 19), Vector3(-29, 0, 30), Vector3(-20, 0, 31), Vector3(-9, 0, 31), Vector3(-20.5, 0, 9)]:
		_tree(p, rng.randf_range(2.8, 3.8))
	_bench(Vector3(-9.2, 0, 8.2), PI)
	_bench(Vector3(-19.6, 0, 11.2), 0)
	_bench(Vector3(-12.8, 0, 24), -PI / 2)
	# Playground.
	var g := Vector3(-23.5, 0, 24.5)
	_flat(Vector2(9, 7), g, Color("c98e5a"), 0.036)
	var metal := Kit.mat(Color("c2453c"), 0.5)
	for x: float in [-3.6, -0.4]:
		for z: float in [-0.8, 0.8]:
			Kit.limb(self, g + Vector3(x, 0, z), g + Vector3(x, 2.3, 0), 0.05, 0.05, metal, 6)
	Kit.limb(self, g + Vector3(-3.6, 2.3, 0), g + Vector3(-0.4, 2.3, 0), 0.05, 0.05, metal, 6)
	for x: float in [-2.7, -1.3]:
		var swing := Node3D.new()
		swing.position = g + Vector3(x, 2.3, 0)
		add_child(swing)
		swings.append(swing)
		Kit.box(swing, Vector3(0.5, 0.05, 0.25), Vector3(0, -1.8, 0), Kit.mat(Color("2b2f33")))
		for s: float in [-0.22, 0.22]:
			Kit.limb(swing, Vector3(s, -1.8, 0), Vector3(s, 0, 0), 0.012, 0.012, Kit.mat(CONCRETE), 4)
	Kit.box(self, Vector3(1.0, 1.5, 1.0), g + Vector3(2.6, 0.75, 1.6), Kit.mat(Color("3d86b3")), true)
	var slide := Kit.box(self, Vector3(0.8, 0.08, 2.9), g + Vector3(2.6, 0.75, -0.1), Kit.mat(GOLD, 0.4), true)
	slide.rotation.x = -0.54
	# Cats' corner, bin and the lost toy's spot.
	Kit.put(self, Kit.lathe([Vector2(0, 0), Vector2(0.2, 0), Vector2(0.26, 0.1), Vector2(0.2, 0.08), Vector2(0, 0.06)], 12), Kit.mat(Color("5b8fb0")), Vector3(-28.4, 0.03, 12.6))
	for i in 3:
		Kit.blob(self, Vector3(-30.2 + i * 0.9, 0.4, 11.0), Vector3(0.7, 0.55, 0.6), Kit.mat(Color("4f7339")), 8, 0.1)
	var bin := Bin.instantiate() as Node3D
	bin.position = Vector3(-7.4, 0, 13.4)
	add_child(bin)
	Kit.block(bin, Vector3(0.5, 0.85, 0.5), Vector3(0, 0.42, 0))
	_place("bench", Vector3(-9.2, 0, 9.0), 1.6)
	_place("bin", Vector3(-7.4, 0, 13.4), 1.7, 1.5)
	_place("cat_bowl", Vector3(-28.4, 0, 12.6), 1.7, 1.2)
	_place("toy", Vector3(-18.4, 0, 21.5), 1.6, 1.0)

# --- Surroundings ------------------------------------------------------------

func _neighbours() -> void:
	_block(Vector3(-30.5, 0, -14.5), Vector3(8, 9.5, 11), Color("cdb8a4"))
	_block(Vector3(-24, 0, -29), Vector3(19, 13, 9), Color("d7d2c8"))
	_block(Vector3(-9, 0, -29), Vector3(8, 10, 9), Color("b8c0c2"))
	_block(Vector3(18, 0, -30), Vector3(22, 12, 8), Color("d3c4ae"))
	_block(Vector3(28.5, 0, 18), Vector3(11, 13, 12), Color("c6cacb"))
	_block(Vector3(13, 0, 25.5), Vector3(14, 10, 12), Color("d9c7b2"))

## Blocks beyond the walkable area. Plots west and east are where the school (west) and the
## shopping street (east) will open in phase 5, so nothing is built on them.
func _skyline() -> void:
	var tones := [Color("bfc3c6"), Color("cfc6b8"), Color("aeb6bc"), Color("d6cfc4"), Color("b9ab9b")]
	for ring: Vector3 in [Vector3(54, 22, 9), Vector3(78, 28, 16), Vector3(105, 34, 24)]:
		for i in int(ring.y):
			var a := TAU * i / ring.y + rng.randf() * 0.08
			var p := Vector3(cos(a), 0, sin(a)) * ring.x * rng.randf_range(0.95, 1.08)
			if minf(absf(p.x), absf(p.z)) < 10.0:
				continue
			var size := Vector3(rng.randf_range(9, 14), ring.z * rng.randf_range(0.8, 1.6), rng.randf_range(9, 14))
			_block(p, size, tones[rng.randi() % tones.size()], false)

func _bounds() -> void:
	for s: float in [-1.0, 1.0]:
		Kit.block(self, Vector3(EDGE * 2 + 2, 6, 1), Vector3(0, 3, s * (EDGE + 0.5)))
		Kit.block(self, Vector3(1, 6, EDGE * 2 + 2), Vector3(s * (EDGE + 0.5), 3, 0))
	# Low barriers show where the streets are closed for now.
	for p: Vector3 in [Vector3(-33.6, 0, 0), Vector3(0, 0, -33.6), Vector3(0, 0, 33.6)]:
		for i in 3:
			var off := (i - 1) * 2.4
			var side := Vector3(0, 0, off) if absf(p.x) > 1.0 else Vector3(off, 0, 0)
			Kit.box(self, Vector3(0.3, 0.8, 2.2) if absf(p.x) > 1.0 else Vector3(2.2, 0.8, 0.3), p + side + Vector3(0, 0.4, 0), Kit.mat(CONCRETE))
