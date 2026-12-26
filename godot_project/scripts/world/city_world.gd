extends Node3D
## The city. Two streets cross at the origin, with the home (north-west), the masjid (north-east), the
## small park (south-west) and the shop (south-east). The other districts lie around them, and a river
## closes the city to the south. North (-Z) is the qibla.
## Every interactable spot is registered in `places` by the id used in CHAPTERS.json.

const Kit := preload("res://scripts/world/kit.gd")
const Fittings := preload("res://scripts/world/fittings.gd")
const Home := preload("res://scripts/world/home.gd")
const Streets := preload("res://scripts/world/streets.gd")
const Skyline := preload("res://scripts/world/skyline.gd")
const Districts := preload("res://scripts/world/districts.gd")
const Traffic := preload("res://scripts/world/traffic.gd")
const Soundscape := preload("res://scripts/soundscape.gd")
const Bench := preload("res://assets/ready/custom/park_bench.glb")
const Bin := preload("res://assets/ready/custom/dustbin.glb")

const EDGE := 95.0  # The player can walk this far from the centre, and to 99.5 by the river.
const CONCRETE := Color("b9bcbd")
const PAINT := Streets.PAINT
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
var tv := {}
var traffic: Node3D
## What the minimap draws: {at, size, color}, in walking order from the ground up.
var map_shapes: Array[Dictionary] = []
var landmarks := {"home": Vector2(-18, -14.5), "masjid": Vector2(19, -17), "shop": Vector2(13, 12), "water": Vector2(23, 8.6)}
## Names on the full-screen map.
var names := {"Home": Vector2(-18, -14.5), "Masjid An-Noor": Vector2(19, -17), "Shop": Vector2(13, 12), "Small park": Vector2(-19.5, 22), "School": Vector2(-63.7, -20), "Clinic": Vector2(19.7, -66),
	"Fuel station": Vector2(63, -60), "East Side": Vector2(63.7, -19.5), "Market": Vector2(63.7, 17), "City Park": Vector2(-24, 57), "Football pitch": Vector2(-62.5, 66), "Library": Vector2(20, 66), "Garden Street": Vector2(-63, -63), "Riverside": Vector2(0, 97)}
var panes: Array[Transform3D] = []
var rng := RandomNumberGenerator.new()

func build() -> void:
	rng.seed = 7
	for part: Callable in [Streets.build.bind(self), Home.build.bind(self), _masjid.bind(Vector3(19, 0, -17)), _wudu_area.bind(Vector3(9.4, 0, -15)), _shop.bind(Vector3(13, 0, 12)),
		_water_station.bind(Vector3(23, 0, 8.6)), _park.bind(Vector3(-19.5, 0, 20)), _road_works.bind(Vector3(31, 0, 0)), Skyline.build.bind(self), Skyline.far.bind(self)]:
		var before := get_child_count()
		part.call()
		merge_since(before)
	Districts.build(self)
	_windows()
	_bounds()
	traffic = Traffic.new()
	add_child(traffic)
	traffic.setup(Soundscape.engine())
	Fittings.build(self)
	# Walls are drawn over floors on the minimap.
	map_shapes = map_shapes.filter(func(s: Dictionary) -> bool: return not s["wall"]) + map_shapes.filter(func(s: Dictionary) -> bool: return s["wall"])

## Joins the still pieces built since `first` into one mesh per material, so a whole district draws
## cheaply. Nodes with a script, or marked "moves", keep their own pieces.
func merge_since(first: int) -> void:
	var piles := {}
	var done: Array[MeshInstance3D] = []
	for i in range(first, get_child_count()):
		_gather(get_child(i), piles, done)
	for key: String in piles:
		var pile: Dictionary = piles[key]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = pile["v"]
		arrays[Mesh.ARRAY_NORMAL] = pile["n"]
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = pile["m"]
		add_child(mi)
	for mi in done:
		for c in mi.get_children():
			if c is StaticBody3D:
				var place := _placed(c)
				mi.remove_child(c)
				add_child(c)
				c.transform = place
		mi.get_parent().remove_child(mi)
		mi.queue_free()

func _placed(n: Node3D) -> Transform3D:
	var t := n.transform
	var up := n.get_parent()
	while up != self:
		t = (up as Node3D).transform * t
		up = up.get_parent()
	return t

func _gather(n: Node, piles: Dictionary, done: Array[MeshInstance3D]) -> void:
	if n.get_script() != null or n.has_meta("moves") or n is Label3D or not n is Node3D:
		return
	for c in n.get_children():
		_gather(c, piles, done)
	var mi := n as MeshInstance3D
	if mi == null or mi.mesh == null or mi.has_meta("keep"):
		return
	var t := _placed(mi)
	# Pieces of one district are split into tiles so that what is off screen is skipped.
	var tile := Vector2i(floori(t.origin.x / 40.0), floori(t.origin.z / 40.0))
	for s in mi.mesh.get_surface_count():
		var m := mi.get_active_material(s)
		var key := "%d|%s" % [m.get_instance_id() if m else 0, tile]
		var pile: Dictionary = piles.get_or_add(key, {"m": m, "v": PackedVector3Array(), "n": PackedVector3Array()})
		var a := mi.mesh.surface_get_arrays(s)
		var v: PackedVector3Array = t * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		var turn := Transform3D(t.basis.inverse().transposed(), Vector3.ZERO)
		var normals: PackedVector3Array = turn * (a[Mesh.ARRAY_NORMAL] as PackedVector3Array)
		if a[Mesh.ARRAY_INDEX] == null:
			pile["v"].append_array(v)
			pile["n"].append_array(normals)
		else:
			var vi := PackedVector3Array()
			var ni := PackedVector3Array()
			for k: int in a[Mesh.ARRAY_INDEX]:
				vi.append(v[k])
				ni.append(normals[k].normalized())
			pile["v"].append_array(vi)
			pile["n"].append_array(ni)
	done.append(mi)

## A sign with writing. `yaw` turns +Z to face the reader.
func sign_board(pos: Vector3, yaw: float, text: String, size: Vector2, color: Color, both := false) -> void:
	var n := Node3D.new()
	n.position = pos
	n.rotation.y = yaw
	add_child(n)
	Kit.box(n, Vector3(size.x, size.y, 0.05), Vector3.ZERO, Kit.mat(color, 0.6))
	for back in (2 if both else 1):
		var l := Label3D.new()
		l.text = text
		l.font_size = 64
		l.outline_size = 0
		l.modulate = Color("fbf6ea")
		l.pixel_size = minf(size.y / 100.0, size.x / (text.length() * 38.0))
		l.position.z = 0.032 if back == 0 else -0.032
		l.rotation.y = back * PI
		l.visibility_range_end = 70.0
		n.add_child(l)

func is_indoors(p: Vector3) -> bool:
	return rooms.any(func(r: Rect2) -> bool: return r.has_point(Vector2(p.x, p.z)))

func _place(id: String, pos: Vector3, radius := 1.8, height := 2.0) -> void:
	places[id] = {"pos": pos, "radius": radius, "height": height}

# --- Building blocks ---------------------------------------------------------

func _flat(size: Vector2, pos: Vector3, color: Color, lift: float, m: Material = null) -> void:
	Kit.box(self, Vector3(size.x, 0.02, size.y), pos + Vector3(0, lift - 0.01, 0), m if m else Kit.mat(color, 0.95))
	if minf(size.x, size.y) > 1.0 and size.x < 400.0 and color != PAINT:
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

## The inside of a window: bright by day, dark at night.
func day_glass() -> StandardMaterial3D:
	return Kit.day_mat("window_inside", Color("a9cfe4"), 0.75)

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
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = panes.size()
	for i in panes.size():
		mm.set_instance_transform(i, panes[i])
		mm.set_instance_custom_data(i, Color(rng.randf(), 0, 0))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = Kit.window_mat()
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
	l.distance_fade_enabled = true
	l.distance_fade_begin = 45.0
	l.distance_fade_length = 15.0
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

func _road_works(c: Vector3) -> void:
	for z: float in [-2.8, 0.0, 2.8]:
		Kit.box(self, Vector3(0.15, 0.5, 2.4), c + Vector3(1.6, 0.8, z), Kit.mat(Color("e8762c")), true)
		Kit.box(self, Vector3(0.17, 0.16, 2.4), c + Vector3(1.6, 0.8, z), Kit.mat(PAINT))
	_flat(Vector2(2.2, 2.6), c + Vector3(-0.4, 0, -1.2), Color("5a4636"), 0.03)
	Kit.blob(self, c + Vector3(0.2, 0.1, -2.8), Vector3(0.9, 0.6, 0.7), Kit.mat(Color("6b5442")), 9, 0.1)
	for p: Vector3 in [Vector3(-2.0, 0, -2.8), Vector3(-2.0, 0, 0.4)]:
		Kit.put(self, Kit.lathe([Vector2(0.24, 0), Vector2(0.2, 0.05), Vector2(0.04, 0.6), Vector2(0, 0.6)], 10), Kit.mat(Color("e8762c")), c + p)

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
		swing.set_meta("moves", true)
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

func _bounds() -> void:
	for s: float in [-1.0, 1.0]:
		Kit.block(self, Vector3(1, 6, EDGE * 2 + 12), Vector3(s * (EDGE + 0.5), 3, 2))
	Kit.block(self, Vector3(EDGE * 2 + 2, 6, 1), Vector3(0, 3, -EDGE - 0.5))
	Kit.block(self, Vector3(EDGE * 2 + 2, 6, 1), Vector3(0, 3, 100))
