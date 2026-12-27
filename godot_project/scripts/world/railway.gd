extends RefCounted
## The ring railway round the open city: track, stations, fences and the crossing to the airport.
## Everything asks `at(d)` where the track is, d metres from the start. The city is always on the left of the train.

const Kit := preload("res://scripts/world/kit.gd")
const Airport := preload("res://scripts/world/airport.gd")
const X := 221.5
const NORTH := -221.5
const SOUTH := 341.5
const R := 16.0
const ARC := PI * R / 2.0
const STEP := 0.40  # Height of a platform.
const LONG := 36.0
const STATIONS := [["bazaar", "Bazaar Station", 0, -44.0], ["gardens", "West Gardens Station", 1, 4.0], ["airport", "Airport Station", 1, 262.0], ["forest", "Forest Halt", 2, 118.0], ["docks", "Docks Station", 3, 186.0], ["works", "The Works Station", 3, 40.0], ["downtown", "Downtown Station", 3, -128.0]]
const AVENUES: Array[float] = [-88.0, 88.0]  # x of the two avenues that lead north into the island.
const CROSSING := 220.0  # z of the road to the airport, on the west side.

static func total() -> float:
	return 2.0 * (2.0 * X - 2.0 * R) + 2.0 * (SOUTH - NORTH - 2.0 * R) + 4.0 * ARC

## [place, heading] at d metres along the ring.
static func at(d: float) -> Array:
	d = fposmod(d, total())
	var wide := 2.0 * X - 2.0 * R
	var deep := SOUTH - NORTH - 2.0 * R
	var p := Vector3(X - R, 0, NORTH)
	var h := Vector3(-1, 0, 0)
	for i in 4:
		var long := wide if i % 2 == 0 else deep
		if d <= long:
			return [p + h * d, h]
		d -= long
		p += h * long
		var l := Vector3(h.z, 0, -h.x)
		if d <= ARC:
			var a := d / R
			return [p + h * R * sin(a) + l * R * (1.0 - cos(a)), h * cos(a) + l * sin(a)]
		d -= ARC
		p += (h + l) * R
		h = l
	return [p, h]

static func left(h: Vector3) -> Vector3:
	return Vector3(h.z, 0, -h.x)

## Metres along the ring for a place on one of the four sides, given as x or z.
static func along(side: int, v: float) -> float:
	var wide := 2.0 * X - 2.0 * R
	var deep := SOUTH - NORTH - 2.0 * R
	match side:
		0: return X - R - v
		1: return wide + ARC + v - (NORTH + R)
		2: return wide + deep + 2.0 * ARC + v + X - R
	return 2.0 * wide + deep + 3.0 * ARC + SOUTH - R - v

static func build(w: Node3D) -> void:
	for s: Array in STATIONS:
		w.rail.append({"id": s[0], "name": s[1], "d": along(s[2], s[3])})
	for part in 8:
		var before := w.get_child_count()
		_track(w, total() * part / 8.0, total() * (part + 1) / 8.0)
		w.merge_since(before)
	for s: Dictionary in w.rail:
		var before := w.get_child_count()
		_station(w, s)
		w.merge_since(before)

## All level crossings: [metres along the ring, half the width of the road].
static func crossings() -> Array:
	return [[along(1, CROSSING), 3.5]] + AVENUES.map(func(x: float) -> Array: return [along(0, x), 7.0])

static func _near_station(w: Node3D, d: float) -> bool:
	return w.rail.any(func(s: Dictionary) -> bool: return absf(d - s["d"]) < LONG / 2.0 + 1.0)

static func _turned(w: Node3D, p: Vector3, h: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = p
	n.rotation.y = atan2(h.x, h.z)
	w.add_child(n)
	return n

static func _track(w: Node3D, from: float, to: float) -> void:
	var stone := Kit.mat(Color("8d877c"), 1.0)
	var steel := Kit.mat(Color("9aa0a3"), 0.3)
	var wood := Kit.mat(Color("5c4a3a"))
	var wire := Kit.mat(Color("4d5a55"), 0.6)
	var d := from
	var cross := crossings()
	while d < to - 0.01:
		var straight: bool = (at(d)[1] as Vector3).dot(at(d + 8.0)[1]) > 0.999
		var long := minf(8.0 if straight else 3.0, to - d)
		var a: Vector3 = at(d)[0]
		var b: Vector3 = at(d + long)[0]
		var h := (b - a).normalized()
		var n := _turned(w, (a + b) / 2.0, h)
		var wet := a.z > 97.0 and a.z < 146.0
		var span := a.distance_to(b) + 0.12
		if wet:
			Kit.box(n, Vector3(6.0, 0.6, span), Vector3(0, -0.32, 0), Kit.mat(Color("b9b2a3")), true)
			for s: float in [-2.9, 2.9]:
				Kit.box(n, Vector3(0.12, 0.9, span), Vector3(s, 0.45, 0), wire, true)
			if int(d / 8.0) % 2 == 0:
				Kit.limb(n, Vector3(0, -3.4, 0), Vector3(0, -0.5, 0), 1.0, 0.9, Kit.mat(Color("a8a192")), 10)
		else:
			w._map((a + b) / 2.0, Vector2(absf(h.x) * span + absf(h.z) * 2.6, absf(h.z) * span + absf(h.x) * 2.6), Color("4e4a45"))
		Kit.box(n, Vector3(3.4, 0.14, span), Vector3(0, 0.07, 0), stone)
		for s: float in [-0.72, 0.72]:
			Kit.box(n, Vector3(0.09, 0.14, span), Vector3(s, 0.25, 0), steel)
		for i in int(long / 1.0):
			Kit.box(n, Vector3(2.4, 0.1, 0.24), Vector3(0, 0.15, -long / 2.0 + 0.5 + i * 1.0), wood)
		# A fence on the side of the city, and one towards the fields.
		var mid := d + long / 2.0
		var open := cross.any(func(c: Array) -> bool: return absf(mid - c[0]) < c[1] + 3.5)
		if not open and not wet and not _near_station(w, mid):
			_fence(n, 7.4, span, wire)
		if not open and not wet and a.z > 146.0 and a.x < -200.0:
			_fence(n, -4.6, span, wire)
		d += long
	for c: Array in cross:
		if from <= c[0] and to > c[0]:
			_crossing(w, c[0], c[1])

static func _fence(n: Node3D, x: float, long: float, m: Material) -> void:
	n.get_parent().frail("wire", Transform3D(Basis.IDENTITY, Vector3(x, 0, 0)), Vector3(0.12, 1.25, long), Vector3(0, 0.625, 0), func(q: Node3D) -> void:
		for y: float in [0.45, 0.8, 1.15]:
			Kit.box(q, Vector3(0.04, 0.04, long), Vector3(0, y, 0), m)
		Kit.box(q, Vector3(0.09, 1.25, 0.09), Vector3(0, 0.62, long / 2.0 - 0.1), m), n)

## The road runs along x here, seen from the crossing. On a road of four lanes each arm closes the half that comes towards it.
static func _crossing(w: Node3D, d: float, half: float) -> void:
	var up := Node3D.new()
	up.position = at(d)[0]
	up.rotation.y = atan2(at(d)[1].x, at(d)[1].z)
	w.add_child(up)
	var c := Vector3.ZERO
	if half < 4.0:
		w._flat(Vector2(26, 7), at(d)[0] + Vector3(-0.5, 0, 0), Color("4a4d52"), 0.03)
	for i in 3:
		Kit.box(up, Vector3(0.9, 0.1, half * 2.0 - 0.4), c + Vector3((i - 1) * 0.95, 0.26, 0), Kit.mat(Color("6f5a48")))
	for s: float in [-1.0, 1.0]:
		var q := s if half < 4.0 else -s
		var p := c + Vector3(s * 4.2, 0, q * (half + 0.5))
		var post: Dictionary = w.frail("signal", Transform3D(Basis.IDENTITY, p), Vector3(0.16, 3, 0.16), Vector3(0, 1.5, 0), func(n: Node3D) -> void:
			Kit.limb(n, Vector3.ZERO, Vector3(0, 3.0, 0), 0.07, 0.07, Kit.mat(Color("d9dbdb")), 8)
			for r: float in [-0.7, 0.7]:
				Kit.box(n, Vector3(0.06, 0.16, 1.3), Vector3(s * 0.08, 2.8, 0), Kit.mat(Color("c23b2e"))).rotation.x = r, up)
		var pole := Node3D.new()
		pole.set_meta("moves", true)
		pole.position = p + Vector3(0, 1.0, 0)
		up.add_child(pole)
		var arm := func(n: Node3D) -> void:
			for i in 5:
				Kit.box(n, Vector3(0.09, 0.12, 1.5), Vector3(0, 0, -q * (0.9 + i * 1.5)), Kit.mat(Color("c23b2e") if i % 2 == 0 else Color("f1eee6")))
		arm.call(pole)
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		cs.shape = BoxShape3D.new()
		(cs.shape as BoxShape3D).size = Vector3(0.3, 1.2, 7.6)
		cs.disabled = true
		body.add_child(cs)
		up.add_child(body)
		body.position = p + Vector3(0, 0.8, -q * 4.0)
		pole.rotation.x = q * 1.4
		w.barriers.append({"pole": pole, "side": q, "shape": cs, "d": d, "stop": up.transform * Vector3(s * 4.6, 0, 0 if half < 4.0 else -s * half / 2.0)})
		# The arm hangs on the post: when the post goes, it falls too.
		post["bears"] = w.frails.size()
		w.frails.append({"kind": "arm", "node": pole, "body": body, "size": Vector3(0.3, 1.2, 7.6), "middle": Vector3(0, -0.2, -q * 4.0), "make": arm, "parts": []})

static func _station(w: Node3D, s: Dictionary) -> void:
	var a := at(s["d"])
	var h: Vector3 = a[1]
	var n := _turned(w, a[0], h)
	var yaw := n.rotation.y
	var to := func(x: float, y: float, z: float) -> Vector3: return n.transform * Vector3(x, y, z)
	# Seen from the train the platform is on the left, which is +X here.
	Kit.box(n, Vector3(4.8, STEP, LONG), Vector3(3.95, STEP / 2.0, 0), Kit.mat(Color("bdb5a6")), true)
	Kit.box(n, Vector3(0.4, 0.02, LONG), Vector3(2.1, STEP + 0.01, 0), Kit.mat(Color("e6c33a")))
	var ramp := Kit.box(n, Vector3(1.3, 0.1, LONG), Vector3(6.92, STEP / 2.0 - 0.05, 0), Kit.mat(Color("aaa294")), true)
	ramp.rotation.z = -atan2(STEP, 1.2)
	w._map(to.call(4.0, 0, 0), Vector2(absf(h.x) * LONG + absf(h.z) * 5.0, absf(h.z) * LONG + absf(h.x) * 5.0), Color("cfc8ba"))
	var steel := Kit.mat(Color("3f5d63"), 0.5)
	for z: float in [-9.0, -3.0, 3.0, 9.0]:
		Kit.limb(n, Vector3(5.6, STEP, z), Vector3(5.6, 3.5, z), 0.08, 0.08, steel, 8)
		Kit.limb(n, Vector3(5.6, 3.1, z), Vector3(3.0, 3.6, z), 0.05, 0.05, steel, 6)
		Kit.block(n, Vector3(0.2, 3, 0.2), Vector3(5.6, 1.5, z))
	var roof := Kit.box(n, Vector3(4.6, 0.12, 22), Vector3(4.2, 3.72, 0), Kit.mat(Color("2f6f7a"), 0.6))
	roof.rotation.z = -0.06
	for z: float in [-6.0, 6.0]:
		w._bench(to.call(5.2, STEP, z), yaw - PI / 2.0)
		w._lamp(to.call(4.0, 3.3, z), 1.8, 11.0)
	w.sign_board(to.call(4.4, 3.0, -11.3), yaw + PI, s["name"], Vector2(3.4, 0.55), Color("2f6f7a"), true)
	w.sign_board(to.call(5.62, 2.6, 0), yaw - PI / 2.0, s["name"], Vector2(4.0, 0.55), Color("2f6f7a"), true)
	# The machine that sells tickets.
	Kit.box(n, Vector3(0.5, 1.6, 0.8), Vector3(5.5, STEP + 0.8, 1.4), Kit.mat(Color("d9772f"), 0.5), true)
	Kit.box(n, Vector3(0.02, 0.45, 0.55), Vector3(5.24, STEP + 1.2, 1.4), Kit.night_mat("ticket", Color("33506e"), Color("8fd0ff"), 1.2))
	s["spot"] = to.call(4.2, STEP, 1.4)
	s["out"] = to.call(4.6, STEP + 0.05, -1.5)
	w.venues["rail_" + str(s["id"])] = {"id": "rail_" + str(s["id"]), "name": s["name"], "at": s["spot"], "door": to.call(9.0, 0, 0), "hours": [0, 24], "who": "", "kind": "rail"}

# --- The train ---------------------------------------------------------------

const CAR := 11.4  # From one coupling to the next.

## One car, 11 metres long, front towards +Z. `end` is 1 for the front, -1 for the back, 0 between.
static func car(_w: Node3D, end: int) -> Node3D:
	var kind: String = {1: "train_front", 0: "train_mid", -1: "train_back"}[end]
	var paint := Color("2f6f7a")
	var out := Airport.craft(kind, paint)
	for z: float in [-2.7, 2.7]:
		var leaf := Node3D.new()
		leaf.name = "Door%d" % (0 if z < 0.0 else 1)
		leaf.position = Vector3(1.34, 0, z)
		out.add_child(leaf)
		Airport.piece(leaf, kind, "door", paint)
	for mi: MeshInstance3D in out.find_children("*", "MeshInstance3D", true, false):
		Kit.fade_far(mi, 600.0, 60.0)
	return out
