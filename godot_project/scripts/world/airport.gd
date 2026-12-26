extends RefCounted
## The small airport west of the railway: terminal, tower, apron and one runway, and the aeroplanes.

const Kit := preload("res://scripts/world/kit.gd")
const Rooms := preload("res://scripts/world/rooms.gd")
const Streets := preload("res://scripts/world/streets.gd")
const RUNWAY := -318.0  # x of the middle of the runway.
const STAND := Vector3(-286, 0, 214)
const SMALL := Vector3(-282, 0, 262)

static func build(w: Node3D) -> void:
	var tar := Color("55585c")
	w._flat(Vector2(26, 380), Vector3(RUNWAY, 0, 345), tar, 0.03)
	w._flat(Vector2(42, 96), Vector3(-281, 0, 226), Color("6a6d71"), 0.028, Kit.ground_mat(Color("6a6d71"), 0.9))
	for z: float in [186.0, 262.0]:
		w._flat(Vector2(8, 10), Vector3(-303.5, 0, z), tar, 0.029)
	var white := Kit.mat(Color("eceae2"))
	for i in 24:
		Kit.box(w, Vector3(0.5, 0.01, 8), Vector3(RUNWAY, 0.045, 172 + i * 15.0), white)
	for s: float in [-1.0, 1.0]:
		Kit.box(w, Vector3(0.3, 0.01, 372), Vector3(RUNWAY + s * 12.0, 0.045, 345), white)
		for i in 4:
			for z: float in [162.0, 526.0]:
				Kit.box(w, Vector3(1.1, 0.01, 9), Vector3(RUNWAY + s * (2.0 + i * 2.4), 0.045, z), white)
		for i in 20:
			Kit.blob(w, Vector3(RUNWAY + s * 13.6, 0.14, 160 + i * 19.0), Vector3(0.12, 0.14, 0.12), Kit.night_mat("runway", Color("d9dbdb"), Color("ffe9a8"), 3.0), 6)
	Kit.box(w, Vector3(0.25, 0.01, 40), Vector3(-286, 0.043, 214), Kit.mat(Color("e6c33a")))
	# Terminal: the door looks to the city.
	Rooms.build(w, Vector3(-250, 0, 220), 26, 17, 1, {"id": "airport", "name": "City Airport", "kind": "office", "color": "dfe4e4", "sign": "2f6f7a", "keeper": "woman", "who": "airport clerk", "hours": [0, 24]})
	for z: float in [210.0, 230.0]:
		Kit.box(w, Vector3(0.08, 2.0, 6.0), Vector3(-258.6, 1.9, z), Kit.night_mat("clinic_door", Color("6f8f98"), Color("e6f4ff"), 0.8))
	# The tower.
	var t := Vector3(-262, 0, 242)
	Kit.put(w, Kit.lathe([Vector2(2.4, 0), Vector2(1.9, 13), Vector2(3.4, 14.4), Vector2(0, 14.4)], 14), Kit.mat(Color("d9dbdb")), t)
	Kit.put(w, Kit.lathe([Vector2(3.2, 0), Vector2(3.7, 2.6), Vector2(0, 2.6)], 10), Kit.night_mat("lobby", Color("5b7480"), Color("ffe2b0"), 0.7), t + Vector3(0, 14.4, 0))
	Kit.put(w, Kit.lathe([Vector2(4.1, 0), Vector2(4.1, 0.4), Vector2(0, 0.9)], 12), Kit.mat(Color("2f6f7a")), t + Vector3(0, 17.0, 0))
	Kit.block(w, Vector3(4.4, 15, 4.4), t + Vector3(0, 7.5, 0))
	Kit.blob(w, t + Vector3(0, 18.6, 0), Vector3.ONE * 0.3, Kit.night_mat("mast", Color("8a2a24"), Color("ff3a2a"), 3.0), 8)
	# Hangar for the small aeroplanes, open to the apron.
	var h := Vector3(-262, 0, 266)
	for z: float in [-8.0, 8.0]:
		Kit.box(w, Vector3(15, 6, 0.3), h + Vector3(0, 3, z), Kit.mat(Color("b8c0c2")), true)
	Kit.box(w, Vector3(0.3, 6, 16), h + Vector3(7.4, 3, 0), Kit.mat(Color("b8c0c2")), true)
	var arch := Kit.put(w, Kit.extrude(PackedVector2Array([Vector2(-8.3, 0), Vector2(-5, 2.0), Vector2(0, 2.9), Vector2(5, 2.0), Vector2(8.3, 0)]), 15.4), Kit.mat(Color("3f6f8c"), 0.5), h + Vector3(0, 6, 0))
	arch.rotation.y = PI / 2.0
	w._map(h, Vector2(15, 16), Color("8d8a84"))
	w._lamp(h + Vector3(0, 5, 0), 2.0, 16.0)
	# Windsock.
	Kit.limb(w, Vector3(-300, 0, 240), Vector3(-300, 5, 240), 0.06, 0.05, white, 6)
	Kit.limb(w, Vector3(-300, 4.9, 240), Vector3(-298.2, 4.6, 240.6), 0.34, 0.16, Kit.leaf(Color("e8762c"), 5.0), 9)
	# Forecourt and parking.
	w._flat(Vector2(15, 44), Vector3(-233.5, 0, 220), Color("c9a184"), 0.024, Kit.ground_mat(Color("c9a184"), 0.5))
	for z: float in [203.0, 208.0, 236.0]:
		Streets.parked(w, "car" if z != 208.0 else "van", Vector3(-231.5, 0, z), PI / 2, [Color("c9ccd0"), Color("33506e"), Color("7a2f34")][int(z) % 3])
	for z: float in [213.5, 226.5]:
		w._tree(Vector3(-238.5, 0, z), 3.6, "palm")
		w._lamp(Vector3(-236, 4, z), 1.8, 14.0)
	for i in 26:
		var p := Vector3(w.rng.randf_range(-346, -336) if i % 2 == 0 else w.rng.randf_range(-298, -232), 0, w.rng.randf_range(152, 182) if i % 2 == 1 else w.rng.randf_range(155, 340))
		w._tree(p, w.rng.randf_range(2.6, 4.2))

## An aeroplane that looks to +Z. "jet" carries passengers, "small" has a propeller and one wing on top.
static func plane(kind: String, color: Color) -> Node3D:
	var n := Node3D.new()
	var white := Kit.mat(Color("eef0ee"), 0.3)
	var paint := Kit.mat(color, 0.35)
	var dark := Kit.mat(Color("22262b"), 0.4)
	if kind == "jet":
		var tube := Kit.put(n, Kit.lathe([Vector2(0, -11.5), Vector2(0.5, -11.2), Vector2(1.1, -8.0), Vector2(1.5, -4.5), Vector2(1.5, 7.5), Vector2(1.25, 9.6), Vector2(0.7, 10.9), Vector2(0, 11.4)], 18), white, Vector3(0, 2.6, 0))
		tube.rotation.x = PI / 2.0
		for s: float in [-1.0, 1.0]:
			for i in 14:
				Kit.box(n, Vector3(0.05, 0.36, 0.26), Vector3(s * 1.48, 2.95, -4.6 + i * 0.86), dark)
			Kit.box(n, Vector3(0.04, 0.2, 13.0), Vector3(s * 1.5, 2.45, 1.0), paint)
			_wing(n, s, Vector3(0, 2.0, 1.6), 12.5, 3.6, 1.3, -4.4, 0.8, white)
			_wing(n, s, Vector3(0, 3.0, -9.4), 4.4, 1.9, 0.9, -1.6, 0.2, white)
			var e := Kit.put(n, Kit.lathe([Vector2(0.3, -1.4), Vector2(0.62, -0.6), Vector2(0.66, 1.2), Vector2(0.5, 1.3), Vector2(0, 0.9)], 14), paint, Vector3(s * 4.4, 1.35, 1.6))
			e.rotation.x = PI / 2.0
			for z: float in [-0.35, 0.35]:
				_wheel(n, Vector3(s * 1.5, 0.42, -0.8 + z), 0.42, dark)
			Kit.limb(n, Vector3(s * 1.5, 0.5, -0.8), Vector3(s * 1.2, 1.8, -0.8), 0.09, 0.12, white, 6)
		var tail := Kit.put(n, Kit.extrude(PackedVector2Array([Vector2(-11.2, 3.4), Vector2(-11.9, 7.2), Vector2(-10.3, 7.2), Vector2(-7.6, 3.9)]), 0.22), paint)
		tail.rotation.y = -PI / 2.0
		Kit.box(n, Vector3(1.7, 0.42, 0.7), Vector3(0, 3.15, 9.75), dark)
		_wheel(n, Vector3(0, 0.34, 8.4), 0.34, dark)
		Kit.limb(n, Vector3(0, 0.4, 8.4), Vector3(0, 1.6, 8.4), 0.08, 0.1, white, 6)
		Kit.blob(n, Vector3(0, 1.0, 2.0), Vector3.ONE * 0.1, Kit.night_mat("mast", Color("8a2a24"), Color("ff3a2a"), 3.0), 6)
		return n
	var body := Kit.put(n, Kit.lathe([Vector2(0, -3.8), Vector2(0.14, -3.7), Vector2(0.52, -0.9), Vector2(0.62, 0.4), Vector2(0.56, 1.7), Vector2(0.34, 2.3), Vector2(0, 2.4)], 12), white, Vector3(0, 1.25, 0))
	body.rotation.x = PI / 2.0
	Kit.box(n, Vector3(1.06, 0.62, 1.7), Vector3(0, 1.82, 0.1), dark)
	Kit.box(n, Vector3(1.12, 0.1, 1.8), Vector3(0, 2.15, 0.05), white)
	Kit.box(n, Vector3(1.28, 0.12, 3.6), Vector3(0, 1.2, -0.2), paint)
	for s: float in [-1.0, 1.0]:
		_wing(n, s, Vector3(0, 2.2, 0.3), 5.2, 1.45, 1.15, 0.0, 0.18, white)
		_wing(n, s, Vector3(0, 1.45, -3.2), 1.7, 0.8, 0.6, -0.1, 0.0, paint)
		Kit.limb(n, Vector3(s * 0.5, 1.0, 0.3), Vector3(s * 2.6, 2.2, 0.3), 0.03, 0.03, white, 5)
		Kit.limb(n, Vector3(s * 0.4, 0.95, -0.2), Vector3(s * 1.05, 0.3, -0.2), 0.05, 0.04, white, 5)
		_wheel(n, Vector3(s * 1.1, 0.27, -0.2), 0.27, dark)
	var fin := Kit.put(n, Kit.extrude(PackedVector2Array([Vector2(-3.8, 1.3), Vector2(-3.95, 2.6), Vector2(-3.3, 2.6), Vector2(-2.6, 1.45)]), 0.08), paint)
	fin.rotation.y = -PI / 2.0
	_wheel(n, Vector3(0, 0.22, 1.7), 0.22, dark)
	Kit.limb(n, Vector3(0, 0.25, 1.7), Vector3(0, 0.9, 1.7), 0.04, 0.04, white, 5)
	var prop := Node3D.new()
	prop.name = "Prop"
	prop.position = Vector3(0, 1.25, 2.45)
	n.add_child(prop)
	Kit.box(prop, Vector3(1.9, 0.14, 0.03), Vector3.ZERO, dark)
	Kit.blob(prop, Vector3.ZERO, Vector3(0.14, 0.14, 0.2), paint, 8)
	return n

## A helicopter that looks to +Z. "Rotor" and "Tail" turn.
static func heli(color: Color) -> Node3D:
	var n := Node3D.new()
	var paint := Kit.mat(color, 0.3)
	var white := Kit.mat(Color("eef0ee"), 0.35)
	var dark := Kit.mat(Color("22262b"), 0.4)
	var glass := Kit.mat(Color("27333d"), 0.08)
	var hull := Kit.put(n, Kit.lathe([Vector2(0, -1.5), Vector2(0.45, -1.35), Vector2(0.82, -0.7), Vector2(0.92, 0.2), Vector2(0.84, 1.0), Vector2(0.55, 1.6), Vector2(0, 1.85)], 18), paint, Vector3(0, 1.35, 0.3))
	hull.rotation.x = PI / 2.0
	var nose := Kit.put(n, Kit.lathe([Vector2(0.945, 0.1), Vector2(0.87, 1.0), Vector2(0.58, 1.6), Vector2(0, 1.88)], 18), glass, Vector3(0, 1.42, 0.3))
	nose.rotation.x = PI / 2.0
	Kit.box(n, Vector3(1.88, 0.16, 2.3), Vector3(0, 1.0, 0.2), white)
	for s: float in [-1.0, 1.0]:
		Kit.box(n, Vector3(0.04, 0.6, 0.8), Vector3(s * 0.90, 1.55, 0.05), glass)
		Kit.limb(n, Vector3(s * 0.95, 0.09, -1.3), Vector3(s * 0.95, 0.09, 1.5), 0.05, 0.05, dark, 7)
		Kit.limb(n, Vector3(s * 0.95, 0.09, 1.5), Vector3(s * 0.95, 0.28, 1.85), 0.05, 0.04, dark, 7)
		for z: float in [-0.6, 0.9]:
			Kit.limb(n, Vector3(s * 0.95, 0.1, z), Vector3(s * 0.55, 0.72, z), 0.035, 0.035, dark, 6)
	Kit.limb(n, Vector3(0, 1.6, -0.9), Vector3(0, 1.95, -4.9), 0.34, 0.13, paint, 12)
	Kit.box(n, Vector3(0.7, 0.42, 1.5), Vector3(0, 2.3, -0.1), white)
	var fin := Kit.put(n, Kit.extrude(PackedVector2Array([Vector2(-5.2, 1.7), Vector2(-5.6, 3.0), Vector2(-5.1, 3.0), Vector2(-4.4, 1.95)]), 0.09), white)
	fin.rotation.y = -PI / 2.0
	Kit.box(n, Vector3(1.7, 0.05, 0.4), Vector3(0, 1.95, -4.3), white)
	Kit.limb(n, Vector3(0, 2.4, 0), Vector3(0, 2.92, 0), 0.07, 0.07, dark, 8)
	var rotor := Node3D.new()
	rotor.name = "Rotor"
	rotor.position = Vector3(0, 2.95, 0)
	n.add_child(rotor)
	Kit.blob(rotor, Vector3.ZERO, Vector3(0.2, 0.09, 0.2), dark, 10)
	for i in 4:
		var blade := Kit.box(rotor, Vector3(0.24, 0.03, 4.0), Vector3(0, 0, 2.05).rotated(Vector3.UP, i * PI / 2.0), dark)
		blade.rotation.y = i * PI / 2.0
	var tail := Node3D.new()
	tail.name = "Tail"
	tail.position = Vector3(0.14, 2.2, -5.0)
	n.add_child(tail)
	for i in 2:
		Kit.box(tail, Vector3(0.03, 1.2 if i == 0 else 0.12, 0.12 if i == 0 else 1.2), Vector3.ZERO, dark)
	Kit.blob(n, Vector3(0, 0.6, 0.9), Vector3.ONE * 0.09, Kit.night_mat("mast", Color("8a2a24"), Color("ff3a2a"), 3.0), 6)
	return n

static func _wheel(n: Node3D, at: Vector3, r: float, m: Material) -> void:
	Kit.put(n, Kit.lathe([Vector2(0, -0.1), Vector2(r, -0.1), Vector2(r, 0.1), Vector2(0, 0.1)], 12), m, at).rotation.z = PI / 2.0

## Half a wing: `root` and `tip` are how deep it is, `sweep` how far the tip lies back, `rise` how much it lifts.
static func _wing(n: Node3D, s: float, at: Vector3, span: float, root: float, tip: float, sweep: float, rise: float, m: Material) -> void:
	var up := 0.09
	var a := [at + Vector3(0, 0, root / 2.0), at + Vector3(0, 0, -root / 2.0)]
	var b := [at + Vector3(s * span, rise, sweep + tip / 2.0), at + Vector3(s * span, rise, sweep - tip / 2.0)]
	var tris := PackedVector3Array()
	var quad := func(p: Vector3, q: Vector3, r: Vector3, t: Vector3) -> void:
		tris.append_array([p, q, r, p, r, t] if s > 0.0 else [p, r, q, p, t, r])
	var u := Vector3(0, up, 0)
	quad.call(a[0] + u, a[1] + u, b[1] + u * 0.5, b[0] + u * 0.5)
	quad.call(a[1] - u, a[0] - u, b[0] - u * 0.5, b[1] - u * 0.5)
	quad.call(a[0] - u, a[0] + u, b[0] + u * 0.5, b[0] - u * 0.5)
	quad.call(a[1] + u, a[1] - u, b[1] - u * 0.5, b[1] + u * 0.5)
	quad.call(b[0] + u * 0.5, b[1] + u * 0.5, b[1] - u * 0.5, b[0] - u * 0.5)
	Kit.put(n, Kit.faceted(tris), m)
