extends RefCounted
## The small airport west of the railway: terminal, tower, apron and one runway, and the aeroplanes.

const Kit := preload("res://scripts/world/kit.gd")
const Car := preload("res://scripts/world/car.gd")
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

## An aeroplane that looks to +Z, modelled in Blender (tools/blender/crafts.py). "jet" carries passengers, "small" has a
## propeller and one wing on top.
static func plane(kind: String, color: Color) -> Node3D:
	var n := craft(kind, color)
	if kind == "small":
		_turning(n, "prop", "Prop", Vector3(0, 1.25, 2.45), color)
	return n

## A helicopter that looks to +Z. "Rotor" and "Tail" turn.
static func heli(color: Color) -> Node3D:
	var n := craft("heli", color)
	_turning(n, "rotor", "Rotor", Vector3(0, 2.95, 0), color)
	_turning(n, "tailrotor", "Tail", Vector3(0.18, 2.2, -5.0), color)
	return n

## What folds and slides on a craft: where it turns, round which axis, how far (radians), and how far it slides on its rails.
static func moving(kind: String) -> Dictionary:
	var out := {}
	if kind == "jet":
		out["gear_n"] = [Vector3(0, 1.55, 8.5), Vector3.RIGHT, 1.55, Vector3.ZERO]
		for e: float in [1.0, -1.0]:
			var s := "l" if e > 0.0 else "r"
			out["gear_" + s] = [Vector3(e * 1.6, 1.70, -0.78), Vector3(0, 0, -e), 1.57, Vector3.ZERO]
			out["flap_in_" + s] = [Vector3(e * 1.75, 1.69, -0.59), Vector3(-e * 2.80, -0.23, -0.04).normalized() * e, 0.62, Vector3(0, -0.10, -0.46)]
			out["flap_out_" + s] = [Vector3(e * 4.95, 1.955, -0.66), Vector3(-e * 3.05, -0.305, 0.98).normalized() * e, 0.62, Vector3(0, -0.10, -0.40)]
	elif kind == "small":
		for e: float in [1.0, -1.0]:
			out["flap_in_" + ("l" if e > 0.0 else "r")] = [Vector3(e * 0.68, 2.255, -0.38), Vector3(-e * 2.0, -0.055, 0).normalized() * e, 0.60, Vector3(0, -0.03, -0.14)]
	return out

## Lets gear and flaps go to where they should be, at the pace of their motors: about 5 s for the legs, 4 s for the flaps. Everybody who
## flies a craft calls this. `down`: the legs are out. `flaps`: 0 to 1.
static func work(n: Node3D, delta: float, down: bool, flaps: float) -> void:
	var was: Vector2 = n.get_meta("limbs", Vector2(1, 0))
	var now := Vector2(move_toward(was.x, 1.0 if down else 0.0, delta * 0.2), move_toward(was.y, flaps, delta * 0.25))
	if now != was:
		n.set_meta("limbs", now)
		pose_craft(n, smoothstep(0.0, 1.0, now.x), now.y)

## Moves them: `gear` 0 is folded away and 1 down, `flaps` 0 is in and 1 full out.
static func pose_craft(n: Node3D, gear: float, flaps: float) -> void:
	var all := moving(n.get_meta("craft", ""))
	for id: String in all:
		var mi := n.get_node_or_null(id) as Node3D
		if mi == null:
			continue
		var how: Array = all[id]
		var k := (1.0 - gear) if id.begins_with("gear") else flaps
		var b := Basis(how[1], float(how[2]) * k)
		mi.transform = Transform3D(b, (how[0] as Vector3) - b * (how[0] as Vector3) + (how[3] as Vector3) * k)
		mi.visible = id.begins_with("flap") or k < 0.99

## The fixed parts of a craft or a train car. Parts that move are placed by whoever moves them.
static func craft(kind: String, color: Color) -> Node3D:
	var n := Node3D.new()
	n.set_meta("craft", kind)
	piece(n, kind, "body", color)
	for id: String in moving(kind):
		piece(n, kind, id, color)
	return n

## Adds one part, with its glass if it has any.
static func piece(to: Node3D, kind: String, id: String, color: Color) -> void:
	var all := Car.parts(kind)
	for name: String in [id, id + "_glass"]:
		if all.has(name):
			var mi := MeshInstance3D.new()
			mi.name = name
			mi.mesh = all[name][0]
			mi.material_override = Car.glass() if name.ends_with("_glass") else Car.paint(color)
			if name.ends_with("_glass"):
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			to.add_child(mi)

static func _turning(n: Node3D, id: String, called: String, at: Vector3, color: Color) -> void:
	var hub := Node3D.new()
	hub.name = called
	hub.position = at
	n.add_child(hub)
	piece(hub, n.get_meta("craft"), id, color)
