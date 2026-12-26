extends RefCounted
## Roads, pavements, kerbs, crossings, street lamps, signs, bus stops and parked cars.

const Kit := preload("res://scripts/world/kit.gd")
const Car := preload("res://scripts/world/car.gd")
const Roads := preload("res://scripts/world/roads.gd")

const ASPHALT := Color("55585d")
const PAVING := Color("b3aea3")
const PAINT := Color("e4e2da")
const KERB := Color("c8c5bc")
const METAL := Color("3b4046")

## Each stop lies on the lane from a to b, `s` metres along it.
const STOPS := [
	{"id": "stop_home", "name": "Home", "a": Vector2i(2, 2), "b": Vector2i(1, 2), "s": 21.0},
	{"id": "stop_school", "name": "School Road", "a": Vector2i(0, 2), "b": Vector2i(0, 1), "s": 14.0},
	{"id": "stop_clinic", "name": "Clinic", "a": Vector2i(2, 0), "b": Vector2i(3, 0), "s": 14.0},
	{"id": "stop_shops", "name": "East Side", "a": Vector2i(4, 1), "b": Vector2i(4, 2), "s": 14.0},
	{"id": "stop_market", "name": "Market", "a": Vector2i(4, 2), "b": Vector2i(4, 3), "s": 14.0},
	{"id": "stop_river", "name": "Riverside", "a": Vector2i(3, 4), "b": Vector2i(2, 4), "s": 14.0},
	{"id": "stop_park", "name": "Library", "a": Vector2i(2, 4), "b": Vector2i(2, 3), "s": 18.0},
]

static func build(w: Node3D) -> void:
	w._flat(Vector2(420, 310), Vector3(0, 0, -55), PAVING, 0.0, Kit.ground_mat(PAVING, 0.6))
	w._flat(Vector2(420, 66), Vector3(0, 0, 177), PAVING, 0.0, Kit.ground_mat(PAVING, 0.6))
	var tar := Kit.ground_mat(ASPHALT)
	var from: float = Roads.LINES[0] - Roads.HALF
	var to: float = Roads.LINES[-1] + Roads.HALF
	for i in Roads.LINES.size():
		var k: float = Roads.LINES[i]
		w._flat(Vector2(to - from, 7), Vector3(0, 0, k), ASPHALT, 0.012, tar)
		var last: float = Roads.LINES[3] + Roads.HALF if i == 1 else to
		w._flat(Vector2(7, last - from), Vector3(k, 0, (from + last) / 2.0), ASPHALT, 0.016, tar)
	for e: Array in Roads.edges():
		_road(w, e[0], e[1])
	for n: Vector2i in Roads.nodes():
		_corner(w, n)
	for p: Vector3 in [Vector3(-9, 0, 1.2), Vector3(1.0, 0, -10), Vector3(16, 0, 1.4), Vector3(-1.1, 0, 15), Vector3(-38.5, 0, -20), Vector3(41, 0, 18), Vector3(-60, 0, 38.4), Vector3(60, 0, -38)]:
		Kit.put(w, Kit.lathe([Vector2(0.36, 0), Vector2(0.36, 0.012), Vector2(0, 0.012)], 18), Kit.mat(Color("3a3d41"), 0.6), p + Vector3(0, 0.017, 0))
	for p: Array in [["van", Vector3(24.5, 0, -2.4), -PI / 2, "e9e6de"], ["car", Vector3(12.0, 0, 2.4), PI / 2, "33506e"]]:
		parked(w, p[0], p[1], p[2], Color(p[3]))
	for s: Dictionary in STOPS:
		_bus_stop(w, s)
	# Street names, on the corner by the masjid.
	_street_names(w, Vector3(4.2, 0, -4.2), "Noor Street", "School Road")
	_street_names(w, Vector3(43.7, 0, 43.7), "Market Street", "River Road")
	_street_names(w, Vector3(-43.7, 0, -43.7), "Garden Street", "Clinic Road")

static func parked(w: Node3D, kind: String, pos: Vector3, yaw: float, color: Color) -> void:
	var car := Car.build(kind, color)
	car.position = pos
	car.rotation.y = yaw
	w.add_child(car)
	Kit.block(car, Vector3(1.8, 1.5, 4.2), Vector3(0, 0.75, 0))

## Lane marks, kerbs, crossings and lamps of one road.
static func _road(w: Node3D, a: Vector2i, b: Vector2i) -> void:
	var from := Roads.at(a)
	var d := Roads.heading(a, b)
	var side := Roads.right_of(d)
	var length := from.distance_to(Roads.at(b))
	var along := absf(d.x) > 0.5
	var kerb := Kit.mat(KERB)
	var k := 8.5
	while k < length - 7.5:
		w._flat(Vector2(1.5, 0.14) if along else Vector2(0.14, 1.5), from + d * k, PAINT, 0.03)
		k += 3.0
	var run := length - 11.6
	for s: float in [-1.0, 1.0]:
		Kit.box(w, Vector3(run, 0.08, 0.18) if along else Vector3(0.18, 0.08, run), from + d * length / 2.0 + side * s * 3.55 + Vector3(0, 0.04, 0), kerb)
	for end: Array in [[from, d], [Roads.at(b), -d]]:
		var n: Vector2i = a if end[1] == d else b
		if Roads.neighbours(n).size() < 3:
			continue
		for i in 6:
			w._flat(Vector2(1.6, 0.55) if along else Vector2(0.55, 1.6), end[0] + end[1] * 4.8 + side * (-2.75 + i * 1.1), PAINT, 0.032)
		if Roads.open(a, b):
			w._flat(Vector2(0.3, 3.2) if along else Vector2(3.2, 0.3), end[0] + end[1] * 6.2 - Roads.right_of(end[1]) * 1.75, PAINT, 0.032)
	var count := int(length / 17.0)
	for i in count:
		var s := 1.0 if i % 2 == 0 else -1.0
		var at := from + d * (length * (i + 0.8) / (count + 0.6))
		if absf(at.x) < 34.0 and absf(at.z) < 1.0 and s > 0.0 and at.x > 0.0:
			continue
		_lamp(w, at + side * s * 4.0, -side * s * 1.2)

## Closes the kerb where a junction has no road on one side.
static func _corner(w: Node3D, n: Vector2i) -> void:
	for d: Vector2i in Roads.DIRS:
		if not Roads.has_road(n, n + d):
			var out := Vector3(d.x, 0, d.y)
			var side := Roads.right_of(out)
			Kit.box(w, Vector3(absf(side.x) * 11.8 + 0.18 * absf(out.x), 0.08, absf(side.z) * 11.8 + 0.18 * absf(out.z)), Roads.at(n) + out * 3.55 + Vector3(0, 0.04, 0), Kit.mat(KERB))

static func _lamp(w: Node3D, pos: Vector3, over: Vector3) -> void:
	var metal := Kit.mat(METAL, 0.5)
	Kit.limb(w, pos, pos + Vector3(0, 0.7, 0), 0.12, 0.1, metal, 8)
	Kit.limb(w, pos, pos + Vector3(0, 5.0, 0), 0.08, 0.05, metal, 8)
	Kit.limb(w, pos + Vector3(0, 5.0, 0), pos + over + Vector3(0, 5.15, 0), 0.05, 0.04, metal, 6)
	Kit.box(w, Vector3(0.5, 0.1, 0.5), pos + over + Vector3(0, 5.16, 0), metal)
	Kit.box(w, Vector3(0.42, 0.04, 0.42), pos + over + Vector3(0, 5.1, 0), Kit.night_mat("street_lamp", Color("e6e2d6"), Color("ffdca4"), 2.5))
	Kit.block(w, Vector3(0.25, 3, 0.25), pos + Vector3(0, 1.5, 0))
	w._lamp(pos + over + Vector3(0, 4.7, 0), 2.4, 12.0)

static func _street_names(w: Node3D, c: Vector3, one: String, two: String) -> void:
	Kit.limb(w, c, c + Vector3(0, 3.0, 0), 0.04, 0.04, Kit.mat(METAL, 0.5), 6)
	Kit.block(w, Vector3(0.15, 3, 0.15), c + Vector3(0, 1.5, 0))
	for n: Array in [[one, 2.85, 0.0], [two, 2.55, PI / 2]]:
		w.sign_board(c + Vector3(0, n[1], 0) + Vector3(0.6, 0, 0).rotated(Vector3.UP, n[2]), n[2], n[0], Vector2(1.4, 0.26), Color("1f6b52"), true)

static func stop_place(s: Dictionary) -> Vector3:
	return Roads.lane(s["a"], s["b"], s["s"]) + Roads.right_of(Roads.heading(s["a"], s["b"])) * 3.4

static func _bus_stop(w: Node3D, s: Dictionary) -> void:
	var d := Roads.heading(s["a"], s["b"])
	var n := Node3D.new()
	n.position = Roads.lane(s["a"], s["b"], s["s"]) + Roads.right_of(d) * 4.7
	n.rotation.y = atan2(-Roads.right_of(d).x, -Roads.right_of(d).z)  # Opens towards the road.
	w.add_child(n)
	var metal := Kit.mat(METAL, 0.5)
	for x: float in [-1.6, 1.6]:
		Kit.limb(n, Vector3(x, 0, -0.5), Vector3(x, 2.4, -0.5), 0.05, 0.05, metal, 6)
		Kit.box(n, Vector3(0.05, 1.7, 0.7), Vector3(x, 1.2, -0.15), w.Fittings.glass(), true)
	Kit.box(n, Vector3(3.2, 1.7, 0.05), Vector3(0, 1.2, -0.5), w.Fittings.glass(), true)
	Kit.box(n, Vector3(3.6, 0.1, 1.5), Vector3(0, 2.45, 0.05), metal)
	Kit.box(n, Vector3(2.4, 0.08, 0.35), Vector3(0, 0.48, -0.25), Kit.mat(Color("8a6748")), true)
	for x: float in [-0.9, 0.9]:
		Kit.box(n, Vector3(0.08, 0.45, 0.25), Vector3(x, 0.23, -0.25), metal)
	Kit.limb(n, Vector3(2.4, 0, 0.6), Vector3(2.4, 2.8, 0.6), 0.04, 0.04, metal, 6)
	w.sign_board(n.position + n.basis * Vector3(2.4, 2.6, 0.62), n.rotation.y, s["name"], Vector2(1.1, 0.42), Color("2f7d6b"))
	w._place(s["id"], stop_place(s), 1.9, 2.6)
