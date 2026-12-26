extends RefCounted
## A way into every building that has no room of its own. Closed buildings get a front door where they lack one,
## and share three insides that stand beyond the edge of the map: a stairwell with flats, the court of an old
## house, and the lobby of a tower with an office floor. systems/blocks.gd moves the player in and out.

const Kit := preload("res://scripts/world/kit.gd")
const Roads := preload("res://scripts/world/roads.gd")
const Interiors := preload("res://scripts/world/interiors.gd")
const X := -430.0
const WOOD := Color("8a6748")

static func build(w: Node3D) -> void:
	_doors(w)
	_stair(w, Vector3(X, 0, -150))
	_tower(w, Vector3(X, 0, -110))
	_office(w, Vector3(X, 0, -70))
	_court(w, Vector3(X, 0, -195))

# --- Doors -------------------------------------------------------------------

## Matches each door to its building, and makes doors for the buildings that have none.
static func _doors(w: Node3D) -> void:
	var roads := []
	for e: Array in Roads.edges():
		roads.append([Vector2(Roads.at(e[0]).x, Roads.at(e[0]).z), Vector2(Roads.at(e[1]).x, Roads.at(e[1]).z)])
	var left: Array = w.blocks.filter(func(b: Dictionary) -> bool: return b["size"].y > 4.2 and minf(b["size"].x, b["size"].z) > 5.5)
	var kept := []
	for f: Dictionary in w.fronts:
		for b: Dictionary in left:
			if _box(b, 0.8).has_point(Vector2(f["at"].x, f["at"].z)):
				_name(w, f, b)
				kept.append(f)
				left.erase(b)
				break
	for b: Dictionary in left:
		var best := {}
		var score := 1e9
		for side in 4:
			var yaw := side * PI / 2.0
			var out := Vector3(sin(yaw), 0, cos(yaw))
			var half: float = (b["size"].z if side % 2 == 0 else b["size"].x) / 2.0
			var wide: float = (b["size"].x if side % 2 == 0 else b["size"].z) / 2.0 - 1.2
			for shift: float in [0.0, -wide * 0.6, wide * 0.6]:
				var at: Vector3 = b["at"] + out * half + Vector3(out.z, 0, -out.x) * shift
				var p := Vector2(at.x + out.x * 1.4, at.z + out.z * 1.4)
				if absf(p.x) > 221.0 or p.y < -221.0 or w.blocks.any(func(o: Dictionary) -> bool: return _box(o, 0.75).has_point(p)) or w.rooms.any(func(r: Rect2) -> bool: return r.grow(0.75).has_point(p)) or w.trees.any(func(t: Vector3) -> bool: return Vector2(t.x, t.z).distance_to(p) < 1.0) or not w.water_at(Vector3(p.x, 0, p.y)).is_empty():
					continue
				var far := 1e9
				for r: Array in roads:
					far = minf(far, Geometry2D.get_closest_point_to_segment(p, r[0], r[1]).distance_to(p))
				if far > 4.2 and far + absf(shift) * 0.2 < score:
					score = far + absf(shift) * 0.2
					best = {"at": at, "yaw": yaw}
		if not best.is_empty():
			w.Districts._door(w, best["at"], best["yaw"], [Color("6f4d34"), Color("1f7a78"), Color("7c2f3d"), Color("3f6f8c")][kept.size() % 4])
			var f: Dictionary = w.fronts[-1]
			_name(w, f, b)
			kept.append(f)
	w.fronts = kept

static func _box(b: Dictionary, more: float) -> Rect2:
	return Rect2(b["at"].x - b["size"].x / 2.0, b["at"].z - b["size"].z / 2.0, b["size"].x, b["size"].z).grow(more)

static func _name(_w: Node3D, f: Dictionary, b: Dictionary) -> void:
	var old: bool = b["at"].x < -90.0 and b["at"].z < -90.0
	f["high"] = b["size"].y
	f["mid"] = b["at"]
	f["size"] = Vector2(b["size"].x, b["size"].z)
	f["kind"] = "court" if old else ("tower" if b["at"].x > 95.0 and b["at"].z < 0.0 and b["size"].y > 19.0 else "stair")
	f["floors"] = 1 if old else maxi(1, int(b["size"].y / 3.1))

# --- Insides -----------------------------------------------------------------

static func _shell(w: Node3D, c: Vector3, size: Vector3, wall: Color, floor_tone: Color, roof := true) -> void:
	var m := Kit.mat(wall)
	for s: float in [-1.0, 1.0]:
		Kit.box(w, Vector3(size.x, size.y, 0.25), c + Vector3(0, size.y / 2.0, s * size.z / 2.0), m, true)
		Kit.box(w, Vector3(0.25, size.y, size.z), c + Vector3(s * size.x / 2.0, size.y / 2.0, 0), m, true)
	Kit.box(w, Vector3(size.x, 0.03, size.z), c + Vector3(0, 0.015, 0), Kit.mat(floor_tone, 0.6), false)
	if roof:
		Kit.box(w, Vector3(size.x, 0.2, size.z), c + Vector3(0, size.y + 0.1, 0), Kit.mat(Color("f1ede2")), true)
	w.rooms.append(Rect2(c.x - size.x / 2.0, c.z - size.z / 2.0, size.x, size.z))
	w._map(c, Vector2(size.x, size.z), floor_tone)

static func _lamp(w: Node3D, p: Vector3, reach: float, energy := 1.6) -> void:
	var l := OmniLight3D.new()
	l.position = p
	l.light_color = Color("ffeeda")
	l.light_energy = energy
	l.omni_range = reach
	l.distance_fade_enabled = true
	l.distance_fade_begin = 38.0
	l.distance_fade_length = 10.0
	w.add_child(l)
	Kit.put(w, Kit.lathe([Vector2(0.4, 0), Vector2(0.36, 0.1), Vector2(0, 0.12)], 14), Kit.mat(Color("fff0cf"), 0.5, false, 1.4), p + Vector3(0, 0.1, 0))

## A flat's door in a wall. `yaw` turns +Z out of the wall.
static func _flat(w: Node3D, p: Vector3, yaw: float, tone: Color, arched := false) -> Dictionary:
	var n := Node3D.new()
	n.position = p
	n.rotation.y = yaw
	w.add_child(n)
	Kit.box(n, Vector3(1.24, 2.3, 0.08), Vector3(0, 1.15, 0.0), Kit.mat(tone.darkened(0.35)))
	Kit.box(n, Vector3(1.02, 2.14, 0.08), Vector3(0, 1.08, 0.03), Kit.mat(tone))
	for y: float in [0.62, 1.55]:
		Kit.box(n, Vector3(0.7, 0.62, 0.03), Vector3(0, y, 0.075), Kit.mat(tone.lightened(0.1)))
	Kit.blob(n, Vector3(0.4, 1.05, 0.12), Vector3.ONE * 0.035, Kit.mat(Color("d9a441"), 0.3), 8)
	Kit.box(n, Vector3(0.9, 0.02, 0.5), Vector3(0, 0.045, 0.45), Kit.mat(Color("8a6a4a")))
	if arched:
		var a := Kit.put(n, Kit.lathe([Vector2(0.62, -0.05), Vector2(0.62, 0.05), Vector2(0, 0.05)], 20), Kit.mat(Color("1f7a78")), Vector3(0, 2.3, -0.01))
		a.rotation.x = PI / 2
	return {"pos": p + Vector3(sin(yaw), 0, cos(yaw)) * 0.8 + Vector3(0, 0.03, 0), "yaw": yaw + PI}

static func _lift(w: Node3D, p: Vector3, yaw: float) -> void:
	var n := Node3D.new()
	n.position = p
	n.rotation.y = yaw
	w.add_child(n)
	Kit.box(n, Vector3(1.5, 2.4, 0.08), Vector3(0, 1.2, 0), Kit.mat(Color("7d858a"), 0.4))
	for s: float in [-1.0, 1.0]:
		Kit.box(n, Vector3(0.6, 2.15, 0.06), Vector3(s * 0.31, 1.08, 0.04), Kit.mat(Color("c9ced2"), 0.22))
	Kit.box(n, Vector3(0.12, 0.2, 0.03), Vector3(0.92, 1.15, 0.03), Kit.mat(Color("2a2f34"), 0.3))
	Kit.blob(n, Vector3(0.92, 1.15, 0.05), Vector3(0.025, 0.025, 0.01), Kit.mat(Color("ffcf70"), 0.3, false, 1.5), 8)

static func _sign(w: Node3D, text: String, p: Vector3, size := 64) -> Label3D:
	var l := Kit.label(w, text, p, size)
	l.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	l.no_depth_test = false
	l.modulate = Color("3a3f45")
	l.outline_size = 0
	return l

static func _stair(w: Node3D, c: Vector3) -> void:
	_shell(w, c, Vector3(8, 3.0, 11), Color("e6dfcf"), Color("a9a49a"))
	Kit.box(w, Vector3(7.75, 1.1, 0.27), c + Vector3(0, 0.55, -5.5), Kit.mat(Color("5d8f8a")))
	for s: float in [-1.0, 1.0]:
		Kit.box(w, Vector3(0.27, 1.1, 10.75), c + Vector3(s * 4.0, 0.55, 0), Kit.mat(Color("5d8f8a")))
	for i in 7:
		for k in 10:
			if (i + k) % 2 == 0:
				Kit.box(w, Vector3(1.06, 0.004, 1.02), c + Vector3(-3.3 + i * 1.1, 0.032, -4.8 + k * 1.05), Kit.mat(Color("8d877c"), 0.5))
	# The stairs climb along the back wall behind a rail.
	var rail := Kit.mat(Color("3b4046"), 0.4)
	for i in 10:
		Kit.box(w, Vector3(0.3, 0.17 * (i + 1), 1.3), c + Vector3(-0.2 - i * 0.3, 0.085 * (i + 1), -4.65), Kit.mat(Color("bdb7ab") if i % 2 == 0 else Color("c9c3b7")), true)
		Kit.limb(w, c + Vector3(-0.2 - i * 0.3, 0.17 * (i + 1), -4.0), c + Vector3(-0.2 - i * 0.3, 0.17 * (i + 1) + 0.85, -4.0), 0.012, 0.012, rail, 5)
	Kit.limb(w, c + Vector3(0, 1.0, -4.0), c + Vector3(-3.0, 2.6, -4.0), 0.03, 0.03, Kit.mat(WOOD), 7)
	Kit.box(w, Vector3(0.6, 1.7, 1.3), c + Vector3(-3.55, 0.85, -4.65), Kit.mat(Color("bdb7ab")), true)
	_lift(w, c + Vector3(2.3, 0.03, -5.34), 0.0)
	var doors := []
	for q: Array in [[Vector3(-3.86, 0.03, -1.2), PI / 2, "1f7a78"], [Vector3(-3.86, 0.03, 2.4), PI / 2, "7c2f3d"], [Vector3(3.86, 0.03, -1.2), -PI / 2, "6f4d34"], [Vector3(3.86, 0.03, 2.4), -PI / 2, "3f6f8c"]]:
		doors.append(_flat(w, c + q[0], q[1], Color(q[2])))
	# The street door, letter boxes, a bicycle-free corner with a plant, and a notice nobody reads.
	Kit.box(w, Vector3(1.8, 2.4, 0.08), c + Vector3(0, 1.2, 5.36), Kit.mat(Color("5a3a28")))
	for s: float in [-0.42, 0.42]:
		Kit.box(w, Vector3(0.6, 1.5, 0.04), c + Vector3(s, 1.4, 5.32), Kit.night_mat("hall_door", Color("bfd8de"), Color("2a3140"), 0.4))
	for i in 12:
		Kit.box(w, Vector3(0.05, 0.22, 0.3), c + Vector3(3.84, 1.1 + int(i / 4.0) * 0.26, 3.75 + (i % 4) * 0.34), Kit.mat(Color("a8b0b4"), 0.35))
		Kit.box(w, Vector3(0.055, 0.02, 0.2), c + Vector3(3.835, 1.15 + int(i / 4.0) * 0.26, 3.75 + (i % 4) * 0.34), Kit.mat(Color("2a2f34")))
	Interiors._plant(w, c + Vector3(-3.4, 0.03, 4.8))
	Kit.box(w, Vector3(0.05, 0.7, 1.0), c + Vector3(-3.85, 1.6, 0.6), Kit.mat(Color("b08d5e")))
	for i in 4:
		Kit.box(w, Vector3(0.055, 0.24, 0.18), c + Vector3(-3.84, 1.72 - (i % 2) * 0.28, 0.32 + i * 0.18), Kit.mat([Color("fbf7ea"), Color("f0d98a"), Color("cfe3ea")][i % 3]))
	_lamp(w, c + Vector3(0, 2.7, -1.5), 8.0)
	_lamp(w, c + Vector3(0, 2.7, 3.0), 7.0, 1.0)
	w.halls["stair"] = {"in": c + Vector3(0, 0.05, 4.2), "yaw": PI, "out": c + Vector3(0, 0.03, 4.7), "up": [c + Vector3(0.5, 0.03, -3.5), c + Vector3(2.3, 0.03, -4.3)], "doors": doors, "label": _sign(w, "", c + Vector3(0.95, 1.95, -5.34), 90)}

static func _tower(w: Node3D, c: Vector3) -> void:
	_shell(w, c, Vector3(16, 4.0, 13), Color("dfe2e0"), Color("d8d2c6"))
	for i in 9:
		Kit.box(w, Vector3(0.03, 0.005, 12.8), c + Vector3(-8 + i * 2.0, 0.032, 0), Kit.mat(Color("a8a296"), 0.4))
	Kit.box(w, Vector3(15.7, 2.6, 0.06), c + Vector3(0, 1.35, 6.35), Kit.night_mat("lobby_glass", Color("b9d6de"), Color("26303f"), 0.5))
	for i in 8:
		Kit.box(w, Vector3(0.08, 2.7, 0.1), c + Vector3(-7 + i * 2.0, 1.35, 6.3), Kit.mat(Color("6d757a"), 0.3))
	Kit.box(w, Vector3(15.7, 3.9, 0.1), c + Vector3(0, 1.95, -6.34), Kit.mat(Color("6b4a34"), 0.5))
	for x: float in [-2.2, 0.0, 2.2]:
		_lift(w, c + Vector3(x, 0.03, -6.26), 0.0)
	var desk := c + Vector3(-5.2, 0, -2.6)
	Kit.box(w, Vector3(3.2, 1.1, 0.8), desk + Vector3(0, 0.55, 0), Kit.mat(Color("33424c"), 0.4), true)
	Kit.box(w, Vector3(3.3, 0.05, 0.9), desk + Vector3(0, 1.12, 0), Kit.mat(Color("e9e4d8"), 0.25))
	Kit.box(w, Vector3(0.5, 0.34, 0.03), desk + Vector3(0.8, 1.35, -0.1), Kit.mat(Color("1d2126"), 0.3))
	w.keepers.append({"id": "tower_guard", "type": "elder", "pos": [desk.x, 0.03, desk.z - 0.9], "yaw": 0.0, "from": 0, "to": 24, "title": "doorman", "near": 45})
	for z: float in [1.6, 4.4]:
		var s := c + Vector3(5.0, 0, z)
		var yaw := 0.0 if z < 3.0 else PI
		Kit.box(w, Vector3(2.4, 0.42, 0.85), s + Vector3(0, 0.21, 0), Kit.mat(Color("2f5d57")), true)
		Kit.box(w, Vector3(2.4, 0.5, 0.2), s + Vector3(0, 0.62, -0.33 if yaw == 0.0 else 0.33), Kit.mat(Color("2a524d")))
		for x: float in [-0.6, 0.6]:
			w.seats.append({"pos": s + Vector3(x, 0.03, 0.05 if yaw == 0.0 else -0.05), "yaw": yaw, "high": 0.42})
	Kit.box(w, Vector3(1.1, 0.05, 0.6), c + Vector3(5.0, 0.4, 3.0), Kit.mat(WOOD), true)
	Kit.box(w, Vector3(0.9, 0.38, 0.4), c + Vector3(5.0, 0.2, 3.0), Kit.mat(Color("5a3a28")))
	for x: float in [-7.2, 7.2]:
		Interiors._plant(w, c + Vector3(x, 0.03, -5.4))
		Interiors._plant(w, c + Vector3(x, 0.03, 5.6))
	for x: float in [-4.0, 4.0]:
		_lamp(w, c + Vector3(x, 3.6, 0), 11.0, 1.5)
	w.halls["tower"] = {"in": c + Vector3(0, 0.05, 4.8), "yaw": PI, "out": c + Vector3(0, 0.03, 5.6), "up": [c + Vector3(0, 0.03, -5.3)], "doors": [], "desk": desk + Vector3(0, 0.03, 1.0), "label": _sign(w, "", c + Vector3(0, 3.0, -6.26), 110)}
	w.halls["tower"]["label"].modulate = Color("f1e6cc")

static func _office(w: Node3D, c: Vector3) -> void:
	_shell(w, c, Vector3(16, 3.2, 14), Color("ece9e0"), Color("7d8b94"))
	for s: float in [-1.0, 1.0]:  # The city far below, seen as light.
		Kit.box(w, Vector3(0.06, 1.7, 13.6), c + Vector3(s * 7.85, 1.75, 0), Kit.night_mat("office_glass", Color("bcdcea"), Color("1d2740"), 0.6))
		for i in 7:
			Kit.box(w, Vector3(0.1, 1.8, 0.08), c + Vector3(s * 7.82, 1.75, -6 + i * 2.0), Kit.mat(Color("6d757a"), 0.3))
	_lift(w, c + Vector3(0, 0.03, -6.86), 0.0)
	var who := ["man", "sister", "thobe", "woman"]
	for i in 8:
		var p := c + Vector3(-5.4 + (i % 4) * 3.6, 0, -1.6 + int(i / 4.0) * 4.2)
		Kit.box(w, Vector3(1.5, 0.04, 0.75), p + Vector3(0, 0.74, 0), Kit.mat(Color("d9cbb0")))
		Kit.block(w, Vector3(1.5, 0.76, 0.75), p + Vector3(0, 0.38, 0))
		for x: float in [-0.7, 0.7]:
			Kit.box(w, Vector3(0.05, 0.73, 0.7), p + Vector3(x, 0.37, 0), Kit.mat(Color("8d9499"), 0.4))
		Kit.box(w, Vector3(0.55, 0.36, 0.03), p + Vector3(0, 1.05, -0.12), Kit.mat(Color("1d2126"), 0.3))
		Kit.box(w, Vector3(0.5, 0.31, 0.01), p + Vector3(0, 1.05, -0.1), Kit.mat(Color("5c93b0"), 0.3, false, 0.5))
		Kit.box(w, Vector3(0.42, 0.02, 0.14), p + Vector3(0, 0.77, 0.14), Kit.mat(Color("2a2f34")))
		var q := p + Vector3(0, 0, 0.72)
		Kit.box(w, Vector3(0.46, 0.06, 0.46), q + Vector3(0, 0.44, 0), Kit.mat(Color("33424c")))
		Kit.limb(w, q, q + Vector3(0, 0.43, 0), 0.04, 0.04, Kit.mat(Color("6d757a"), 0.4), 6)
		Kit.box(w, Vector3(0.44, 0.5, 0.05), q + Vector3(0, 0.78, 0.23), Kit.mat(Color("33424c")))
		if i in [1, 2, 4, 7]:
			w.keepers.append({"id": "clerk_%d" % i, "type": who[(i * 3) % 4], "pos": [q.x, 0.02, q.z], "yaw": 180, "from": 8, "to": 17, "title": "clerk", "pose": "bench", "near": 45})
		else:
			w.seats.append({"pos": q + Vector3(0, 0.03, 0), "yaw": PI, "high": 0.47})
	for x: float in [-6.8, 6.8]:
		Interiors._plant(w, c + Vector3(x, 0.03, 6.2))
	for x: float in [-4.0, 4.0]:
		_lamp(w, c + Vector3(x, 2.9, 1.0), 10.0, 1.4)
	w.halls["office"] = {"in": c + Vector3(0, 0.05, -5.6), "yaw": 0.0, "out": c + Vector3(0, 0.03, -6.0), "up": [], "doors": [], "window": c + Vector3(7.0, 0.03, 2.0), "desk": c + Vector3(0, 0.03, 0.6), "label": _sign(w, "", c + Vector3(1.6, 2.0, -6.84), 90)}

static func _court(w: Node3D, c: Vector3) -> void:
	_shell(w, c, Vector3(15, 6.4, 15), Color("e6d6b4"), Color("b98f66"), false)
	for i in 10:
		for k in 10:
			if (i + k) % 2 == 0:
				Kit.box(w, Vector3(1.45, 0.004, 1.45), c + Vector3(-6.75 + i * 1.5, 0.032, -6.75 + k * 1.5), Kit.mat(Color("a57a54"), 0.8))
	# A gallery on pillars runs around the court.
	for side in 4:
		var turn := Basis(Vector3.UP, side * PI / 2.0)
		var n := Node3D.new()
		n.position = c
		n.rotation.y = side * PI / 2.0
		w.add_child(n)
		Kit.box(n, Vector3(15, 0.2, 2.2), Vector3(0, 3.1, -6.3), Kit.mat(Color("cdb48c")), true)
		Kit.box(n, Vector3(15, 0.9, 0.08), Vector3(0, 3.65, -5.25), Kit.mat(Color("6f4d34")))
		for i in 4:
			var x := -5.2 + i * 3.47
			Kit.limb(n, Vector3(x, 0, -5.25), Vector3(x, 3.0, -5.25), 0.16, 0.13, Kit.mat(Color("f1e6cc")), 10)
			Kit.box(n, Vector3(0.5, 0.2, 0.5), Vector3(x, 2.95, -5.25), Kit.mat(Color("1f7a78")))
			Kit.block(w, Vector3(0.36, 3, 0.36), c + turn * Vector3(x, 1.5, -5.25))
		Kit.box(n, Vector3(15, 1.2, 0.05), Vector3(0, 0.62, -7.36), Kit.mat(Color("2f7d6b")))
		for i in 15:
			Kit.box(n, Vector3(0.5, 0.5, 0.02), Vector3(-7 + i * 1.0, 0.7, -7.33), Kit.mat(Color("e9e2cf") if i % 2 == 0 else Color("33608c"))).rotation.z = PI / 4
		for x: float in [-4.6, 0.0, 4.6]:
			Kit.box(n, Vector3(1.1, 1.5, 0.06), Vector3(x, 4.8, -7.36), Kit.mat(Color("7a5638")))
			for q in 5:
				Kit.box(n, Vector3(0.05, 1.4, 0.03), Vector3(x - 0.42 + q * 0.21, 4.8, -7.31), Kit.mat(Color("a57a52")))
	w.Outskirts._fountain(w, c, 1.5)
	for p: Vector3 in [Vector3(-3.2, 0, -3.2), Vector3(3.2, 0, 3.2)]:
		w._tree(c + p, 2.6)
		for q in 7:
			Kit.blob(w, c + p + Vector3(cos(q * 1.3) * 0.75, 2.2 + 0.16 * (q % 4), sin(q * 1.3) * 0.75), Vector3.ONE * 0.07, Kit.mat(Color("e08a2e"), 0.5), 7)
	w._bench(c + Vector3(3.2, 0, -2.9), 0.0)
	w._bench(c + Vector3(-3.2, 0, 2.9), PI)
	var doors := []
	for q: Array in [[Vector3(-7.33, 0.03, -2.4), PI / 2, "1f7a78"], [Vector3(-7.33, 0.03, 3.0), PI / 2, "7c2f3d"], [Vector3(7.33, 0.03, -2.4), -PI / 2, "6f4d34"], [Vector3(7.33, 0.03, 3.0), -PI / 2, "3f6f8c"]]:
		doors.append(_flat(w, c + q[0], q[1], Color(q[2]), true))
	Kit.box(w, Vector3(1.7, 2.5, 0.08), c + Vector3(0, 1.25, 7.34), Kit.mat(Color("5a3a28")))
	for i in 12:
		Kit.blob(w, c + Vector3(-0.6 + (i % 4) * 0.4, 0.6 + int(i / 4.0) * 0.6, 7.28), Vector3(0.04, 0.04, 0.03), Kit.mat(Color("d9a441"), 0.3), 7)
	for i in 9:  # Stairs to the roof in the north-east corner.
		Kit.box(w, Vector3(0.32, 0.2 * (i + 1), 1.1), c + Vector3(3.0 + i * 0.32, 0.1 * (i + 1), -6.7), Kit.mat(Color("cdb48c")), true)
	w._lamp(c + Vector3(0, 3.4, 0), 2.2, 14.0)
	w.halls["court"] = {"in": c + Vector3(0, 0.05, 5.8), "yaw": PI, "out": c + Vector3(0, 0.03, 6.5), "up": [c + Vector3(2.4, 0.03, -6.0)], "doors": doors, "label": null}
