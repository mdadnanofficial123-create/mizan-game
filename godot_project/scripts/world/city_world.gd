extends Node3D
## The city. Two streets cross at the origin, with the home (north-west), the masjid (north-east), the
## small park (south-west) and the shop (south-east). The other districts lie around them, and a river
## closes the city to the south. North (-Z) is the qibla.
## Every interactable spot is registered in `places` by the id used in CHAPTERS.json.

const Loading := preload("res://scripts/ui/loading.gd")
const Massing := preload("res://scripts/world/massing.gd")
const Facade := preload("res://scripts/world/facade.gd")
const Flora := preload("res://scripts/world/flora.gd")
const Kit := preload("res://scripts/world/kit.gd")
const Joinery := preload("res://scripts/world/joinery.gd")
const Outskirts := preload("res://scripts/world/outskirts.gd")
const Halls := preload("res://scripts/world/halls.gd")
const Roads := preload("res://scripts/world/roads.gd")
const Fittings := preload("res://scripts/world/fittings.gd")
const Home := preload("res://scripts/world/home.gd")
const Streets := preload("res://scripts/world/streets.gd")
const StreetKit := preload("res://scripts/world/street_kit.gd")
const Skyline := preload("res://scripts/world/skyline.gd")
const Masjid := preload("res://scripts/world/masjid.gd")
const Shops := preload("res://scripts/world/shops.gd")
const Districts := preload("res://scripts/world/districts.gd")
const Traffic := preload("res://scripts/world/traffic.gd")
const Loose := preload("res://scripts/world/loose.gd")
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
var blocks := []  # Closed buildings: {at, size}. halls.gd gives each of them a way in.
var signs := []  # Boards with writing: {pos, yaw, size, text, both}.
var towers := []  # The far city, for Facade.draw_towers().
var clad := []  # Bare walls on a ground floor: [from, to, outward, height, colour]. facade.gd covers them.
var hung := []  # Those doors with their colour, until they are set into a wall.
var fronts := []  # Their front doors: {at, yaw, high, kind}.
var halls := {}  # The insides that they share, by kind.
var insides := {}  # Named places inside rooms with a purpose, by room: {what: [{pos, yaw}]}.
var outside: Variant = null  # Where the player stands on the map while inside one of them.
var room_lights := {}
var doors := {}
var swings: Array[Node3D] = []
var seats: Array[Dictionary] = []  # {pos, yaw, high}: places to sit, and which way they face.
var props := {}
var trees: Array[Vector3] = []  # x, height of the crown, z.
var loose: Array[RigidBody3D] = []  # Things that can be knocked over.
var waters: Array[Dictionary] = []  # {rect, level, bed}: places to swim, fish and float.
var ladders: Array[Dictionary] = []  # {foot, top, out}
var tv := {}
var traffic: Node3D
## What the minimap draws: {at, size, color}, in walking order from the ground up.
var map_shapes: Array[Dictionary] = []
var taps: Array[Dictionary] = []  # Wudu taps: seat, its height, the way it faces, stream of water, and which side.
var home_tap := {}
var pools: Array = []  # Fountains: [middle, radius].
var landmarks := {"home": Vector2(-18, -14.5), "masjid": Vector2(19, -17), "shop": Vector2(13, 12), "water": Vector2(23, 8.6)}
## Names on the full-screen map.
var names := {"Home": Vector2(-18, -14.5), "Masjid An-Noor": Vector2(19, -17), "Shop": Vector2(13, 12), "Small park": Vector2(-19.5, 22), "School": Vector2(-63.7, -20), "Clinic": Vector2(19.7, -66),
	"Fuel station": Vector2(63, -60), "East Side": Vector2(63.7, -19.5), "Market": Vector2(63.7, 17), "City Park": Vector2(-24, 57), "Football pitch": Vector2(-62.5, 66), "Library": Vector2(20, 66), "Garden Street": Vector2(-63, -63), "Riverside": Vector2(0, 97)}
var panes: Array[Transform3D] = []
var bays := []  # Sections of wall: [kind, place, colour of the trimmings, colour of the wall, texture of the wall]
var porches := []  # Balconies: [kind, place, colour]
var pane_looks := []  # Beside `panes`: [style, colour of the house, whether people come near]
var rng := RandomNumberGenerator.new()

var parked_cars: Array[Dictionary] = []  # {node, kind, color}
var wide := false  # The open city: every district. The story keeps to the neighbourhood.
var venues := {}  # Places you can walk into, or that have somebody to talk to: {name, at, door, keeper, rect}.
var shop_doors := {}  # Of each room that rooms.gd builds: shop_door.gd.
var rooms_mid := {}  # The middle of each room.
var rail: Array[Dictionary] = []  # Stations of the ring line: {id, name, d, spot, out}.
var barriers: Array[Dictionary] = []  # The poles of the level crossing.
var ground := preload("res://scripts/world/ground.gd").new()  # Which surface lies where.
var frails: Array[Dictionary] = []  # Poles, lamps, signs and fences that a vehicle can break: see frail() and systems/breakage.gd.
var street := []  # Pieces of the street until StreetKit.draw(): [piece, part, place, breakable thing or null].
var homes := {}  # Homes that can be visited: see house.gd.
var keepers: Array[Dictionary] = []  # People who work in the venues.
var edge: Node  # Where the open part of the island ends, see bigger/edge.gd.
var island: Node3D  # What lies beyond the ring line, see bigger/island.gd.
var outer := []  # Where the city ends: [west, east, north, south].

func build() -> void:
	Kit.building = true
	Roads.wide = wide
	outer = [-224.6, 224.6, -224.6, 344.6] if wide else [-EDGE, EDGE, -EDGE, 143.0]
	if wide:
		names.merge(Outskirts.NAMES)
	rng.seed = 7
	var done := 0
	for part: Callable in [Streets.build.bind(self), Home.build.bind(self), Masjid.build.bind(self, Vector3(19, 0, -17)), Masjid.wudu_area.bind(self, Vector3(8.9, 0, -15)), Shops.shop.bind(self, Vector3(13, 0, 12)),
		Shops.water_station.bind(self, Vector3(23, 0, 8.6)), _park.bind(Vector3(-19.5, 0, 20)), _road_works.bind(Vector3(31, 0, 0)), Skyline.build.bind(self), Skyline.far.bind(self)]:
		var before := get_child_count()
		part.call()
		merge_since(before)
		done += 1
		Loading.step(0.05 + 0.01 * done, "Laying the streets")
	Loading.step(0.17, "Building the districts")
	Districts.build(self)
	Loading.step(0.20, "Building the old quarter and the harbour")
	if wide:
		Outskirts.build(self)
		var before := get_child_count()
		Halls.build(self)
		merge_since(before)
	Loading.step(0.50, "Lighting the windows")
	_windows()
	_bounds()
	Loading.step(0.51, "Starting the traffic")
	traffic = Traffic.new()
	add_child(traffic)
	traffic.setup(Soundscape.looped("engine"))
	Fittings.build(self)
	_things()
	# On the maps the open country and the river lie under the roads and bridges, and walls over floors.
	var country := func(s: Dictionary) -> bool: return s["size"].x * s["size"].y > 9000.0
	map_shapes = map_shapes.filter(country) + map_shapes.filter(func(s: Dictionary) -> bool: return not country.call(s))
	Kit.finish()
	ground.draw(self)
	Streets.StreetGround.finish(self)
	StreetKit.draw(self)
	if wide:
		island = load("res://scripts/bigger/island.gd").new()
		add_child(island)
		island.setup()
		edge = load("res://scripts/bigger/edge.gd").new()
		add_child(edge)
		edge.setup(self, island.ribbons)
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
		if pile["c"].size() > 0:
			arrays[Mesh.ARRAY_COLOR] = pile["c"]
		var mesh := ArrayMesh.new()
		if Kit.lean and pile["v"].size() > 0:
			mesh = Kit.outline(pile["v"])
		else:
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			Kit.breathe()
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = pile["m"]
		if not Kit.lean:
			for f: Array in pile["frail"]:  # Where each breakable thing lies in the mesh, so that it can be taken out and put back.
				frails[f[0]]["parts"].append({"mesh": mesh, "first": f[1], "points": pile["v"].slice(f[1], f[2])})
		if wide:
			if pile["big"] and pile["c"].size() > 0:
				mi.material_override = Kit.worn(pile["m"])  # Rain and dust on what stands outside.
			# Houses, streets and hills are always drawn. Only small things fade out in the distance.
			if pile["inside"]:
				Kit.fade_far(mi, 48.0, 10.0)
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			elif pile["tiny"]:
				Kit.fade_far(mi, 75.0, 22.0)
			elif not pile["big"]:
				Kit.fade_far(mi, 190.0, 40.0)
		add_child(mi)
	for mi in done:
		for c in mi.get_children():
			if c is StaticBody3D:
				var place := _placed(c)
				mi.remove_child(c)
				add_child(c)
				c.transform = place
		mi.get_parent().remove_child(mi)
		if Kit.aside():  # Else the main thread would have to delete thousands in one frame.
			mi.free()
		else:
			mi.queue_free()

func _placed(n: Node3D) -> Transform3D:
	var t := n.transform
	var up := n.get_parent()
	while up != self:
		t = (up as Node3D).transform * t
		up = up.get_parent()
	return t

func _gather(n: Node, piles: Dictionary, done: Array[MeshInstance3D], inside := false, frail_at := -1) -> void:
	if n.get_script() != null or n.has_meta("moves") or n is Label3D or n is RigidBody3D or not n is Node3D:
		return
	inside = wide and (inside or n.has_meta("inside"))
	frail_at = n.get_meta("frail", frail_at)
	for c in n.get_children():
		_gather(c, piles, done, inside, frail_at)
	var mi := n as MeshInstance3D
	if mi == null or mi.mesh == null or mi.has_meta("keep"):
		return
	var t := _placed(mi)
	# Pieces of one district are split into tiles so that what is off screen is skipped.
	var tile := Vector2i(floori(t.origin.x / 40.0), floori(t.origin.z / 40.0))
	var size: Vector3 = (t.basis * Kit.bounds(mi.mesh).size).abs()
	var big := size[size.max_axis_index()] > 3.5
	# Bars, knobs and cups: too small to see from the other end of the street.
	var longest := size[size.max_axis_index()]
	var tiny := wide and (longest < 0.5 or size.x + size.y + size.z - longest < 0.13)
	if tiny or inside:
		big = false
	if inside:  # What stands in a room is not seen from the next street.
		tile = Vector2i(floori(t.origin.x / 20.0), floori(t.origin.z / 20.0))
	if big and wide:
		tile = Vector2i(floori(t.origin.x / 80.0), floori(t.origin.z / 80.0))
	for s in maxi(1, mi.mesh.get_surface_count()):
		var m := mi.get_active_material(s)
		# Plain colours are painted onto the corners, so that all of them share one material and one draw.
		var plain := m as StandardMaterial3D
		if plain and (plain.emission_enabled or plain.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or plain.albedo_texture != null or plain.vertex_color_use_as_albedo or plain.metallic > 0.0):
			plain = null
		var tint := Color.WHITE
		if plain:
			tint = plain.albedo_color
			tint.a8 = 12 * (int(mi.get_meta("skin")) if mi.has_meta("skin") else Kit.skin_for(tint, plain.roughness, plain.normal_enabled, size))
			m = Kit.painted(plain.roughness)
		var key := "%d|%s|%s|%s" % [m.get_instance_id() if m else 0, tile, big and wide, "in" if inside else str(tiny)]
		var pile: Dictionary = piles.get_or_add(key, {"m": m, "big": big, "tiny": tiny, "inside": inside, "v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "frail": []})
		var first: int = pile["v"].size()
		var a: Array = mi.mesh.get_meta("plain") if mi.mesh.has_meta("plain") else Kit.arrays(mi.mesh, s)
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
		if frail_at >= 0:
			pile["frail"].append([frail_at, first, pile["v"].size()])
		if plain:
			var paint := PackedColorArray()
			paint.resize(pile["v"].size() - first)
			paint.fill(tint)
			pile["c"].append_array(paint)
		elif m is ShaderMaterial and mi.mesh.has_meta("plain") and a[Mesh.ARRAY_COLOR] != null:  # Finished furniture, painted already.
			pile["c"].append_array(a[Mesh.ARRAY_COLOR])
	done.append(mi)

## A sign with writing. `yaw` turns +Z to face the reader.
func sign_board(pos: Vector3, yaw: float, text: String, size: Vector2, color: Color, both := false) -> void:
	signs.append({"pos": pos, "yaw": yaw, "size": size, "text": text, "both": both})
	board(self, pos, yaw, text, size, color, both)

static func board(parent: Node, pos: Vector3, yaw: float, text: String, size: Vector2, color: Color, both := false) -> void:
	var n := Node3D.new()
	n.position = pos
	n.rotation.y = yaw
	parent.add_child(n)
	Kit.box(n, Vector3(size.x, size.y, 0.05), Vector3.ZERO, Kit.mat(color, 0.6))
	# A raised rim, as on a painted board.
	var rim := minf(0.045, size.y * 0.09)
	for s: float in [-1.0, 1.0]:
		Kit.box(n, Vector3(size.x + 0.03, rim, 0.075), Vector3(0, s * (size.y - rim) / 2.0, 0), Kit.mat(color.lightened(0.35), 0.45))
		Kit.box(n, Vector3(rim, size.y - rim * 2.0, 0.075), Vector3(s * (size.x - rim) / 2.0, 0, 0), Kit.mat(color.lightened(0.35), 0.45))
	for back in (2 if both else 1):
		var l := Label3D.new()
		l.text = text
		l.font_size = 64
		l.outline_size = 0
		l.modulate = Color("fbf6ea")
		l.pixel_size = minf(size.y / 100.0, size.x / (text.length() * 38.0))
		l.position.z = 0.032 if back == 0 else -0.032
		l.rotation.y = back * PI
		Kit.fade_far(l, 110.0, 20.0)
		n.add_child(l)

const Fitted := preload("res://scripts/world/fitted.gd")
const PLAIN := ["pane"]  # Solid as one box; everything else is solid as it is seen.

## A thing by the road that a vehicle can break. `make` builds it in a node of its own, standing at `at`, and builds it again
## as wreckage. `size` and `middle` are the box that stops everybody. The kinds are in systems/breakage.gd.
func frail(kind: String, at: Transform3D, size: Vector3, middle: Vector3, make: Callable, parent: Node3D = self) -> Dictionary:
	var n := Node3D.new()
	n.transform = at
	parent.add_child(n)
	make.call(n)
	var f := {"kind": kind, "node": n, "body": Kit.block(n, size, middle) if kind in PLAIN else Fitted.around(n, "frail " + kind, 0, 1.9 if kind == "stall" else 99.0), "size": size, "middle": middle, "make": make, "parts": []}
	n.set_meta("frail", frails.size())
	frails.append(f)
	return f

## A sheet of glass that can be broken. `size` is seen from the front, `owner` is whose it is, for a throw that was meant or not.
func pane(at: Transform3D, size: Vector3, owner_id := "", parent: Node3D = self) -> void:
	var f := frail("pane", at, size, Vector3.ZERO, func(q: Node3D) -> void:
		Kit.box(q, Vector3(size.x, size.y, minf(size.z, 0.05)), Vector3.ZERO, Fittings.glass()).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, parent)
	f["owner"] = owner_id
	f["sill"] = owner_id != "" and at.origin.y - size.y / 2.0 > 0.4  # Nobody climbs in through the broken edges.

## Grass, trees or water close by.
func is_garden(p: Vector3) -> bool:
	return trees.any(func(t: Vector3) -> bool: return Vector2(t.x - p.x, t.z - p.z).length() < 9.0)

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

## Rows of windows on all four sides of a block. facade.gd draws them all together.
func _panes(c: Vector3, size: Vector3, first := 1.7, step := 3.1, tone := Color("cfc6b6"), near := true) -> void:
	var style := Facade.style_for(c)
	for side in 4:
		var turn := Basis(Vector3.UP, side * PI / 2.0)
		var wide_ := size.x if side % 2 == 0 else size.z
		var deep := size.z if side % 2 == 0 else size.x
		var n := int((wide_ - 1.0) / 2.6)
		var y := first
		while y < size.y - 0.9:
			for i in n:
				panes.append(Transform3D(turn, c + turn * Vector3((i - (n - 1) / 2.0) * 2.6, y, deep / 2.0 + 0.02)))
				pane_looks.append([style, tone, near])
			y += step

func _windows() -> void:
	var before := get_child_count()
	Facade.cover(self)
	Facade.hang(self)
	merge_since(before)
	Facade.windows(self, panes, pane_looks)

func _block(c: Vector3, size: Vector3, color: Color, solid := true) -> void:
	if size.y >= 2.6 and (solid or c.length() < 200.0):
		Massing.build(self, c, size, color, "plain", true, 0.0, solid)
	else:
		Kit.box(self, size, c + Vector3(0, size.y / 2.0, 0), Kit.mat(color), solid)
		_panes(c, size, 1.7, 3.1, color, false)
	if c.y == 0.0:
		_map(c, Vector2(size.x, size.z), Color("8d8a84"))
		if solid:
			blocks.append({"at": c, "size": size})

## A closed building of any shape on this plot. massing.gd has the shapes.
func _mass(c: Vector3, size: Vector3, color: Color, kind: String, near := true, ground := -1.0) -> void:
	Massing.build(self, c, size, color, kind, near, ground)
	if c.y == 0.0:
		_map(c, Vector2(size.x, size.z), Color("8d8a84"))
		if near:
			blocks.append({"at": c, "size": size})

func _lamp(pos: Vector3, power := 1.6, reach := 9.0) -> OmniLight3D:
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
	return l

## Soft light for a room, on all day.
func _room_light(id: String, pos: Vector3, reach := 8.0, energy := 0.8) -> void:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = Color("ffeeda")
	l.light_energy = energy
	l.omni_range = reach
	add_child(l)
	room_lights.get_or_add(id, []).append(l)

func _tree(pos: Vector3, h := 3.4, kind := "") -> void:
	Flora.tree(self, pos, h / 3.4, kind)
	Fitted.trunk(get_child(-1))
	trees.append(Vector3(pos.x, h, pos.z))

func _bench(pos: Vector3, yaw: float) -> void:
	frail("bench", Transform3D(Basis(Vector3.UP, yaw), pos), Vector3(1.8, 0.85, 0.6), Vector3(0, 0.42, 0), func(n: Node3D) -> void: n.add_child(Bench.instantiate()))
	for x: float in [-0.4, 0.35]:
		seats.append({"pos": pos + Vector3(x, 0, 0.15).rotated(Vector3.UP, yaw), "yaw": yaw, "high": 0.45})

# --- Streets -----------------------------------------------------------------

func _road_works(c: Vector3) -> void:
	for z: float in [-2.8, 0.0, 2.8]:
		frail("board", Transform3D(Basis.IDENTITY, c + Vector3(1.6, 0, z)), Vector3(0.15, 0.5, 2.4), Vector3(0, 0.8, 0), func(n: Node3D) -> void:
			Kit.box(n, Vector3(0.15, 0.5, 2.4), Vector3(0, 0.8, 0), Kit.mat(Color("e8762c")))
			Kit.box(n, Vector3(0.17, 0.16, 2.4), Vector3(0, 0.8, 0), Kit.mat(PAINT)))
	_flat(Vector2(2.2, 2.6), c + Vector3(-0.4, 0, -1.2), Color("5a4636"), 0.03)
	Kit.blob(self, c + Vector3(0.2, 0.1, -2.8), Vector3(0.9, 0.6, 0.7), Kit.mat(Color("6b5442")), 9, 0.1)
	for z: float in [-2.8, -1.2, 0.4, 2.0]:
		Loose.cone(self, c + Vector3(-2.0, 0, z))

# --- Masjid ------------------------------------------------------------------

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
	Joinery.stamp(self, "slide", g + Vector3(2.6, 0.24, 1.4), 0.0, Joinery.slide).position.y = 0.03
	# Cats' corner, bin and the lost toy's spot.
	Kit.put(self, Kit.lathe([Vector2(0, 0), Vector2(0.2, 0), Vector2(0.26, 0.1), Vector2(0.2, 0.08), Vector2(0, 0.06)], 12), Kit.mat(Color("5b8fb0")), Vector3(-28.4, 0.03, 12.6))
	for i in 3:
		Flora.bush(self, Vector3(-30.2 + i * 0.9, 0.5, 11.0), Vector3(0.7, 0.55, 0.6))
	frail("bin", Transform3D(Basis.IDENTITY, Vector3(-7.4, 0, 13.4)), Vector3(0.5, 0.85, 0.5), Vector3(0, 0.42, 0), func(n: Node3D) -> void: n.add_child(Bin.instantiate()))
	_place("bench", Vector3(-9.2, 0, 9.0), 1.6)
	_place("bin", Vector3(-7.4, 0, 13.4), 1.7, 1.5)
	_place("cat_bowl", Vector3(-28.4, 0, 12.6), 1.7, 1.2)
	_place("toy", Vector3(-18.4, 0, 21.5), 1.6, 1.0)

## Boxes, a ball and cones that can be pushed about.
func _things() -> void:
	for p: Array in [[Vector3(17.2, 0, 6.6), 0.5], [Vector3(17.8, 0, 6.7), 0.45], [Vector3(17.45, 0.5, 6.65), 0.4], [Vector3(47.2, 0, 14.6), 0.55], [Vector3(47.3, 0.56, 14.6), 0.45], [Vector3(80.0, 0, 14.2), 0.5], [Vector3(80.7, 0, 14.4), 0.5], [Vector3(70, 0, -65.5), 0.55]]:
		Loose.crate(self, p[0], p[1])
	Loose.ball(self, Vector3(-22, 0, 17), 0.16, Color("3d86b3"))
	ladders.append({"foot": Vector3(-83.0, 0, 27.5), "top": 6.4, "out": Vector3(1, 0, 0)})
	for l: Dictionary in ladders:
		_ladder(l)

const RUNG := 0.245  # As far apart as in the recorded climb.
const RUNG_FIRST := 0.235
const LADDER_OFF := 0.32  # The rungs before the middle of whoever uses it.
const LADDER_WIDE := 0.24  # To each side.

func _ladder(l: Dictionary) -> void:
	var out: Vector3 = l["out"]
	var side := Vector3(-out.z, 0, out.x)
	var steel := Kit.mat(Color("8d9499"), 0.4)
	var at: Vector3 = l["foot"] + out * LADDER_OFF
	for s: float in [-LADDER_WIDE, LADDER_WIDE]:
		Kit.limb(self, at + side * s, at + side * s + Vector3(0, l["top"] + 1.0, 0), 0.028, 0.028, steel, 6)
	for i in int(float(l["top"]) / RUNG):
		Kit.limb(self, at - side * LADDER_WIDE + Vector3(0, RUNG_FIRST + i * RUNG, 0), at + side * LADDER_WIDE + Vector3(0, RUNG_FIRST + i * RUNG, 0), 0.018, 0.018, steel, 5)

# --- Surroundings ------------------------------------------------------------

## The end of what one can enter. Nobody sees it, so nobody is hurt by it either.
func _end_of_world(size: Vector3, at: Vector3) -> void:
	Kit.block(self, size, at).set_meta("edge", true)

func _bounds() -> void:
	if wide:
		# West of the railway lies the airport, south of the river.
		_end_of_world(Vector3(1, 20, 580), Vector3(outer[1] + 0.5, 6, 60))
		_end_of_world(Vector3(1, 20, 375), Vector3(outer[0] - 0.5, 6, -39))
		_end_of_world(Vector3(1, 20, 196), Vector3(-350.5, 6, 247))
		_end_of_world(Vector3(127, 20, 1), Vector3(-287, 6, 149.0))
		# To the north lies the part of the island that is open. Its edges are walls nobody sees, until the next district is built.
		var open := Roads.OPEN
		for s: float in [-1.0, 1.0]:
			var side := open.position.x if s < 0.0 else open.end.x
			_end_of_world(Vector3(1, 20, open.size.y), Vector3(side + s * 0.5, 6, open.get_center().y))
			_end_of_world(Vector3(absf(side) - outer[1], 20, 1), Vector3(s * (absf(side) + outer[1]) / 2.0, 6, outer[2] + 0.5))
		_end_of_world(Vector3(open.size.x, 20, 1), Vector3(open.get_center().x, 6, open.position.y - 0.5))
		Kit.block(self, Vector3(900, 6, 520), Vector3(0, -3, -580))
		_end_of_world(Vector3(580, 20, 1), Vector3(-62, 6, outer[3] + 0.5))
		Kit.block(self, Vector3(900, 6, 420), Vector3(0, -3, -110))
		Kit.block(self, Vector3(900, 1, 60), Vector3(0, -3.5, 122))
		return
	for s: float in [-1.0, 1.0]:
		Kit.block(self, Vector3(1, 6, EDGE * 2 + 12), Vector3(s * (EDGE + 0.5), 3, 2))
	Kit.block(self, Vector3(EDGE * 2 + 2, 6, 1), Vector3(0, 3, -EDGE - 0.5))
	Kit.block(self, Vector3(EDGE * 2 + 2, 9, 1), Vector3(0, 1.5, 143.5))
	for s: float in [-1.0, 1.0]:
		Kit.block(self, Vector3(1, 9, 50), Vector3(s * (EDGE + 0.5), 1.5, 121))
	# The ground itself, open where the river runs.
	Kit.block(self, Vector3(700, 6, 420), Vector3(0, -3, -110))
	Kit.block(self, Vector3(700, 6, 420), Vector3(0, -3, 354))
	Kit.block(self, Vector3(700, 1, 60), Vector3(0, -3.5, 122))

const RIVER := Rect2(-260, 100, 520, 44)
const LEVEL := -0.6

## The river, with a stone bank on both sides and things that drift in it.
func river() -> void:
	var bed := Kit.mat(Color("4a4f45"))
	Kit.box(self, Vector3(RIVER.size.x, 0.1, 44), Vector3(0, -3.0, 122), bed)
	for z: float in [99.95, 144.05]:
		Kit.box(self, Vector3(RIVER.size.x, 3.2, 0.1), Vector3(0, -1.6, z), Kit.mat(Color("8f8a81")))
	# A low stone step along both banks, so that a swimmer can climb out.
	if wide:
		for x: float in [-300.0, 300.0]:
			Kit.box(self, Vector3(80, 0.1, 44), Vector3(x, -3.0, 122), bed)
			for z: float in [99.95, 144.05]:
				Kit.box(self, Vector3(80, 3.2, 0.1), Vector3(x, -1.6, z), Kit.mat(Color("8f8a81")))
	for part: Vector3 in [Vector3(-137, 246, 100.45), Vector3(127, 266, 100.45), Vector3(0, 520, 143.55)]:
		Kit.box(self, Vector3(part.y, 2.8, 0.9), Vector3(part.x, -1.65, part.z), Kit.mat(Color("a39e93")), true)
	var plane := PlaneMesh.new()
	plane.size = Vector2(130, 44)
	plane.subdivide_width = 90
	plane.subdivide_depth = 30
	for i in (6 if wide else 4):
		var part := Kit.put(self, plane, Kit.water_mat(Vector2(1.0, 0.0), 0.075), Vector3((-325 if wide else -195) + i * 130, LEVEL, 122))
		part.set_meta("keep", true)
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_map(Vector3(0, 0, 122), Vector2(RIVER.size.x, 44), Color("5f9fb5"))
	waters.append({"id": "river", "rect": RIVER, "level": LEVEL, "bed": -2.95, "flow": Vector2(0.12, 0)})
	for p: Array in [[Vector3(-17, 0, 104), 0.5], [Vector3(8, 0, 107), 0.6], [Vector3(30, 0, 103), 0.45]]:
		Loose.crate(self, p[0], p[1])
	Loose.ball(self, Vector3(-4, 0, 103), 0.22, Color("d9772f"))

## The water at this point, or nothing.
func water_at(p: Vector3) -> Dictionary:
	for w in waters:
		if (w["rect"] as Rect2).has_point(Vector2(p.x, p.z)):
			return w
	return {}
