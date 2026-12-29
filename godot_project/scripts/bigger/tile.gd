extends "res://scripts/world/city_world.gd"
## One square of the bigger world. It is a small city_world of its own, so that the whole present kit (massing, facades, lamps,
## trees, shop fronts) works in it without a change. A house is built straight, then turned to its street.

const Ribbons := preload("res://scripts/bigger/ribbons.gd")
const Lines := preload("res://scripts/world/street_line.gd")
const ShopNames := preload("res://scripts/world/shop_names.gd")
const Doors := [Color("6f4d34"), Color("1f7a78"), Color("7c2f3d"), Color("3f6f8c")]
const SHOPS := {"grocer": ["Grocer", "3f8a4f"], "cafe": ["Coffee House", "7a4a2a"], "restaurant": ["Kitchen", "b5552e"], "bakery": ["Bakery", "c98a2e"], "clothes": ["Clothes", "7c2f3d"], "barber": ["Barber", "3f6f8c"], "pharmacy": ["Pharmacy", "2f8f86"], "clinic": ["Clinic", "c23b2e"], "school": ["School", "5b5fa8"], "police": ["Police", "2f4f7f"], "bank": ["Bank", "1f4a3c"], "gym": ["Gym", "8a5a80"], "bookshop": ["Books", "5a3a28"], "garage": ["Garage", "4b5157"], "fuel": ["Fuel", "c23b2e"], "market": ["Market", "d9772f"], "masjid": ["Masjid", "1f7a78"], "flats_over_shops": ["Shop", "8a5a3c"]}

var lights := {}  # Junction: its traffic lights, for traffic.gd.
var laid := {}  # How many of each piece of street_kit.gd, for the tests.
var spent := {}  # Milliseconds for each part of the work.

func make(ribbons: Ribbons, square: Vector2i, plots: Array, kinds: Array) -> void:
	wide = true
	rng.seed = hash(square)
	Kit.building = true
	var t := Time.get_ticks_usec()
	_ground(ribbons, square)
	t = _lap("ground", t)
	for p: Array in plots:
		_plot(p, kinds[int(p[7])])
	t = _lap("houses", t)
	_along(ribbons, square)
	_junctions(ribbons, square)
	t = _lap("street things", t)
	merge_since(0)
	t = _lap("joining", t)
	var before := get_child_count()
	Facade.hang(self)
	Facade.windows(self, panes, pane_looks)
	merge_since(before)  # Not from 0: what is joined already would lose its colours.
	t = _lap("fronts", t)
	Kit.finish()
	for one: Array in street:
		laid[one[0]] = int(laid.get(one[0], 0)) + 1
	StreetKit.draw(self)
	t = _lap("to the card", t)
	# Only needed while it is built.
	for list: Array in [bays, panes, pane_looks, porches, hung, towers, map_shapes, fronts]:
		list.clear()

static var done := ""  # The last part of the work that is finished, for tests/soak.gd.

func _lap(what: String, from: int) -> int:
	done = what
	var now := Time.get_ticks_usec()
	spent[what] = float(spent.get(what, 0.0)) + (now - from) / 1000.0
	return now

func _ground(ribbons: Ribbons, square: Vector2i) -> void:
	var pile := Ribbons.Pile.new()
	for r: Array in ribbons.runs.get(square, []):
		ribbons.build_run(pile, r)
	for n: int in ribbons.spots.get(square, []):
		ribbons.build_node(pile, n, self)
	for id: String in pile.v:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = pile.v[id]
		a[Mesh.ARRAY_NORMAL] = pile.n[id]
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		var mi := Kit.put(self, mesh, Ribbons.material(id))
		mi.set_meta("keep", true)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var size := ribbons.tile
	var mid := (Vector2(square) + Vector2(0.5, 0.5)) * size
	var lawn := PlaneMesh.new()
	lawn.size = Vector2(size, size)
	Kit.put(self, lawn, _lawn(), Vector3(mid.x, -0.05, mid.y)).set_meta("keep", true)  # What one stands on is the floor of the world, see city_world.gd.

static var _grass: Material

static func _lawn() -> Material:
	if _grass == null:
		_grass = Kit.lawn_mat(GRASS)
	return _grass

## [x, z, width, depth, height, yaw, use, district, colour]
func _plot(p: Array, kind: String) -> void:
	var c := Vector3(p[0], 0, p[1])
	var size := Vector3(p[2], p[4], p[3])
	var before := get_child_count()
	var was := [panes.size(), bays.size(), porches.size(), hung.size()]
	var tone := Color(p[8])
	var shape: String = {"downtown": "tower", "suburb": "house", "old": "old", "town": "old", "village": "old", "neon": "front", "industry": "low", "port": "low"}.get(kind, "front")
	if shape == "house" and size.y > 5.5:
		size.y = 6.2
	_mass(c, size, tone, shape, true, 4.1 if shape == "tower" else -1.0)
	var front := c + Vector3(0, 0, size.z / 2.0 + 0.02)
	var garden := 5.5 if kind == "suburb" else 1.2
	Kit.box(self, Vector3(size.x + 0.6, 0.3, size.z + 1.2), c + Vector3(0, -0.155, 0.4), Kit.mat(Color("b3aea3"), 0.95))
	var use: String = p[6]
	if SHOPS.has(use) and shape != "house":
		Districts._shopfront(self, front, 0.0, minf(size.x - 2.6, 9.0), ShopNames.at(use, SHOPS[use][0], Vector2(p[0], p[1])), Color(SHOPS[use][1]))
		Districts._door(self, front + Vector3(size.x / 2.0 - 1.4, 0, 0), 0.0, Doors[absi(int(c.x)) % 4])
	else:
		Districts._door(self, front + Vector3(size.x * 0.12, 0, 0), 0.0, Doors[absi(int(c.x)) % 4])
	Kit.box(self, Vector3(1.8 if kind == "suburb" else size.x, 0.3, garden + 0.4), front + Vector3(size.x * 0.12 if kind == "suburb" else 0.0, -0.157, garden / 2.0), Kit.mat(Color("bdb7ab"), 0.95))
	if kind == "suburb":
		for s: float in [-1.0, 1.0]:  # A low wall with a gap for the path.
			var from := s * (size.x / 2.0 + 1.5)
			var to := size.x * 0.12 + s * 1.1
			frail("wall", Transform3D(Basis.IDENTITY, front + Vector3((from + to) / 2.0, -0.2, garden)), Vector3(absf(from - to), 0.95, 0.22), Vector3(0, 0.47, 0), func(n: Node3D) -> void:
				Kit.box(n, Vector3(absf(from - to), 0.95, 0.22), Vector3(0, 0.47, 0), Kit.mat(tone.darkened(0.06))))
		_tree(front + Vector3(-size.x * 0.34, -0.2, garden * 0.55), rng.randf_range(2.6, 3.6), "garden")
		for k in 3:
			Flora.bush(self, front + Vector3(-size.x * 0.1 + k * 0.9 - 2.0, 0.2, 0.7), Vector3(0.45, 0.4, 0.4))
	# The turn. Everything of this house moves round its middle.
	var turn := Transform3D(Basis.IDENTITY, c) * Transform3D(Basis(Vector3.UP, deg_to_rad(p[5])), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -c)
	for i in range(before, get_child_count()):
		var n := get_child(i) as Node3D
		n.transform = turn * n.transform
	for i in range(was[0], panes.size()):
		panes[i] = turn * panes[i]
	for i in range(was[1], bays.size()):
		bays[i][1] = turn * (bays[i][1] as Transform3D)
	for i in range(was[2], porches.size()):
		porches[i][1] = turn * (porches[i][1] as Transform3D)
	for i in range(was[3], hung.size()):
		hung[i][0]["at"] = turn * (hung[i][0]["at"] as Vector3)
		hung[i][0]["yaw"] += deg_to_rad(p[5])

## Everything along the roads: what street_line.gd puts there, bus stops, trees and parked cars.
func _along(ribbons: Ribbons, square: Vector2i) -> void:
	for b: Dictionary in Streets.STOPS:
		var stop := Streets.stop_place(b)
		if b.has("isle") and ribbons.key(Vector2(stop.x, stop.z)) == square:
			Streets._bus_stop(self, b)
	for r: Array in ribbons.runs.get(square, []):
		ribbons.dress(self, r)
		var i: int = r[0]
		var kind: String = ribbons.edges[i]["kind"]
		if not kind in ["street", "avenue"]:
			continue
		var half: float = ribbons.kinds[kind]["half"]
		var k := ceili(r[1] / 13.0)
		while k * 13.0 < r[2]:
			var s := k * 13.0
			if s > ribbons.trims[i][0] + 2.0 and s < ribbons.long(i) - ribbons.trims[i][1] - 2.0:
				var side := Lines.side_at(k)
				var out := Ribbons.right(ribbons.heading(i, s)) * side
				var p := ribbons.point(i, s) + out * (half + 0.62)
				var at := Vector3(p.x, 0, p.y)
				if not Lines.has_lamp(k) and (kind == "avenue" or k % 3 == 0) and not Streets.STOPS.any(func(b: Dictionary) -> bool: return b.has("isle") and Streets.stop_place(b).distance_to(at) < 5.0):
					_tree(at, rng.randf_range(2.6, 3.4), "street")
					StreetKit.lay(self, "pit", Transform3D(Basis.IDENTITY, at + Vector3(0, 0.012, 0)))
				if kind == "street" and rng.randf() < 0.35:
					var q := ribbons.point(i, s + 4.0) + Ribbons.right(ribbons.heading(i, s + 4.0)) * side * (half - 1.05)
					var h := ribbons.heading(i, s + 4.0) * side
					Streets.parked(self, ["car", "car", "van", "pickup"][rng.randi() % 4], Vector3(q.x, Ribbons.DEEP, q.y), atan2(-h.x, -h.y), Color(["c9ccd0", "33506e", "e9e6de", "7a2f34", "23272c", "6f7a5c"][rng.randi() % 6]))
			k += 1

## Traffic lights and street names.
func _junctions(ribbons: Ribbons, square: Vector2i) -> void:
	for i: int in ribbons.spots.get(square, []):
		var n := Vector2i(i, Roads.Graph.ISLAND)
		var net := Roads.net()
		if not net.free.has(n) or net.free[n].size() < 3:
			continue
		lights[n] = net.free[n].map(func(from: Vector2i) -> Dictionary: return Traffic.signal_at(self, self, n, from))
		# The names stand on a corner between two streets that are not the same one.
		var arms: Array = ribbons.arms[i]
		for k in arms.size():
			var a: Dictionary = arms[k]
			var b: Dictionary = arms[(k + 1) % arms.size()]
			var one: String = ribbons.edges[a["edge"]]["name"]
			var two: String = ribbons.edges[b["edge"]]["name"]
			if one == two or a["walk"] < 1.0 or b["walk"] < 1.0:
				continue
			var way: Vector2 = a["way"]
			var p := Vector2(ribbons.nodes[i][0], ribbons.nodes[i][1]) + way * (float(a["trim"]) + 0.8) + Ribbons.right(way) * (float(a["half"]) + 1.0)
			Streets._street_names(self, Vector3(p.x, 0, p.y), one, two, atan2(-way.y, way.x), atan2(-b["way"].y, b["way"].x))
			break
