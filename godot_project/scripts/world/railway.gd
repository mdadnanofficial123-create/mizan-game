extends RefCounted
## The ring railway round the open city: track, stations, fences and the crossing to the airport.
## Everything asks `at(d)` where the track is, d metres from the start. The city is always on the left of the train.

const Kit := preload("res://scripts/world/kit.gd")
const X := 221.5
const NORTH := -221.5
const SOUTH := 341.5
const R := 16.0
const ARC := PI * R / 2.0
const STEP := 0.40  # Height of a platform.
const LONG := 36.0
const STATIONS := [["bazaar", "Bazaar Station", 0, -44.0], ["gardens", "West Gardens Station", 1, 4.0], ["airport", "Airport Station", 1, 262.0], ["forest", "Forest Halt", 2, 118.0], ["docks", "Docks Station", 3, 186.0], ["works", "The Works Station", 3, 40.0], ["downtown", "Downtown Station", 3, -128.0]]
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
	var cross := along(1, CROSSING)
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
		var open := absf(mid - cross) < 7.0
		if not open and not wet and not _near_station(w, mid):
			_fence(n, 7.4, span, wire)
		if not open and not wet and a.z > 146.0 and a.x < -200.0:
			_fence(n, -4.6, span, wire)
		d += long
	if from <= cross and to > cross:
		_crossing(w, cross)

static func _fence(n: Node3D, x: float, long: float, m: Material) -> void:
	n.get_parent().frail("wire", Transform3D(Basis.IDENTITY, Vector3(x, 0, 0)), Vector3(0.2, 2.2, long), Vector3(0, 1.1, 0), func(q: Node3D) -> void:
		for y: float in [0.45, 0.8, 1.15]:
			Kit.box(q, Vector3(0.04, 0.04, long), Vector3(0, y, 0), m)
		Kit.box(q, Vector3(0.09, 1.25, 0.09), Vector3(0, 0.62, long / 2.0 - 0.1), m), n)

static func _crossing(w: Node3D, d: float) -> void:
	var c: Vector3 = at(d)[0]
	w._flat(Vector2(26, 7), Vector3(c.x - 0.5, 0, c.z), Color("4a4d52"), 0.03)
	for i in 3:
		Kit.box(w, Vector3(0.9, 0.1, 6.6), c + Vector3((i - 1) * 0.95, 0.26, 0), Kit.mat(Color("6f5a48")))
	for s: float in [-1.0, 1.0]:
		var p := c + Vector3(s * 4.2, 0, s * 4.0)
		var post: Dictionary = w.frail("signal", Transform3D(Basis.IDENTITY, p), Vector3(0.16, 3, 0.16), Vector3(0, 1.5, 0), func(n: Node3D) -> void:
			Kit.limb(n, Vector3.ZERO, Vector3(0, 3.0, 0), 0.07, 0.07, Kit.mat(Color("d9dbdb")), 8)
			for r: float in [-0.7, 0.7]:
				Kit.box(n, Vector3(0.06, 0.16, 1.3), Vector3(s * 0.08, 2.8, 0), Kit.mat(Color("c23b2e"))).rotation.x = r)
		var pole := Node3D.new()
		pole.set_meta("moves", true)
		pole.position = p + Vector3(0, 1.0, 0)
		w.add_child(pole)
		var arm := func(n: Node3D) -> void:
			for i in 5:
				Kit.box(n, Vector3(0.09, 0.12, 1.5), Vector3(0, 0, -s * (0.9 + i * 1.5)), Kit.mat(Color("c23b2e") if i % 2 == 0 else Color("f1eee6")))
		arm.call(pole)
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		cs.shape = BoxShape3D.new()
		(cs.shape as BoxShape3D).size = Vector3(0.3, 1.2, 7.6)
		cs.disabled = true
		body.add_child(cs)
		w.add_child(body)
		body.position = p + Vector3(0, 0.8, -s * 4.0)
		pole.rotation.x = s * 1.4
		w.barriers.append({"pole": pole, "side": s, "shape": cs})
		# The arm hangs on the post: when the post goes, it falls too.
		post["bears"] = w.frails.size()
		w.frails.append({"kind": "arm", "node": pole, "body": body, "size": Vector3(0.3, 1.2, 7.6), "middle": Vector3(0, -0.2, -s * 4.0), "make": arm, "parts": []})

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
static func car(w: Node3D, end: int) -> Node3D:
	var before := w.get_child_count()
	var n := Node3D.new()
	w.add_child(n)
	var paint := Kit.mat(Color("e9e6de"), 0.35)
	var band := Kit.mat(Color("2f6f7a"), 0.35)
	var dark := Kit.mat(Color("2a2d31"), 0.7)
	var glass := Kit.mat(Color(0.55, 0.72, 0.78, 0.28), 0.08)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	Kit.box(n, Vector3(2.6, 0.16, 11.0), Vector3(0, 0.40, 0), dark)
	Kit.box(n, Vector3(2.3, 0.34, 7.0), Vector3(0, 0.22, 0), dark)
	Kit.box(n, Vector3(2.5, 0.02, 10.8), Vector3(0, 0.49, 0), Kit.mat(Color("7d8a8c")))
	for z: float in [-3.9, 3.9]:
		for d: float in [-0.75, 0.75]:
			for x: float in [-0.74, 0.74]:
				Kit.put(n, Kit.lathe([Vector2(0, -0.06), Vector2(0.3, -0.06), Vector2(0.3, 0.06), Vector2(0, 0.06)], 14), dark, Vector3(x, 0.32, z + d)).rotation.z = PI / 2.0
	for s: float in [-1.0, 1.0]:
		var parts := [Vector2(-5.5, -3.4), Vector2(-2.0, 2.0), Vector2(3.4, 5.5)] if s > 0.0 else [Vector2(-5.5, 5.5)]
		for q: Vector2 in parts:
			var long := q.y - q.x
			var z := (q.x + q.y) / 2.0
			Kit.box(n, Vector3(0.07, 0.62, long), Vector3(s * 1.3, 0.79, z), band)
			Kit.box(n, Vector3(0.07, 0.3, long), Vector3(s * 1.3, 1.25, z), paint)
			Kit.box(n, Vector3(0.03, 1.0, long), Vector3(s * 1.3, 1.9, z), glass)
			for e: float in [q.x + 0.04, q.y - 0.04]:
				Kit.box(n, Vector3(0.08, 1.0, 0.09), Vector3(s * 1.3, 1.9, e), paint)
		Kit.box(n, Vector3(0.07, 0.36, 11.0), Vector3(s * 1.3, 2.58, 0), paint)
	Kit.put(n, Kit.extrude(PackedVector2Array([Vector2(-1.33, 2.74), Vector2(-1.05, 3.02), Vector2(0, 3.14), Vector2(1.05, 3.02), Vector2(1.33, 2.74)]), 11.0), paint)
	Kit.box(n, Vector3(0.24, 0.03, 9.6), Vector3(0, 2.72, 0), Kit.night_mat("train_light", Color("f4f1e4"), Color("fff0d0"), 1.6))
	for e: float in [-1.0, 1.0]:
		if int(e) == end:
			# The nose.
			var nose := Kit.put(n, Kit.extrude(PackedVector2Array([Vector2(0, 0.3), Vector2(1.0, 0.36), Vector2(1.15, 0.9), Vector2(0.95, 1.45), Vector2(0.25, 2.9), Vector2(0, 3.02)]), 2.55), paint, Vector3(0, 0, e * 5.48))
			nose.rotation.y = -e * PI / 2.0
			var pane := Kit.box(n, Vector3(2.1, 1.25, 0.05), Vector3(0, 2.05, e * 6.15), Kit.mat(Color("1f2a33"), 0.12))
			pane.rotation.x = -e * 0.45
			for x: float in [-0.85, 0.85]:
				Kit.box(n, Vector3(0.34, 0.14, 0.06), Vector3(x, 1.0, e * 6.62), Kit.night_mat("headlight", Color("f4f1e4"), Color("fff0cc"), 2.2) if e > 0.0 else Kit.night_mat("taillight", Color("8a1f1f"), Color("ff2a1c"), 1.4))
		else:
			for x: float in [-0.9, 0.9]:
				Kit.box(n, Vector3(0.8, 2.3, 0.07), Vector3(x, 1.6, e * 5.47), paint)
			Kit.box(n, Vector3(1.9, 2.2, 0.5), Vector3(0, 1.55, e * 5.7), dark)
	# Benches, two by two, and poles to hold.
	for z: float in [-4.6, -1.3, -0.2, 0.9, 4.2]:
		for s: float in [-1.0, 1.0]:
			Kit.box(n, Vector3(0.84, 0.12, 0.46), Vector3(s * 0.82, 0.9, z), Kit.mat(Color("7c2f3d")))
			Kit.box(n, Vector3(0.84, 0.62, 0.09), Vector3(s * 0.82, 1.24, z - 0.26), Kit.mat(Color("7c2f3d")))
			Kit.box(n, Vector3(0.7, 0.4, 0.3), Vector3(s * 0.82, 0.68, z), dark)
	for z: float in [-2.7, 2.7]:
		Kit.limb(n, Vector3(0, 0.48, z), Vector3(0, 2.75, z), 0.02, 0.02, Kit.mat(Color("d9a441"), 0.3), 7)
	w.merge_since(before)
	var out := Node3D.new()
	for i in range(w.get_child_count() - 1, before - 1, -1):
		var c := w.get_child(i)
		w.remove_child(c)
		if c is MeshInstance3D:
			Kit.fade_far(c as MeshInstance3D, 600.0, 60.0)
			out.add_child(c)
		else:
			c.queue_free()
	for z: float in [-2.7, 2.7]:
		var leaf := Node3D.new()
		leaf.name = "Door%d" % (0 if z < 0.0 else 1)
		leaf.position = Vector3(1.34, 0, z)
		out.add_child(leaf)
		Kit.box(leaf, Vector3(0.05, 0.92, 1.44), Vector3(0, 0.94, 0), Kit.mat(Color("d9772f"), 0.4))
		Kit.box(leaf, Vector3(0.04, 1.0, 1.44), Vector3(0, 1.9, 0), glass)
	return out
