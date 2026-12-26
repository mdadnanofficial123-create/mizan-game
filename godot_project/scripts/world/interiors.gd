extends RefCounted
## Furniture for the rooms with a purpose of their own (hospital, police, school, madrasa, gym and the special
## shops), and the real goods on the shelves. rooms.gd calls it. The door is at +Z, the keeper stands near -Z.

const Kit := preload("res://scripts/world/kit.gd")
const Joinery := preload("res://scripts/world/joinery.gd")
const Goods := preload("res://scripts/world/goods.gd")
const KINDS := ["ward", "station", "class", "madrasa", "gym", "butcher", "barber", "tailor", "shoes", "flowers"]
const STEEL := Color("b9c0c4")
const WOOD := Color("8a6748")

static var baked := {}  # The shelf copy of each item: [mesh, its box].

static func furnish(w: Node3D, n: Node3D, info: Dictionary, hw: float, hd: float, back: float, tone: Color) -> void:
	w.insides[info["id"]] = {}
	match info["kind"]:
		"ward": _ward(w, n, info, hw, hd, back, tone)
		"station": _station(w, n, info, hw, hd, back, tone)
		"class": _class(w, n, info, hw, hd, back, tone)
		"madrasa": _madrasa(w, n, info, hw, hd, back, tone)
		"gym": _gym(w, n, info, hw, hd)
		"butcher": _butcher(n, hw, hd, back, tone)
		"barber": _barber(w, n, info, hw, hd, back, tone)
		"tailor": _tailor(n, hw, hd, back, tone)
		"shoes": _shoes(n, hw, hd, back, tone)
		"flowers": _flowers(n, hw, hd, back, tone)

## Remembers a place in a room under a name, for the systems that let people use it.
static func _mark(w: Node3D, n: Node3D, info: Dictionary, what: String, p: Vector3, yaw := 0.0) -> void:
	w.insides[info["id"]].get_or_add(what, []).append({"pos": n.transform * p, "yaw": n.rotation.y + yaw})

static func _someone(w: Node3D, n: Node3D, id: String, type: String, p: Vector3, yaw: float, title: String, pose := "", from := 0, to := 24, clip := "idle") -> void:
	var at := n.transform * p
	w.keepers.append({"id": id, "type": type, "pos": [at.x, at.y, at.z], "yaw": rad_to_deg(n.rotation.y + yaw), "from": from, "to": to, "title": title, "pose": pose, "clip": clip, "near": 60})

static func _seat(w: Node3D, n: Node3D, p: Vector3, yaw: float, high := 0.45) -> void:
	w.seats.append({"pos": n.transform * (p + Vector3(0, 0.03, 0)), "yaw": n.rotation.y + yaw, "high": high})

static func _counter(n: Node3D, z: float, wide: float, tone: Color, x := 0.0, bare := false) -> void:
	var q := Joinery.stamp(n, "counter %s %s %s" % [snappedf(wide, 0.01), tone, bare], Vector3(x, 0.03, z), 0.0, func(d: Node3D) -> void: Joinery.counter(d, wide, tone, bare))
	Kit.block(q, Vector3(wide, 0.98, 0.62), Vector3(0, 0.49, 0))

## Four seats joined on one bar, as in waiting rooms. The sitters look along `yaw`.
static func _waiting(w: Node3D, n: Node3D, p: Vector3, yaw: float, tone: Color, many := 4) -> void:
	var q := Node3D.new()
	q.position = p
	q.rotation.y = yaw
	n.add_child(q)
	Kit.box(q, Vector3(many * 0.56, 0.05, 0.07), Vector3(0, 0.36, 0), Kit.mat(Color("6d757a"), 0.4))
	for i in many:
		var x := (i - (many - 1) / 2.0) * 0.56
		Joinery.stamp(q, "waiting seat %s" % tone, Vector3(x, 0, 0), 0.0, func(d: Node3D) -> void:
			Joinery.cushion(d, Vector3(0.5, 0.07, 0.46), Vector3(0, 0.425, 0), tone, 0.42)
			Joinery.cushion(d, Vector3(0.48, 0.46, 0.06), Vector3(0, 0.72, -0.24), tone, 0.42).rotation.x = -0.16
			for e: float in [-1.0, 1.0]:
				Kit.limb(d, Vector3(e * 0.26, 0.38, -0.16), Vector3(e * 0.26, 0.62, -0.16), 0.011, 0.011, Kit.mat(STEEL, 0.3), 8)
				Joinery.cushion(d, Vector3(0.045, 0.03, 0.34), Vector3(e * 0.26, 0.635, -0.02), Color("2a2d31"), 0.45, 0))
		_seat(w, n, p + Basis(Vector3.UP, yaw) * Vector3(x, 0, 0.02), yaw)
	for x: float in [-many * 0.22, many * 0.22]:
		Kit.box(q, Vector3(0.05, 0.36, 0.42), Vector3(x, 0.18, 0), Kit.mat(Color("6d757a"), 0.4))
	Kit.block(q, Vector3(many * 0.56, 0.42, 0.46), Vector3(0, 0.21, 0))

static func _board(n: Node3D, p: Vector3, size: Vector2, lines: Array, dark := true) -> void:
	Kit.box(n, Vector3(size.x + 0.12, size.y + 0.12, 0.04), p, Kit.mat(WOOD))
	Kit.box(n, Vector3(size.x, size.y, 0.05), p + Vector3(0, 0, 0.005), Kit.mat(Color("2c4a3e") if dark else Color("f4f2ea"), 0.8))
	for i in lines.size():
		var l := Kit.label(n, lines[i], p + Vector3(0, size.y / 2.0 - size.y * (i + 0.5) / lines.size(), 0.04), 40)
		l.pixel_size = 0.0045
		l.modulate = Color("f3f0e6") if dark else Color("2a2d33")
		l.outline_size = 0
		l.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		l.no_depth_test = false
		Kit.fade_far(l, 28.0, 5.0)

static func _plant(n: Node3D, p: Vector3) -> void:
	Joinery.pot_plant(Joinery._node(n, p), 1.25, 0.23, Color("b5653f") if absi(int(p.x * 7.0)) % 2 == 0 else Color("e4ddcc"))

# --- Hospital ----------------------------------------------------------------

static func _ward(w: Node3D, n: Node3D, info: Dictionary, hw: float, hd: float, back: float, tone: Color) -> void:
	var white := Kit.mat(Color("eef1f0"), 0.5)
	var steel := Kit.mat(STEEL, 0.3)
	for i in int(hw * 2.0 / 1.2):  # Tiles that lead the eye.
		for k in int(hd * 2.0 / 1.2):
			if (i + k) % 2 == 0:
				Kit.box(n, Vector3(1.18, 0.004, 1.18), Vector3(-hw + 0.7 + i * 1.2, 0.034, -hd + 0.7 + k * 1.2), Kit.mat(Color("d5dedb"), 0.4))
	Kit.box(n, Vector3(0.18, 0.006, hd * 1.6), Vector3(1.6, 0.04, 0.6), Kit.mat(tone))
	_counter(n, back, 4.0, tone)
	Kit.box(n, Vector3(5.0, 2.2, 0.3), Vector3(0, 1.1, -hd + 0.3), white, true)
	for i in 24:
		Kit.box(n, Vector3(0.12, 0.16 + 0.05 * (i % 3), 0.1), Vector3(-2.2 + (i % 12) * 0.4, 0.85 + int(i / 12.0) * 0.6, -hd + 0.5), Kit.mat([Color("f4f4f0"), tone, Color("d98a5a"), Color("5b8fb0")][i % 4]))
	var many: int = info.get("beds", 4)
	for i in many:
		var s := -1.0 if i % 2 == 0 else 1.0
		var p := Vector3(s * (hw - 1.35), 0, -hd + 2.2 + int(i / 2.0) * 3.1)
		_bed(w, n, info, p, s, tone)
		if i % 2 == 1 or many == 2 and i == 0:
			var lie := [["elder", "a patient with a new hip"], ["man", "a patient with a broken leg"], ["woman", "a patient, awake since dawn"]][int(i / 2.0) % 3] as Array
			_someone(w, n, "%s_bed_%d" % [info["id"], i], lie[0], p + Vector3(-s * 0.1, 0.64, 0), -s * PI / 2.0, lie[1], "lying")
			_mark(w, n, info, "patient", p + Vector3(-s * 1.55, 0, 0))
	for s: float in [-1.0, 1.0]:
		_waiting(w, n, Vector3(s * (hw * 0.55), 0, hd - 0.75), PI, tone.lightened(0.25))
		_waiting(w, n, Vector3(s * 3.4, 0, 1.6), PI, tone.lightened(0.25))
		Kit.box(n, Vector3(2.4, 1.3, 0.06), Vector3(s * 3.4, 0.7, 2.1), Kit.mat(Color("e9efed")), true)
		_plant(n, Vector3(s * 5.0, 0.03, 1.9))
	for s: float in [-1.0, 1.0]:  # A rail along the wall, posters, and things on wheels by the desk.
		for x: float in [hw - 0.2]:
			Kit.box(n, Vector3(0.05, 0.12, hd * 1.7), Vector3(s * x, 0.95, 0), Kit.mat(tone.lightened(0.25), 0.5))
		Joinery.stamp(n, "wheelchair", Vector3(s * 3.3, 0.03, back + 0.1), s * -0.5, Joinery.wheelchair)
		Kit.block(n, Vector3(0.6, 0.9, 0.7), Vector3(s * 3.3, 0.45, back + 0.1))
		Joinery.stamp(n, "trolley", Vector3(s * (hw - 3.4), 0.03, -hd + 0.6), 0.0, Joinery.trolley)
		Kit.block(n, Vector3(0.75, 0.9, 0.45), Vector3(s * (hw - 3.4), 0.45, -hd + 0.6))
		Joinery.stamp(n, "picture %s" % ("flowers" if s < 0.0 else "sea"), Vector3(s * 3.6, 1.95, -hd + 0.135), 0.0, func(q: Node3D) -> void: Joinery.picture(q, Vector2(0.95, 0.65), "flowers" if s < 0.0 else "sea"))
	# The treatment corner: a stool, a lamp and a cabinet.
	var t := Vector3(-hw + 1.5, 0, hd - 2.6)
	Kit.put(n, Kit.lathe([Vector2(0.2, 0), Vector2(0.04, 0.05), Vector2(0.04, 0.5), Vector2(0.21, 0.52), Vector2(0.21, 0.58), Vector2(0, 0.58)], 14), steel, t)
	Kit.box(n, Vector3(0.45, 1.5, 0.9), Vector3(-hw + 0.4, 0.75, t.z), white, true)
	Kit.box(n, Vector3(0.02, 0.28, 0.08), Vector3(-hw + 0.64, 1.1, t.z), Kit.mat(Color("c23b2e")))
	Kit.box(n, Vector3(0.02, 0.08, 0.28), Vector3(-hw + 0.641, 1.1, t.z), Kit.mat(Color("c23b2e")))
	_mark(w, n, info, "care", t + Vector3(0.8, 0, 0))
	# A machine that sells juice.
	var m := Vector3(hw - 0.55, 0, hd - 2.4)
	Kit.box(n, Vector3(0.75, 1.9, 1.0), m + Vector3(0, 0.95, 0), Kit.mat(Color("33608c"), 0.4), true)
	Kit.box(n, Vector3(0.03, 1.2, 0.66), m + Vector3(-0.38, 1.15, 0.1), Kit.mat(Color("cfe8ee"), 0.15, false, 0.5))
	for i in 12:
		Kit.put(n, Kit.lathe([Vector2(0.035, 0), Vector2(0.035, 0.18), Vector2(0, 0.2)], 8), Kit.mat([Color("e08a2e"), Color("c2453c"), Color("6f9a45")][i % 3], 0.3), m + Vector3(-0.4, 0.62 + int(i / 4.0) * 0.36, -0.14 + (i % 4) * 0.16))
	_mark(w, n, info, "machine", m + Vector3(-1.0, 0, 0))

static func _bed(_w: Node3D, n: Node3D, info: Dictionary, p: Vector3, s: float, tone: Color) -> void:
	var steel := Kit.mat(STEEL, 0.3)
	var b := Joinery.stamp(n, "sick bed %s %s" % [s, tone], p, 0.0, func(q: Node3D) -> void: Joinery.sick_bed(q, s, tone))
	Kit.block(b, Vector3(2.0, 0.6, 0.92), Vector3(0, 0.3, 0))
	# Drip, monitor and curtain.
	var d := p + Vector3(s * 0.7, 0, 0.75)
	Kit.limb(n, d, d + Vector3(0, 1.9, 0), 0.015, 0.015, steel, 6)
	Kit.limb(n, d + Vector3(-0.12, 1.88, 0), d + Vector3(0.12, 1.88, 0), 0.01, 0.01, steel, 5)
	Kit.box(n, Vector3(0.12, 0.2, 0.05), d + Vector3(0.1, 1.72, 0), Kit.mat(Color("dfeef2"), 0.1))
	Kit.limb(n, d + Vector3(0.1, 1.62, 0), p + Vector3(s * 0.2, 0.68, 0.3), 0.004, 0.004, Kit.mat(Color("dfeef2"), 0.2), 4)
	Kit.box(n, Vector3(0.08, 0.32, 0.42), p + Vector3(s * 1.18, 1.5, -0.2), Kit.mat(Color("2a2f34"), 0.4))
	Kit.box(n, Vector3(0.02, 0.24, 0.34), p + Vector3(s * 1.135, 1.5, -0.2), Kit.mat(Color("2f7a5a"), 0.3, false, 0.5))
	if info["id"] == "hospital":
		Kit.limb(n, p + Vector3(-1.1, 2.3, -1.3), p + Vector3(1.2, 2.3, -1.3), 0.015, 0.015, steel, 5)
		for i in 9:
			Kit.box(n, Vector3(0.14, 1.7, 0.05 + 0.05 * (i % 2)), p + Vector3(s * (1.1 - i * 0.13), 1.42, -1.3), Kit.mat(Color("a9cfc9") if i % 2 == 0 else Color("b8dad4")))

# --- Police station ----------------------------------------------------------

static func _station(w: Node3D, n: Node3D, info: Dictionary, hw: float, hd: float, back: float, tone: Color) -> void:
	_counter(n, back, 4.2, tone)
	Kit.box(n, Vector3(4.3, 0.12, 0.62), Vector3(0, 0.6, back + 0.01), Kit.mat(Color("f1f1ee")))
	Kit.box(n, Vector3(3.2, 1.5, 0.05), Vector3(0, 2.0, -hd + 0.18), Kit.mat(tone.darkened(0.2)))
	var l := Kit.label(n, "POLICE", Vector3(0, 2.1, -hd + 0.24), 64)
	l.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	l.no_depth_test = false
	# Two cells along the right wall.
	var bar := Kit.mat(Color("5a6268"), 0.35)
	for i in 2:
		var z := -hd + 0.15 + i * 3.1
		var x := hw - 3.0
		for k in 17:  # The front, with a gate in the middle.
			Kit.limb(n, Vector3(x, 0.03, z + 0.15 + k * 0.175), Vector3(x, 2.6, z + 0.15 + k * 0.175), 0.016, 0.016, bar, 5)
		for y: float in [0.1, 1.2, 2.6]:
			Kit.box(n, Vector3(0.05, 0.05, 3.0), Vector3(x, y, z + 1.5), bar)
		Kit.box(n, Vector3(0.09, 0.2, 0.14), Vector3(x, 1.1, z + 2.0), Kit.mat(Color("3a4046"), 0.3))
		Kit.block(n, Vector3(0.1, 2.7, 3.0), Vector3(x, 1.35, z + 1.5))
		Kit.box(n, Vector3(3.0, 2.7, 0.12), Vector3(hw - 1.5, 1.35, z + 3.05), Kit.mat(Color("b9bfc2")), true)
		Kit.box(n, Vector3(0.6, 0.08, 2.2), Vector3(hw - 0.5, 0.46, z + 1.5), Kit.mat(Color("8a8f92")), true)
		Kit.box(n, Vector3(0.6, 0.06, 0.5), Vector3(hw - 0.5, 0.53, z + 0.7), Kit.mat(Color("9fb0ba")))
		_mark(w, n, info, "cell", Vector3(hw - 1.6, 0.03, z + 1.5), -PI / 2.0)
		_mark(w, n, info, "gate", Vector3(x - 0.9, 0.03, z + 1.5), PI / 2.0)
	_someone(w, n, "prisoner", "man", Vector3(hw - 0.62, 0.0, -hd + 1.85), -PI / 2.0, "a man in the cell", "bench")
	# Desks where statements are written.
	for z: float in [-hd * 0.35, hd * 0.25]:
		var p := Vector3(-hw + 1.6, 0, z)
		Joinery.stamp(n, "police desk", p, PI / 2.0, func(q: Node3D) -> void: Joinery.table(q, Vector3(1.6, 0.77, 0.8), WOOD, 3))
		Kit.block(n, Vector3(0.8, 0.76, 1.6), p + Vector3(0, 0.38, 0))
		Joinery.stamp(n, "computer", p + Vector3(0.0, 0.77, 0.1), PI / 2.0, Joinery.computer)
		Kit.box(n, Vector3(0.24, 0.05, 0.32), p + Vector3(0.1, 0.795, -0.5), Kit.mat(Color("fbf7ea")))
		Joinery.stamp(n, "desk chair", p + Vector3(0.85, 0, 0), -PI / 2.0, func(q: Node3D) -> void: Joinery.office_chair(q, Vector3(0.52, 0.95, 0.52), Color("33506e")))
		_seat(w, n, p + Vector3(0.85, 0, 0), -PI / 2.0)
	_someone(w, n, "constable", "worker", Vector3(-hw + 0.75, 0.03, hd * 0.25), PI / 2.0, "constable", "", 6, 22)
	_mark(w, n, info, "statement", Vector3(-hw + 3.0, 0.03, -hd * 0.35))
	_board(n, Vector3(-hw * 0.55, 1.9, -hd + 0.18), Vector2(2.2, 1.2), ["LOST AND FOUND", "a brown cat, very proud", "one shoe, left, size 41", "keys with a blue ribbon"], false)
	_waiting(w, n, Vector3(3.9, 0, hd - 0.7), PI, tone.lightened(0.3), 3)
	for i in 4:
		var f := Joinery.stamp(n, "files", Vector3(-hw + 0.5 + i * 0.52, 0.03, -hd + 0.46), 0.0, func(q: Node3D) -> void: Joinery.case(q, Vector3(0.5, 1.35, 0.55), Color("9aa6a8"), ["drawers"], 0.05))
		Kit.block(f, Vector3(0.5, 1.35, 0.55), Vector3(0, 0.67, 0))
	Joinery.stamp(n, "station case", Vector3(-hw + 0.36, 0.03, -hd * 0.05), PI / 2.0, func(q: Node3D) -> void: Joinery.bookcase(q, Vector3(1.6, 1.9, 0.36), WOOD, [Color("33506e"), Color("5b7685"), Color("7c2f3d"), Color("3a4046")]))
	Kit.block(n, Vector3(0.4, 1.9, 1.6), Vector3(-hw + 0.36, 0.95, -hd * 0.05))

# --- School and madrasa ------------------------------------------------------

static func _class(w: Node3D, n: Node3D, info: Dictionary, hw: float, hd: float, back: float, tone: Color) -> void:
	var old: bool = info["id"] == "college"
	_board(n, Vector3(0, 1.75, -hd + 0.18), Vector2(4.4, 1.5), (["Weights and measures", "1 dirham = 2.975 g", "What is a fair price?"] if old else ["Today: rivers", "Nile   Euphrates   Tigris", "7 x 8 = 56"]))
	Kit.box(n, Vector3(1.6, 0.05, 0.7), Vector3(-2.3, 0.76, back), Kit.mat(WOOD))
	Kit.block(n, Vector3(1.6, 0.76, 0.7), Vector3(-2.3, 0.38, back))
	for x: float in [-3.0, -1.6]:
		Kit.box(n, Vector3(0.06, 0.74, 0.6), Vector3(x, 0.37, back), Kit.mat(WOOD))
	Kit.blob(n, Vector3(-2.7, 1.0, back), Vector3.ONE * 0.16, Kit.mat(Color("3d86b3"), 0.4), 12)
	for i in 3:
		Kit.box(n, Vector3(0.24, 0.04, 0.32), Vector3(-1.9, 0.8 + i * 0.04, back), Kit.mat([Color("7c2f3d"), Color("3f5d4c"), Color("c98a2e")][i]))
	var high := 0.45 if old else 0.36
	var k := 0
	for z in int((hd * 2.0 - 4.6) / 1.5):
		for x: float in [-hw * 0.62, -hw * 0.27, hw * 0.27, hw * 0.62]:
			var p := Vector3(x, 0, back + 2.6 + z * 1.5)
			Joinery.stamp(n, "school desk %s %s" % [high, tone], p, 0.0, func(q: Node3D) -> void: _pupil_desk(q, high, tone))
			Kit.block(n, Vector3(1.0, high + 0.28, 0.5), p + Vector3(0, (high + 0.28) / 2.0, -0.45))
			k += 1
			if k % 4 == 2 and k < 12:
				_someone(w, n, "%s_pupil_%d" % [info["id"], k], (["student", "sister", "student"] if old else ["boy", "girl", "boy"])[int(k / 4.0) % 3], p + Vector3(0, 0.02, 0.06), PI, "a student" if old else "a pupil", "bench", 8, 15)
				Kit.box(n, Vector3(0.36, 0.02, 0.26), p + Vector3(0, high + 0.3, -0.42), Kit.mat(Color("fbf7ea")))
			else:
				_seat(w, n, p + Vector3(0, 0, 0.1), PI, high)
	for s: float in [-1.0, 1.0]:
		Kit.box(n, Vector3(0.05, 1.1, 1.6), Vector3(s * (hw - 0.17), 1.8, 0), Kit.mat([Color("9fc1cc"), Color("d9c48f")][0 if s < 0.0 else 1]))
		for i in 6:
			Kit.blob(n, Vector3(s * (hw - 0.21), 1.5 + (i * 7 % 5) * 0.16, -0.6 + i * 0.24), Vector3(0.01, 0.1, 0.16), Kit.mat([Color("6f9a45"), Color("c9a878")][i % 2]), 7, 0.2)
	_mark(w, n, info, "teach", Vector3(1.6, 0.03, back + 0.4), 0.0)

## A desk with a tray under its top, and a chair of bent wood on steel legs. The pupil looks to -Z.
static func _pupil_desk(q: Node3D, high: float, tone: Color) -> void:
	var grey := Color("6d757a")
	var top := high + 0.27
	Joinery._wood(q, Vector3(1.0, 0.028, 0.5), Vector3(0, top, -0.45), Color("c9a878"))
	Joinery._box(q, Vector3(0.9, 0.012, 0.40), Vector3(0, top - 0.13, -0.47), grey, 0.4, 0)
	Joinery._box(q, Vector3(0.9, 0.12, 0.012), Vector3(0, top - 0.07, -0.67), grey, 0.4, 0)
	Joinery._box(q, Vector3(0.30, 0.006, 0.02), Vector3(0, top + 0.012, -0.66), grey.darkened(0.3), 0.6, 0)
	for x: float in [-0.45, 0.45]:
		for z: float in [-0.66, -0.25]:
			Joinery._rod(q, Vector3(x, 0.02, z), Vector3(x, top - 0.01, z), 0.014, grey)
		Joinery._rod(q, Vector3(x, top - 0.13, -0.66), Vector3(x, top - 0.13, -0.25), 0.010, grey)
		Joinery._rod(q, Vector3(x, 0.12, -0.66), Vector3(x, 0.12, -0.25), 0.010, grey)
	Joinery._rod(q, Vector3(0.47, top - 0.06, -0.3), Vector3(0.47, top - 0.06, -0.36), 0.006, grey)
	Joinery.cushion(q, Vector3(0.13, 0.26, 0.24), Vector3(0.53, top - 0.22, -0.42), [Color("c2453c"), Color("33506e")][int(high * 100.0) % 2], 0.42)
	for x: float in [-0.17, 0.17]:
		Joinery._rod(q, Vector3(x, 0.02, -0.08), Vector3(x, high - 0.03, -0.06), 0.012, grey)
		Joinery._rod(q, Vector3(x, 0.02, 0.32), Vector3(x, high - 0.03, 0.24), 0.012, grey)
		Joinery._rod(q, Vector3(x, high - 0.03, 0.24), Vector3(x, high + 0.42, 0.33), 0.012, grey)
		Joinery._rod(q, Vector3(x, high - 0.03, -0.06), Vector3(x, high - 0.03, 0.24), 0.012, grey)
	Joinery.cushion(q, Vector3(0.40, 0.035, 0.38), Vector3(0, high - 0.005, 0.09), tone.lightened(0.2), 0.45, 0)
	Joinery.cushion(q, Vector3(0.39, 0.20, 0.03), Vector3(0, high + 0.32, 0.30), tone.lightened(0.2), 0.45, 0).rotation.x = 0.18

static func _madrasa(w: Node3D, n: Node3D, info: Dictionary, hw: float, hd: float, back: float, tone: Color) -> void:
	var red := Kit.mat(Color("7c2f3d"))
	var pale := Kit.mat(Color("d9c48f"))
	Kit.box(n, Vector3(hw * 1.8, 0.016, hd * 1.45), Vector3(0, 0.045, -0.5), red)
	for z in int(hd * 1.4 / 1.1):
		Kit.box(n, Vector3(hw * 1.75, 0.018, 0.07), Vector3(0, 0.046, -hd * 0.72 - 0.4 + z * 1.1), pale)
	# Arched niches in the back wall, one of them the board.
	_board(n, Vector3(0, 1.75, -hd + 0.18), Vector2(3.4, 1.4), ["ا   ب   ت   ث   ج", "alif  ba  ta  tha  jim"])
	for s: float in [-1.0, 1.0]:
		var c := Vector3(s * (hw - 1.3), 0, -hd + 0.2)
		Kit.box(n, Vector3(1.5, 2.2, 0.1), c + Vector3(0, 1.1, 0), Kit.mat(tone.lerp(Color("f1e6cc"), 0.5)))
		for y in 3:
			Kit.box(n, Vector3(1.4, 0.05, 0.36), c + Vector3(0, 0.55 + y * 0.55, 0.16), Kit.mat(WOOD))
			for i in 8:
				Kit.box(n, Vector3(0.13, 0.32, 0.24), c + Vector3(-0.56 + i * 0.16, 0.74 + y * 0.55, 0.16), Kit.mat([Color("1f5c4a"), Color("7c2f3d"), Color("5a3a28"), Color("33506e")][(i + y * 3) % 4]))
				Kit.box(n, Vector3(0.09, 0.03, 0.25), c + Vector3(-0.56 + i * 0.16, 0.82 + y * 0.55, 0.162), Kit.mat(Color("d9a441"), 0.4))
	# Low folding stands for the books, in a half circle around the teacher.
	var who := [["boy", "a pupil, seven"], ["girl", "a pupil, eight"], ["boy", "a pupil, nine"], ["student", "a student of tajwid"]]
	for i in 7:
		var a := lerpf(-1.15, 1.15, i / 6.0)
		var p := Vector3(sin(a) * hw * 0.7, 0.05, back + 1.2 + cos(a) * 2.9)
		var yaw := atan2(-p.x, back - p.z)
		var out := Vector3(sin(yaw), 0, cos(yaw))
		stand(n, p + out * 0.62, yaw)
		if i % 2 == 0:
			_someone(w, n, "madrasa_%d" % i, who[i / 2][0], p, yaw, who[i / 2][1], "ground", 8, 19)
		else:
			w.seats.append({"pos": n.transform * p, "yaw": n.rotation.y + yaw, "pose": "ground"})
			_mark(w, n, info, "mat", p, yaw)
	stand(n, Vector3(0, 0.05, back + 0.1), 0.0)
	_mark(w, n, info, "class", Vector3(0, 0.05, back + 2.2), PI)
	for s: float in [-1.0, 1.0]:  # Shoes stay by the door.
		Kit.box(n, Vector3(1.6, 0.5, 0.35), Vector3(s * 2.6, 0.25, hd - 0.5), Kit.mat(WOOD), true)
		for i in 5:
			Kit.box(n, Vector3(0.09, 0.07, 0.24), Vector3(s * 2.6 - 0.6 + i * 0.3, 0.54, hd - 0.5), Kit.mat([Color("3a2a1c"), Color("7a4a2c"), Color("22252a")][i % 3]))

## A folding stand with an open book, about knee high.
static func stand(n: Node3D, p: Vector3, yaw: float) -> void:
	var q := Node3D.new()
	q.position = p
	q.rotation.y = yaw
	n.add_child(q)
	for s: float in [-1.0, 1.0]:
		var leg := Kit.box(q, Vector3(0.34, 0.42, 0.02), Vector3(0, 0.17, 0), Kit.mat(Color("7a5030")))
		leg.rotation.x = s * 0.7
		var page := Kit.box(q, Vector3(0.17, 0.012, 0.24), Vector3(s * 0.085, 0.345, 0), Kit.mat(Color("fbf6e6")))
		page.rotation.z = s * 0.24
	Kit.box(q, Vector3(0.36, 0.01, 0.25), Vector3(0, 0.325, 0), Kit.mat(Color("1f5c4a")))

# --- Gym ---------------------------------------------------------------------

## The hall is 18 by 18. The ring stands in the front left corner. gym.gd lets people use what is marked here.
static func _gym(w: Node3D, n: Node3D, info: Dictionary, hw: float, hd: float) -> void:
	var iron := Kit.mat(Color("2a2e33"), 0.45)
	var chrome := Kit.mat(Color("c9ced2"), 0.2)
	var red := Kit.mat(Color("c23b2e"), 0.5)
	for i in 6:
		for k in 6:
			if (i + k) % 2 == 0:
				Kit.box(n, Vector3(2.9, 0.006, 2.9), Vector3(-hw + 1.6 + i * 2.95, 0.035, -hd + 1.6 + k * 2.95), Kit.mat(Color("4a4f54"), 0.95))
	_counter(n, -hd + 2.0, 2.6, Color("c23b2e"))
	Kit.box(n, Vector3(6.0, 1.9, 0.04), Vector3(-5.4, 1.35, -hd + 0.16), Kit.mat(Color("b9ccd4"), 0.06))
	Kit.box(n, Vector3(0.04, 1.9, 8.0), Vector3(hw - 0.16, 1.35, 1.0), Kit.mat(Color("b9ccd4"), 0.06))
	# The ring: canvas, posts, three ropes, open on the side of the room.
	var c := Vector3(-5.0, 0, 4.6)
	var r := 3.1
	Kit.box(n, Vector3(r * 2 + 0.5, 0.1, r * 2 + 0.5), c + Vector3(0, 0.05, 0), Kit.mat(Color("33506e")), true)
	Kit.box(n, Vector3(r * 2, 0.02, r * 2), c + Vector3(0, 0.105, 0), Kit.mat(Color("e6e2d6"), 0.95))
	Kit.put(n, Kit.lathe([Vector2(0.9, 0), Vector2(0.9, 0.006), Vector2(0, 0.006)], 24), Kit.mat(Color("c23b2e")), c + Vector3(0, 0.114, 0))
	var corners := [Vector3(r, 0, r), Vector3(-r, 0, r), Vector3(-r, 0, -r), Vector3(r, 0, -r)]
	var ropes := {0.55: Kit.mat(Color("f1eee6")), 0.92: Kit.mat(Color("33608c")), 1.3: red}
	for i in 4:
		var d: Vector3 = corners[i]
		Kit.limb(n, c + d, c + d + Vector3(0, 1.45, 0), 0.06, 0.06, iron, 8)
		Kit.box(n, Vector3(0.22, 0.9, 0.22), c + d * 0.965 + Vector3(0, 0.9, 0), Kit.mat([Color("c23b2e"), Color("f1eee6"), Color("33608c"), Color("f1eee6")][i]))
		if i == 3:
			continue
		var e: Vector3 = corners[i + 1]
		for y: float in ropes:
			Kit.limb(n, c + d + Vector3(0, y, 0), c + e + Vector3(0, y, 0), 0.022, 0.022, ropes[y], 6)
		Kit.block(n, Vector3(maxf(0.1, absf(d.x - e.x)), 1.5, maxf(0.1, absf(d.z - e.z))), c + (d + e) / 2.0 + Vector3(0, 0.75, 0))
	for z: float in [-2.2, 2.2]:  # Ropes beside the way in.
		var from := Vector3(r, 0, signf(z) * r)
		var to := Vector3(r, 0, signf(z) * 0.8)
		for y: float in ropes:
			Kit.limb(n, c + from + Vector3(0, y, 0), c + to + Vector3(0, y, 0), 0.022, 0.022, ropes[y], 6)
		Kit.limb(n, c + to, c + to + Vector3(0, 1.4, 0), 0.03, 0.03, iron, 6)
		Kit.block(n, Vector3(0.1, 1.5, 2.3), c + (from + to) / 2.0 + Vector3(0, 0.75, 0))
	_mark(w, n, info, "ring", c + Vector3(0, 0.12, 0), PI / 2.0)
	_mark(w, n, info, "ringside", c + Vector3(r + 0.8, 0.03, 0), -PI / 2.0)
	_someone(w, n, "boxer", "student", c + Vector3(-1.6, 0.12, 0), PI / 2.0, "a boxer", "", 7, 23)
	_someone(w, n, "grappler", "man", c + Vector3(r + 1.4, 0.03, 2.4), PI, "a wrestler", "", 7, 23)
	# Two benches with a bar on the rack.
	for i in 2:
		var p := Vector3(2.0 + i * 3.0, 0, -hd + 4.4)
		Kit.box(n, Vector3(0.32, 0.09, 1.3), p + Vector3(0, 0.42, 0), red)
		Kit.box(n, Vector3(0.1, 0.38, 1.0), p + Vector3(0, 0.19, 0), iron)
		Kit.box(n, Vector3(0.5, 0.05, 0.1), p + Vector3(0, 0.05, 0.5), iron)
		Kit.block(n, Vector3(0.34, 0.45, 1.3), p + Vector3(0, 0.22, 0))
		for x: float in [-0.52, 0.52]:
			Kit.limb(n, p + Vector3(x, 0.03, -0.62), p + Vector3(x, 1.0, -0.62), 0.03, 0.03, iron, 6)
		_barbell(n, p + Vector3(0, 1.03, -0.6), 1.9, 2)
		_mark(w, n, info, "bench", p + Vector3(0.75, 0.03, 0.3), -PI / 2.0)
		_mark(w, n, info, "bench_lie", p + Vector3(0, 0.0, 0.05), 0.0)
	# Squat rack.
	var q := Vector3(hw - 1.6, 0, -hd + 1.6)
	for x: float in [-0.6, 0.6]:
		for z: float in [-0.5, 0.5]:
			Kit.limb(n, q + Vector3(x, 0.03, z), q + Vector3(x, 2.3, z), 0.035, 0.035, iron, 6)
		Kit.limb(n, q + Vector3(x, 2.3, -0.5), q + Vector3(x, 2.3, 0.5), 0.03, 0.03, iron, 6)
	Kit.limb(n, q + Vector3(-0.6, 2.3, 0.5), q + Vector3(0.6, 2.3, 0.5), 0.02, 0.02, chrome, 6)
	_barbell(n, q + Vector3(0, 1.38, 0.55), 2.0, 3)
	Kit.block(n, Vector3(1.3, 2.3, 0.9), q + Vector3(0, 1.15, -0.1))
	_mark(w, n, info, "squat", q + Vector3(0, 0.03, 1.25), PI)
	# Treadmills in front of the windows.
	for i in 2:
		var t := Vector3(3.6 + i * 2.0, 0, hd - 2.0)
		Kit.box(n, Vector3(0.75, 0.14, 1.7), t + Vector3(0, 0.1, 0), iron, true)
		Kit.box(n, Vector3(0.52, 0.02, 1.6), t + Vector3(0, 0.175, 0), Kit.mat(Color("17191c"), 0.95))
		for x: float in [-0.34, 0.34]:
			Kit.limb(n, t + Vector3(x, 0.15, 0.7), t + Vector3(x, 1.15, 0.82), 0.03, 0.03, chrome, 6)
			Kit.limb(n, t + Vector3(x, 1.0, 0.8), t + Vector3(x, 1.0, 0.3), 0.022, 0.022, iron, 6)
		Kit.box(n, Vector3(0.72, 0.3, 0.06), t + Vector3(0, 1.22, 0.84), Kit.mat(Color("22252a"), 0.3))
		Kit.box(n, Vector3(0.3, 0.16, 0.02), t + Vector3(0, 1.24, 0.8), Kit.mat(Color("58c08a"), 0.3, false, 0.7))
		_mark(w, n, info, "treadmill", t + Vector3(0, 0.03, -1.3), 0.0)
		_mark(w, n, info, "treadmill_on", t + Vector3(0, 0.185, -0.1), 0.0)
	# Pull-up bar.
	var u := Vector3(hw - 1.6, 0, 2.6)
	for z: float in [-0.75, 0.75]:
		Kit.limb(n, u + Vector3(0, 0.03, z), u + Vector3(0, 2.45, z), 0.045, 0.045, iron, 8)
		Kit.box(n, Vector3(1.0, 0.06, 0.12), u + Vector3(0, 0.06, z), iron)
		Kit.block(n, Vector3(0.1, 2.4, 0.1), u + Vector3(0, 1.2, z))
	Kit.limb(n, u + Vector3(0, 2.42, -0.75), u + Vector3(0, 2.42, 0.75), 0.02, 0.02, chrome, 8)
	_mark(w, n, info, "pullup", u + Vector3(0, 0.03, 0), -PI / 2.0)
	# Dumbbells on a rack under the mirror.
	var b := Vector3(-5.4, 0, -hd + 0.6)
	for y in 2:
		Kit.box(n, Vector3(3.6, 0.05, 0.34), b + Vector3(0, 0.4 + y * 0.42, 0), iron)
		for i in 9:
			dumbbell(n, b + Vector3(-1.6 + i * 0.4, 0.49 + y * 0.42, 0), 0.05 + 0.004 * i)
	for x: float in [-1.7, 1.7]:
		Kit.box(n, Vector3(0.06, 0.85, 0.36), b + Vector3(x, 0.42, 0), iron)
	Kit.block(n, Vector3(3.6, 0.95, 0.4), b + Vector3(0, 0.47, 0))
	_mark(w, n, info, "dumbbell", b + Vector3(0, 0.03, 0.95), PI)
	# Frame for the heavy bags. The bags themselves swing, so gym.gd hangs them.
	for i in 2:
		var h := Vector3(-7.2 + i * 2.6, 0, -hd + 4.0)
		Kit.limb(n, h + Vector3(0, 3.35, 0), h + Vector3(0, 2.9, 0), 0.015, 0.015, chrome, 5)
		Kit.box(n, Vector3(0.5, 0.05, 0.5), h + Vector3(0, 3.36, 0), iron)
		_mark(w, n, info, "bag", h, 0.0)
	# Water, lockers, benches to rest on.
	Kit.box(n, Vector3(0.4, 1.0, 0.4), Vector3(2.2, 0.5, -hd + 0.45), Kit.mat(Color("eceeec"), 0.4), true)
	Kit.put(n, Kit.lathe([Vector2(0.14, 0), Vector2(0.15, 0.3), Vector2(0.05, 0.38), Vector2(0, 0.38)], 14), Kit.mat(Color("8fc7dd"), 0.1), Vector3(2.2, 1.0, -hd + 0.45))
	_mark(w, n, info, "water", Vector3(2.2, 0.03, -hd + 1.3), PI)
	for i in 5:
		Kit.box(n, Vector3(0.5, 1.9, 0.5), Vector3(-hw + 0.45, 0.95, -hd + 5.6 + i * 0.52 - 0.6), Kit.mat(Color("5b7685") if i % 2 == 0 else Color("6a8796"), 0.5), true)
	for x: float in [2.4, 6.4]:
		Kit.box(n, Vector3(1.6, 0.08, 0.36), Vector3(x, 0.44, 1.2), Kit.mat(WOOD), true)
		Kit.box(n, Vector3(1.3, 0.4, 0.08), Vector3(x, 0.2, 1.2), iron)
		_seat(w, n, Vector3(x, 0, 1.2), 0.0)

static func _barbell(n: Node3D, p: Vector3, long: float, plates: int) -> void:
	Kit.limb(n, p - Vector3(long / 2, 0, 0), p + Vector3(long / 2, 0, 0), 0.016, 0.016, Kit.mat(Color("c9ced2"), 0.2), 8)
	for s: float in [-1.0, 1.0]:
		for i in plates:
			var disc := Kit.put(n, Kit.lathe([Vector2(0, -0.02), Vector2(0.21 - i * 0.035, -0.02), Vector2(0.21 - i * 0.035, 0.02), Vector2(0, 0.02)], 18), Kit.mat([Color("23262b"), Color("c23b2e"), Color("33608c")][i % 3], 0.6), p + Vector3(s * (long / 2 - 0.3 + i * 0.05), 0, 0))
			disc.rotation.z = PI / 2

static func dumbbell(n: Node3D, p: Vector3, r: float) -> void:
	Kit.limb(n, p - Vector3(0, 0, 0.09), p + Vector3(0, 0, 0.09), 0.014, 0.014, Kit.mat(Color("c9ced2"), 0.2), 6)
	for s: float in [-1.0, 1.0]:
		var d := Kit.put(n, Kit.lathe([Vector2(0, -0.035), Vector2(r, -0.035), Vector2(r, 0.035), Vector2(0, 0.035)], 10), Kit.mat(Color("23262b"), 0.6), p + Vector3(0, 0, s * 0.1))
		d.rotation.x = PI / 2

# --- Shops -------------------------------------------------------------------

static func _butcher(n: Node3D, hw: float, hd: float, back: float, tone: Color) -> void:
	for i in int(hw * 2.0):
		for k in int(hd * 2.0):
			if (i + k) % 2 == 0:
				Kit.box(n, Vector3(0.98, 0.004, 0.98), Vector3(-hw + 0.6 + i, 0.034, -hd + 0.6 + k), Kit.mat(Color("e9e6de"), 0.3))
	Kit.box(n, Vector3(hw * 1.85, 1.5, 0.03), Vector3(0, 0.9, -hd + 0.16), Kit.mat(Color("eef1ee"), 0.25))
	# A cold counter with glass.
	Kit.box(n, Vector3(5.0, 0.8, 0.8), Vector3(0, 0.4, back), Kit.mat(Color("e4e7e6"), 0.4), true)
	Kit.box(n, Vector3(5.1, 0.12, 0.84), Vector3(0, 0.3, back), Kit.mat(tone))
	Kit.box(n, Vector3(4.9, 0.03, 0.7), Vector3(0, 0.82, back), Kit.mat(Color("dfeef2"), 0.2))
	var glass := Kit.box(n, Vector3(5.0, 0.45, 0.02), Vector3(0, 1.05, back + 0.38), n.get_parent().Fittings.glass(), true)
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var meat := [Color("a8403a"), Color("b8544a"), Color("8f2f2e"), Color("c97a68")]
	for i in 16:
		var p := Vector3(-2.2 + (i % 8) * 0.62, 0.88, back + (0.14 if i < 8 else -0.14))
		Kit.blob(n, p, Vector3(0.17, 0.06, 0.1), Kit.mat(meat[(i * 3) % 4], 0.5), 9, 0.12)
		Kit.blob(n, p + Vector3(0.05, 0.035, 0), Vector3(0.09, 0.035, 0.07), Kit.mat(Color("f0dcc8"), 0.6), 7, 0.1)
	# Sides of lamb on a steel rail.
	Kit.limb(n, Vector3(-hw + 0.4, 2.55, -hd + 0.75), Vector3(hw - 0.4, 2.55, -hd + 0.75), 0.025, 0.025, Kit.mat(STEEL, 0.25), 8)
	for i in 6:
		var x := -hw * 0.78 + i * hw * 0.31
		Kit.limb(n, Vector3(x, 2.55, -hd + 0.75), Vector3(x, 2.35, -hd + 0.75), 0.012, 0.012, Kit.mat(STEEL, 0.25), 5)
		Kit.limb(n, Vector3(x, 2.4, -hd + 0.75), Vector3(x, 1.95, -hd + 0.75), 0.05, 0.11, Kit.mat(Color("c0685c"), 0.5), 9)
		Kit.blob(n, Vector3(x, 1.72, -hd + 0.75), Vector3(0.15, 0.36, 0.12), Kit.mat(Color("b5564c"), 0.5), 10, 0.06)
		for y in 4:
			Kit.box(n, Vector3(0.2, 0.018, 0.02), Vector3(x, 1.52 + y * 0.09, -hd + 0.872), Kit.mat(Color("efd9c6"), 0.6))
	Kit.put(n, Kit.lathe([Vector2(0.36, 0), Vector2(0.38, 0.75), Vector2(0.34, 0.8), Vector2(0, 0.8)], 14), Kit.mat(Color("a17d58")), Vector3(hw - 1.0, 0, back + 0.2))
	Kit.block(n, Vector3(0.7, 0.8, 0.7), Vector3(hw - 1.0, 0.4, back + 0.2))
	Kit.box(n, Vector3(0.26, 0.12, 0.01), Vector3(hw - 1.0, 0.87, back + 0.2), Kit.mat(STEEL, 0.15))
	Kit.box(n, Vector3(0.14, 0.03, 0.02), Vector3(hw - 1.2, 0.9, back + 0.2), Kit.mat(Color("3a2a1c")))
	Kit.box(n, Vector3(0.34, 0.1, 0.3), Vector3(1.9, 0.9, back), Kit.mat(Color("c9ced2"), 0.3))

static func _barber(w: Node3D, n: Node3D, info: Dictionary, hw: float, hd: float, back: float, tone: Color) -> void:
	_counter(n, back, 1.8, tone)
	for s: float in [-1.0, 1.0]:
		var p := Vector3(s * (hw - 1.35), 0, 0.2)
		Kit.box(n, Vector3(0.04, 1.2, 1.1), Vector3(s * (hw - 0.17), 1.6, p.z), Kit.mat(Color("b9ccd4"), 0.06))
		Kit.box(n, Vector3(0.4, 0.05, 1.3), Vector3(s * (hw - 0.34), 0.88, p.z), Kit.mat(WOOD))
		for i in 6:
			Kit.put(n, Kit.lathe([Vector2(0.03, 0), Vector2(0.03, 0.13), Vector2(0.012, 0.17), Vector2(0, 0.2)], 8), Kit.mat([Color("3d86b3"), Color("6f9a45"), Color("c98a2e")][i % 3], 0.2), Vector3(s * (hw - 0.3), 0.905, p.z - 0.5 + i * 0.18))
		# The chair, on one round foot.
		Kit.put(n, Kit.lathe([Vector2(0.3, 0), Vector2(0.28, 0.05), Vector2(0.06, 0.08), Vector2(0.06, 0.4), Vector2(0, 0.4)], 16), Kit.mat(STEEL, 0.25), p)
		Kit.box(n, Vector3(0.56, 0.12, 0.54), p + Vector3(0, 0.46, 0), Kit.mat(Color("7c2f3d"), 0.5))
		Kit.box(n, Vector3(0.1, 0.62, 0.5), p + Vector3(-s * 0.27, 0.8, 0), Kit.mat(Color("7c2f3d"), 0.5))
		Kit.blob(n, p + Vector3(-s * 0.27, 1.2, 0), Vector3(0.06, 0.09, 0.14), Kit.mat(Color("7c2f3d"), 0.5), 8)
		for z: float in [-0.3, 0.3]:
			Kit.box(n, Vector3(0.44, 0.05, 0.07), p + Vector3(0, 0.68, z), Kit.mat(STEEL, 0.3))
		_seat(w, n, p, s * PI / 2.0, 0.52)
		_mark(w, n, info, "chair", p, s * PI / 2.0)
	Kit.put(n, Kit.lathe([Vector2(0.1, 0), Vector2(0.1, 0.7), Vector2(0, 0.72)], 14), Kit.mat(Color("f1eee6"), 0.3), Vector3(1.75, 1.5, hd + 0.3))
	for i in 5:
		Kit.put(n, Kit.lathe([Vector2(0.104, 0), Vector2(0.104, 0.06)], 14), Kit.mat(Color("c23b2e") if i % 2 == 0 else Color("33608c"), 0.3), Vector3(1.75, 1.54 + i * 0.13, hd + 0.3))
	_waiting(w, n, Vector3(-hw + 1.4, 0, hd - 0.7), PI, tone.lightened(0.3), 3)

static func _tailor(n: Node3D, hw: float, hd: float, back: float, tone: Color) -> void:
	_counter(n, back, minf(hw * 1.1, 3.0), tone, 0.0, true)
	var dyes := [Color("7c2f3d"), Color("1f7a78"), Color("c98a2e"), Color("33506e"), Color("6b7f4a"), Color("8a5a80"), Color("e6dcc4"), Color("23262b")]
	# Rolls of cloth on the back wall.
	for y in 3:
		Kit.box(n, Vector3(hw * 1.5, 0.05, 0.4), Vector3(0, 0.7 + y * 0.62, -hd + 0.35), Kit.mat(WOOD))
		for i in int(hw * 1.5 / 0.24):
			var roll := Kit.put(n, Kit.lathe([Vector2(0.1, 0), Vector2(0.1, 0.38), Vector2(0, 0.38)], 12), Kit.mat(dyes[(i * 5 + y * 3) % 8]), Vector3(-hw * 0.75 + 0.14 + i * 0.24, 0.83 + y * 0.62, -hd + 0.17))
			roll.rotation.x = PI / 2
	# Robes on two rails.
	for s: float in [-1.0, 1.0]:
		var x := s * (hw - 0.55)
		Kit.limb(n, Vector3(x, 1.75, -1.3), Vector3(x, 1.75, 1.5), 0.02, 0.02, Kit.mat(STEEL, 0.25), 6)
		for z: float in [-1.3, 1.5]:
			Kit.limb(n, Vector3(x, 0.03, z), Vector3(x, 1.75, z), 0.02, 0.02, Kit.mat(STEEL, 0.25), 6)
		Kit.block(n, Vector3(0.5, 1.7, 2.9), Vector3(x, 0.85, 0.1))
		for i in 13:
			var z := -1.15 + i * 0.2
			var m := Kit.mat(dyes[(i * 3 + (2 if s > 0.0 else 5)) % 8])
			Kit.box(n, Vector3(0.42, 0.08, 0.07), Vector3(x, 1.62, z), m)
			Kit.put(n, Kit.lathe([Vector2(0.21, 0), Vector2(0.15, 0.9), Vector2(0.17, 1.05), Vector2(0, 1.1)], 8), m, Vector3(x, 0.55, z)).scale = Vector3(1, 1, 0.3)
	# Two dressed figures without faces.
	for s: float in [-1.0, 1.0]:
		var p := Vector3(s * hw * 0.42, 0.03, hd - 0.9)
		Kit.put(n, Kit.lathe([Vector2(0.2, 0), Vector2(0.2, 0.03), Vector2(0.02, 0.05), Vector2(0.02, 0.2)], 14), Kit.mat(STEEL, 0.3), p)
		Kit.put(n, Kit.lathe([Vector2(0.27, 0.18), Vector2(0.17, 0.95), Vector2(0.21, 1.3), Vector2(0.17, 1.42), Vector2(0.05, 1.5), Vector2(0.05, 1.56), Vector2(0, 1.58)], 16), Kit.mat(dyes[1 if s < 0.0 else 0]), p).scale = Vector3(1, 1, 0.72)
		Kit.put(n, Kit.lathe([Vector2(0.182, 0.94), Vector2(0.186, 1.0)], 16), Kit.mat(Color("d9a441"), 0.5), p).scale = Vector3(1, 1, 0.74)
		Kit.block(n, Vector3(0.4, 1.5, 0.35), p + Vector3(0, 0.75, 0))

static func _shoes(n: Node3D, hw: float, hd: float, back: float, tone: Color) -> void:
	_counter(n, back, 2.0, tone)
	for s: float in [-1.0, 1.0]:
		for y in 4:
			Kit.box(n, Vector3(0.36, 0.03, hd * 1.3), Vector3(s * (hw - 0.3 - (3 - y) * 0.06), 0.35 + y * 0.42, 0.2), Kit.mat(WOOD))
			Kit.box(n, Vector3(0.012, 0.045, hd * 1.3), Vector3(s * (hw - 0.485 - (3 - y) * 0.06), 0.35 + y * 0.42, 0.2), Kit.mat(Color("f1ead2")))
		for z in 5:
			Joinery._wood(n, Vector3(0.5, 1.95, 0.035), Vector3(s * (hw - 0.38), 0.99, 0.2 + (z - 2) * hd * 0.325), WOOD.darkened(0.15))
		Joinery._wood(n, Vector3(0.56, 0.05, hd * 1.3 + 0.08), Vector3(s * (hw - 0.4), 1.98, 0.2), WOOD.darkened(0.05))
		Kit.block(n, Vector3(0.6, 1.8, hd * 1.3), Vector3(s * (hw - 0.4), 0.9, 0.2))
	for i in 24:
		Kit.box(n, Vector3(0.34, 0.13, 0.22), Vector3(-1.9 + (i % 8) * 0.54, 0.4 + int(i / 8.0) * 0.14 + (i % 2) * 0.004, -hd + 0.4), Kit.mat([tone, Color("c98a2e"), Color("e9e4d6"), Color("33506e")][(i * 3) % 4]))
	var bench := Joinery.stamp(n, "shoe bench %s" % tone, Vector3(0, 0.03, hd * 0.25), 0.0, func(q: Node3D) -> void:
		for x: float in [-0.6, 0.6]:
			for z: float in [-0.17, 0.17]:
				Joinery.leg(q, Vector3(x, 0, z), 0.32, WOOD, 0.028)
		Joinery._wood(q, Vector3(1.38, 0.06, 0.46), Vector3(0, 0.31, 0), WOOD)
		Joinery.cushion(q, Vector3(1.4, 0.13, 0.5), Vector3(0, 0.39, 0), tone.darkened(0.1), 0.42)
		for i in 5:
			Kit.blob(q, Vector3(-0.52 + i * 0.26, 0.452, 0), Vector3(0.014, 0.008, 0.014), Kit.mat(tone.darkened(0.4)), 8))
	Kit.block(bench, Vector3(1.4, 0.42, 0.5), Vector3(0, 0.21, 0))

static func _flowers(n: Node3D, hw: float, hd: float, back: float, tone: Color) -> void:
	_counter(n, back, 2.0, tone)
	var petals := [Color("e2557a"), Color("f2c33a"), Color("f4f0ea"), Color("a45bc0"), Color("e8743a"), Color("d5333f")]
	var k := 0
	for s: float in [-1.0, 1.0]:
		for step in 2:
			var x := s * (hw - 0.45 - step * 0.55)
			Kit.box(n, Vector3(0.55, 0.62 - step * 0.36, hd * 1.35), Vector3(x, (0.62 - step * 0.36) / 2.0, 0.3), Kit.mat(WOOD), true)
			for i in int(hd * 1.35 / 0.46):
				k += 1
				var p := Vector3(x, 0.62 - step * 0.36, 0.3 - hd * 0.67 + 0.3 + i * 0.46)
				Kit.put(n, Kit.lathe([Vector2(0.11, 0), Vector2(0.15, 0.28), Vector2(0.13, 0.27), Vector2(0, 0.22)], 12), Kit.mat(STEEL.darkened(0.15), 0.3), p)
				for q in 7:
					var a := q * 2.4
					var tip := p + Vector3(cos(a) * 0.14 * (q % 3) / 2.0, 0.5 + 0.03 * (q % 4), sin(a) * 0.14 * (q % 3) / 2.0)
					Kit.limb(n, p + Vector3(0, 0.2, 0), tip, 0.006, 0.006, Kit.mat(Color("55803f")), 4)
					Kit.blob(n, tip, Vector3(0.05, 0.035, 0.05), Kit.mat(petals[(k * 5) % 6]), 7, 0.2)
	_plant(n, Vector3(-1.4, 0.03, -hd + 0.6))
	_plant(n, Vector3(1.4, 0.03, -hd + 0.6))

# --- Real goods --------------------------------------------------------------

## One light mesh of an item, a surface for each colour.
static func shelf_mesh(id: String) -> Array:
	if baked.has(id):
		return baked[id]
	Goods.fine = false
	var thing := Goods.make(id)
	Goods.fine = true
	var tools := {}
	for mi: MeshInstance3D in thing.find_children("*", "MeshInstance3D", true, false):
		var t := mi.transform
		var up := mi.get_parent()
		while up != null and up != thing:
			t = (up as Node3D).transform * t
			up = up.get_parent()
		for i in Kit.real(mi.mesh).get_surface_count():
			var m := mi.get_active_material(i)
			if not tools.has(m):
				tools[m] = SurfaceTool.new()
				(tools[m] as SurfaceTool).begin(Mesh.PRIMITIVE_TRIANGLES)
			(tools[m] as SurfaceTool).append_from(mi.mesh, i, t)
	var mesh := ArrayMesh.new()
	for m: Material in tools:
		(tools[m] as SurfaceTool).commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, m)
	thing.free()
	baked[id] = [mesh, mesh.get_aabb()]
	return baked[id]

## A shelf unit filled with the things that are really for sale, each kind in a row of its own.
static func shelf(n: Node3D, p: Vector3, long: float, yaw: float, ids: Array, first := 0) -> void:
	var s := Joinery.stamp(n, "rack %s" % snappedf(long, 0.01), p, yaw, func(q: Node3D) -> void: Joinery.rack(q, long, WOOD))
	Kit.block(s, Vector3(long, 2.1, 0.45), Vector3(0, 1.05, 0))
	var parts := maxi(1, int(long / 1.1))
	for y in 4:
		for q in parts:
			row(s, ids[(first + y * parts + q) % ids.size()], Vector3(-long / 2.0 + long * (q + 0.5) / parts, 0.122 + y * 0.52, 0.0), long / parts - 0.12, 0.42, 0.36)

## A row of one item along X, scaled down only when it is too big for the shelf.
static func row(parent: Node3D, id: String, p: Vector3, long: float, high := 0.42, deep := 0.36) -> void:
	var b: Array = shelf_mesh(id)
	var box: AABB = b[1]
	var k := minf(1.0, minf(high / maxf(box.size.y, 0.01), minf(long / maxf(box.size.x, 0.01), deep / maxf(box.size.z, 0.01))))
	var each := maxf(box.size.x * k + 0.05, 0.1)
	var many := clampi(int(long / each), 1, 7)
	var lines := 2 if box.size.z * k < deep * 0.45 else 1
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = b[0]
	mm.instance_count = many * lines
	var mid := box.get_center()
	for i in many * lines:
		var at := Vector3((i % many - (many - 1) / 2.0) * long / many, 0, 0.0 if lines == 1 else (0.09 if i < many else -0.09))
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * k), at - Vector3(mid.x, box.position.y, mid.z) * k))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.position = p
	Kit.fade_far(node, 24.0, 5.0)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)

## Goods set out in rooms that are not lined with shelves.
static func goods(n: Node3D, ids: Array, hw: float, hd: float, back: float, kind: String) -> void:
	match kind:
		"shoes":
			for s: float in [-1.0, 1.0]:
				for y in 4:
					var r := Node3D.new()
					r.position = Vector3(s * (hw - 0.3 - (3 - y) * 0.06), 0.37 + y * 0.42, 0.2)
					r.rotation.y = -s * PI / 2.0
					n.add_child(r)
					for q in 3:
						row(r, ids[(y + q) % ids.size()], Vector3((q - 1) * hd * 0.42, 0, 0), hd * 0.4, 0.3, 0.3)
		"cafe":
			for i in mini(4, ids.size()):
				row(n, ids[i], Vector3(-1.2 + i * 0.62, 1.01, back + 0.05), 0.5, 0.25, 0.3)
		"tailor", "butcher":
			row(n, ids[0], Vector3(-0.8, 1.01 if kind == "tailor" else 0.9, back), 0.6, 0.25, 0.3)
