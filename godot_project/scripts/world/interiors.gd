extends RefCounted
## Furniture for the rooms with a purpose of their own (hospital, police, school, madrasa, gym and the special
## shops), and the real goods on the shelves. rooms.gd calls it. The door is at +Z, the keeper stands near -Z.

const Kit := preload("res://scripts/world/kit.gd")
const Things := preload("res://scripts/world/things.gd")
const Fitted := preload("res://scripts/world/fitted.gd")
const Joinery := preload("res://scripts/world/joinery.gd")
const Equipment := preload("res://scripts/world/equipment.gd")
const Goods := preload("res://scripts/world/goods.gd")
const KINDS := ["ward", "station", "class", "madrasa", "gym", "butcher", "barber", "tailor", "shoes", "flowers"]
const LEAN := Basis(Vector3(1, 0, 0), Vector3(0, 0.29, 0.957), Vector3(0, -0.957, 0.29))  # A cushion that leans on the back of a sofa.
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

## A piece from Blender on the floor. A name with "seat" or "chair" stops people only up to the seat.
static func piece(n: Node3D, id: String, p: Vector3, yaw: float, colors: Array, size := Vector3.ONE) -> Node3D:
	var key := "%s %s %s" % ["seat " + id if id in ["bench", "bar_stool"] else id, colors, size]
	return Joinery.stamp(n, key, p, yaw, func(q: Node3D) -> void: Joinery.Indoor.model(q, id, colors, Vector3.ZERO, 0.0, size))

## Fills the middle of a room and its bare walls, but keeps a way free from the door to the counter.
static func fill(w: Node3D, n: Node3D, kind: String, hw: float, hd: float, back: float, tone: Color, selling: Array, luck: int) -> void:
	var wood: Color = [Color("8a6748"), Color("a57a52"), Color("6f4d34")][luck % 3]
	var cloth: Color = [Color("7a3f34"), Color("3f6f7a"), Color("5f6b3c"), Color("8a5a48")][luck % 4]
	if kind not in ["masjid", "madrasa", "store", "garage", "hall", "gym"]:
		piece(n, "extinguisher", Vector3(1.75, 0.35, hd - 0.13), PI, [])
	match kind:
		"shop":
			var from := back + 2.5
			var long := hd - 1.5 - from
			var parts := int(long / 1.5)
			for x: float in [-hw * 0.42, hw * 0.42] if hw < 4.9 else [-3.3, -1.55, 1.55, 3.3]:
				for i in parts:
					var g := piece(n, "gondola", Vector3(x, 0.03, from + long / 2.0 + (i - (parts - 1) / 2.0) * 1.5), PI / 2.0, [wood, tone])
					if selling.is_empty():
						continue
					for y in 3:
						for s: float in [-1.0, 1.0]:
							for q in 2:
								row(g, selling[(y * 2 + q + i + int(x * 3.0) + (3 if s > 0.0 else 0)) % selling.size()], Vector3((q - 0.5) * 0.7, 0.16 + y * 0.4, s * (0.21 - y * 0.03)), 0.62, 0.34, 0.33 - y * 0.05)
			for s: float in [-1.0, 1.0]:
				piece(n, "basket", Vector3(s * 1.5, 0.03, hd - 0.55), 0.0, [Color("b98a52")])
			if cold(selling, kind, hw):
				drinks_fridge(w, n, Vector3(2.75, 0.03, -hd + 0.47), 0.0, DRINKS.filter(func(id: String) -> bool: return id in selling), tone, "shop_" + Kit.shop)
		"cafe":
			_cafe(w, n, hw, hd, back, wood, cloth, tone, selling)
		"office":
			for s: float in [-1.0, 1.0]:
				if hw > 6.0:  # People at work beside the counter.
					var p := Vector3(s * (hw - 1.6), 0.03, back + 0.9)
					piece(n, "desk", p, 0.0, [wood])
					desk_things(n, p + Vector3(0, 0.755, 0), 0.0, luck)
					Joinery.stamp(n, "desk chair %s" % cloth, p + Vector3(0, 0, -0.8), 0.0, func(q: Node3D) -> void: Joinery.office_chair(q, Vector3(0.62, 1.1, 0.62), cloth))
					_seat(w, n, p + Vector3(0, -0.03, -0.8), 0.0)
					piece(n, "pillar", Vector3(s * 2.7, 0.03, 0.4), 0.0, [Color("ded8ca")], Vector3(1, (3.27 if n.position.y == 0.0 else 3.2) / 3.0, 1))
				piece(n, "wall_shelf", Vector3(s * (hw - 0.13), 1.75, hd * 0.05), -s * PI / 2.0, [wood, Color("3f6f8c"), tone])
		"books":
			if hw > 6.0:
				for s: float in [-1.0, 1.0]:
					Joinery.stamp(n, "sofa books %s" % cloth, Vector3(s * 2.1, 0.03, back + 1.08), -s * PI / 2.0, func(q: Node3D) -> void: Joinery.sofa(q, Vector3(1.55, 0.85, 0.92), cloth))
					_seat(w, n, Vector3(s * 2.0, 0.0, back + 1.08), -s * PI / 2.0)
					piece(n, "pillar", Vector3(s * 1.7, 0.03, -0.5), 0.0, [Color("ded8ca")], Vector3(1, 1.08, 1))
			else:
				piece(n, "cafe_table", Vector3(0, 0.03, hd * 0.3), 0.0, [Color("d8cdb8")])
		"ward":
			for s: float in [-1.0, 1.0]:
				for z: float in [-0.6, 3.2]:
					piece(n, "pillar", Vector3(s * 2.4, 0.03, z), 0.0, [Color("e4e9e7")], Vector3(1, 1.08, 1))
				for k: float in [-1.0, 1.0]:
					piece(n, "bench", Vector3(s * 4.5, 0.03, 3.9 + k * 0.31), 0.0 if k > 0.0 else PI, [tone.lerp(Color("dfe6e2"), 0.35), Color("a57a52")])
					_seat(w, n, Vector3(s * 4.5, 0, 3.9 + k * 0.38), 0.0 if k > 0.0 else PI)
		"station":  # Two benches back to back in the middle, for those who wait.
			for s: float in [-1.0, 1.0]:
				piece(n, "bench", Vector3(-0.6, 0.03, 1.55 + s * 0.31), 0.0 if s > 0.0 else PI, [Color("33506e"), wood])
				_seat(w, n, Vector3(-0.6, 0, 1.55 + s * 0.38), 0.0 if s > 0.0 else PI)
				piece(n, "pillar", Vector3(-0.6 + s * 1.9, 0.03, 1.55), 0.0, [Color("cfd3d6")], Vector3(1, 1.08, 1))
		"flowers":
			piece(n, "bench", Vector3(0, 0.03, hd * 0.3), 0.0, [cloth, wood], Vector3(0.8, 1, 1))
			_seat(w, n, Vector3(0, 0, hd * 0.3 + 0.08), 0.0)

## Whether a shop has drinks and room for a fridge beside the shelf behind the counter.
static func cold(selling: Array, kind: String, hw: float) -> bool:
	return kind == "shop" and hw > 3.8 and DRINKS.any(func(id: String) -> bool: return id in selling)

## Benches along the walls with small tables, a glass case with cakes, and a machine for coffee.
static func _cafe(w: Node3D, n: Node3D, hw: float, hd: float, back: float, wood: Color, cloth: Color, tone: Color, selling: Array) -> void:
	var from := back + 1.7
	var parts := maxi(1, int((hd - 0.9 - from) / 1.85))
	var step := (hd - 0.9 - from) / parts
	for s: float in [-1.0, 1.0]:
		var face := -s * PI / 2.0
		for i in parts:
			var z := from + step * (i + 0.5)
			piece(n, "bench", Vector3(s * (hw - 0.46), 0.03, z), face, [cloth, wood])
			piece(n, "cafe_table", Vector3(s * (hw - 1.14), 0.03, z), 0.0, [Color("eee9df")])
			single(n, "flower_vase", Transform3D(Basis(), Vector3(s * (hw - 1.14), 0.787, z + 0.12)), 24.0, i)
			piece(n, "cafe_chair", Vector3(s * (hw - 1.78), 0.03, z), -face, [wood, Color("d9c09a")])
			_seat(w, n, Vector3(s * (hw - 0.52), 0, z), face)
			_seat(w, n, Vector3(s * (hw - 1.78), 0, z), -face, 0.46)
			piece(n, "wall_lamp", Vector3(s * (hw - 0.13), 1.95, z), face, [Color("f3e3bd")])
	var wide := minf(hw * 1.1, 4.0)
	for x: float in [wide / 2.0 + 0.85, -wide / 2.0 - 0.85]:
		if absf(x) + 0.7 > hw - 0.15:
			continue
		var g := piece(n, "show_case", Vector3(x, 0.03, back), 0.0, [wood, Color("e6dfd2")])
		for p: Array in [[Vector3(1.37, 0.46, 0.006), Vector3(0, 0.755, 0.322), 0.0], [Vector3(1.37, 0.30, 0.006), Vector3(0, 1.11, 0.225), -0.95]]:
			var pane := Kit.box(g, p[0], p[1], w.Fittings.glass())
			pane.rotation.x = p[2]
			pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in 6:
			if selling.size() > 0:
				row(g, selling[i % selling.size()], Vector3((i % 3 - 1) * 0.44, [0.525, 0.767][i / 3], -0.03), 0.40, 0.20, 0.42)
		for i in 3:
			piece(g, "cake_stand", Vector3((i - 1) * 0.44, 0.998, -0.09), 0.0, [Color("f4efe4"), [Color("8a5230"), Color("e6c58a"), Color("5a3524")][i], [Color("f7efe0"), Color("d9738a"), Color("fff6e4")][i]], Vector3(0.95, 0.85, 0.95))
	piece(n, "coffee_machine", Vector3(-wide * 0.30, 1.04, back - 0.02), PI, [tone])
	if hw > 4.4:
		for s: float in [-1.0, 1.0]:
			piece(n, "screen", Vector3(s * 1.95, 0.03, hd - 1.55), s * PI / 2.0, [wood])

## Remembers a place in a room under a name, for the systems that let people use it.
static func _mark(w: Node3D, n: Node3D, info: Dictionary, what: String, p: Vector3, yaw := 0.0) -> void:
	w.insides[info["id"]].get_or_add(what, []).append({"pos": n.transform * p, "yaw": n.rotation.y + yaw})

static func _someone(w: Node3D, n: Node3D, id: String, type: String, p: Vector3, yaw: float, title: String, pose := "", from := 0, to := 24, clip := "idle") -> void:
	var at := n.transform * p
	w.keepers.append({"id": id, "type": type, "pos": [at.x, at.y, at.z], "yaw": rad_to_deg(n.rotation.y + yaw), "from": from, "to": to, "title": title, "pose": pose, "clip": clip, "near": 60})

static func _seat(w: Node3D, n: Node3D, p: Vector3, yaw: float, high := 0.45) -> void:
	w.seats.append({"pos": n.transform * (p + Vector3(0, 0.03, 0)), "yaw": n.rotation.y + yaw, "high": high})

static func _counter(n: Node3D, z: float, wide: float, tone: Color, x := 0.0, bare := false) -> void:
	var q := Joinery.stamp(n, "counter %s %s" % [snappedf(wide, 0.01), tone], Vector3(x, 0.03, z), 0.0, func(d: Node3D) -> void: Joinery.counter(d, wide, tone))
	if not bare:  # Not in the middle, where one stands to buy.
		single(q, "desk_bell", Transform3D(Basis(), Vector3(-wide * 0.30, 1.008, 0.2)))
		single(q, "pens", Transform3D(Basis(), Vector3(-wide * 0.44, 1.008, 0.12)))
		single(q, "notebook", Transform3D(Basis(Vector3.UP, 0.2), Vector3(-wide * 0.37, 1.008, -0.12)))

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

static func _board(n: Node3D, p: Vector3, size: Vector2, lines: Array, dark := true) -> void:
	Kit.box(n, Vector3(size.x + 0.12, size.y + 0.12, 0.04), p, Kit.mat(WOOD))
	Kit.box(n, Vector3(size.x, size.y, 0.05), p + Vector3(0, 0, 0.005), Kit.mat(Color("2c4a3e") if dark else Color("f4f2ea"), 0.8)).set_meta("skin", 0)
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
	Kit.box(n, Vector3(5.1, 2.2, 0.3), Vector3(0, 1.1, -hd + 0.3), white, true)
	for i in 4:
		Joinery.stamp(n, "medicine case low", Vector3(-1.86 + i * 1.24, 0.03, -hd + 0.62), 0.0, func(q: Node3D) -> void: Equipment.medicine_case(q, Vector3(1.2, 1.9, 0.34)))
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
		Joinery.stamp(n, "trolley", Vector3(s * (hw - 3.4), 0.03, -hd + 0.6), 0.0, Joinery.trolley)
		hang(n, "flowers" if s < 0.0 else "sea", Vector3(s * 3.6, 1.95, -hd + 0.125), 0.0)
	# The treatment corner: a stool, a lamp and a cabinet.
	var t := Vector3(-hw + 1.5, 0, hd - 2.6)
	Joinery.stamp(n, "doctor's stool", t + Vector3(0, 0.03, 0), 0.0, Equipment.round_stool)
	Joinery.stamp(n, "medicine case", Vector3(-hw + 0.38, 0.03, t.z), PI / 2.0, func(q: Node3D) -> void: Equipment.medicine_case(q, Vector3(1.0, 1.7, 0.42)))
	_mark(w, n, info, "care", t + Vector3(0.8, 0, 0))
	# A machine that sells juice.
	var m := Vector3(hw - 0.55, 0, hd - 2.4)
	Joinery.stamp(n, "juice machine", m + Vector3(0, 0.03, 0), -PI / 2.0, Equipment.juice_machine)
	_mark(w, n, info, "machine", m + Vector3(-1.0, 0, 0))

static func _bed(_w: Node3D, n: Node3D, info: Dictionary, p: Vector3, s: float, tone: Color) -> void:
	var steel := Kit.mat(STEEL, 0.3)
	var b := Joinery.stamp(n, "sick bed %s %s" % [s, tone], p, 0.0, func(q: Node3D) -> void: Joinery.sick_bed(q, s, tone))
	# Drip, monitor and curtain.
	var d := p + Vector3(s * 0.7, 0, 0.75)
	Joinery.stamp(n, "open drip", d + Vector3(0, 0.03, 0), 0.0, Equipment.drip)
	Kit.limb(n, d + Vector3(0.05, 1.32, 0.05), p + Vector3(s * 0.2, 0.68, 0.3), 0.004, 0.004, Kit.mat(Color("dfeef2"), 0.2), 6)
	Kit.box(n, Vector3(0.08, 0.32, 0.42), p + Vector3(s * 1.18, 1.5, -0.2), Kit.mat(Color("2a2f34"), 0.4))
	Kit.box(n, Vector3(0.02, 0.24, 0.34), p + Vector3(s * 1.135, 1.5, -0.2), Kit.mat(Color("2f7a5a"), 0.3, false, 0.5))
	if info["id"] == "hospital":
		Joinery.stamp(n, "ward curtain", p + Vector3(s * 0.55, 0.0, -1.3), 0.0, func(q: Node3D) -> void: Equipment.ward_curtain(q, 1.2, Color("a9cfc9")))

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
		Joinery.stamp(n, "cell bunk", Vector3(hw - 0.45, 0.03, z + 1.5), -PI / 2.0, Equipment.bunk)
		_mark(w, n, info, "cell", Vector3(hw - 1.6, 0.03, z + 1.5), -PI / 2.0)
		_mark(w, n, info, "gate", Vector3(x - 0.9, 0.03, z + 1.5), PI / 2.0)
	_someone(w, n, "prisoner", "man", Vector3(hw - 0.62, 0.0, -hd + 1.85), -PI / 2.0, "a man in the cell", "bench")
	# Desks where statements are written.
	for z: float in [-hd * 0.35, hd * 0.25]:
		var p := Vector3(-hw + 1.6, 0, z)
		piece(n, "desk", p + Vector3(0, 0.03, 0), -PI / 2.0, [WOOD])
		desk_things(n, p + Vector3(0, 0.785, 0), -PI / 2.0, int(z * 3.0))
		Joinery.stamp(n, "desk chair", p + Vector3(0.85, 0, 0), -PI / 2.0, func(q: Node3D) -> void: Joinery.office_chair(q, Vector3(0.52, 0.95, 0.52), Color("33506e")))
		_seat(w, n, p + Vector3(0.85, 0, 0), -PI / 2.0)
	_someone(w, n, "constable", "worker", Vector3(-hw + 0.75, 0.03, hd * 0.25), PI / 2.0, "constable", "", 6, 22)
	_mark(w, n, info, "statement", Vector3(-hw + 3.0, 0.03, -hd * 0.35))
	_board(n, Vector3(-hw * 0.55, 1.9, -hd + 0.18), Vector2(2.2, 1.2), ["LOST AND FOUND", "a brown cat, very proud", "one shoe, left, size 41", "keys with a blue ribbon"], false)
	_waiting(w, n, Vector3(3.9, 0, hd - 0.7), PI, tone.lightened(0.3), 3)
	for i in 4:
		var f := piece(n, "files", Vector3(-hw + 0.5 + i * 0.52, 0.03, -hd + 0.46), 0.0, [Color("9aa6a8")])
	Joinery.stamp(n, "station case", Vector3(-hw + 0.36, 0.03, -hd * 0.05), PI / 2.0, func(q: Node3D) -> void: Joinery.bookcase(q, Vector3(1.6, 1.9, 0.36), WOOD))
	library(n.get_child(-1), Vector3(1.6, 1.9, 0.36), 7)

# --- School and madrasa ------------------------------------------------------

static func _class(w: Node3D, n: Node3D, info: Dictionary, hw: float, hd: float, back: float, tone: Color) -> void:
	var old: bool = info["id"] == "college"
	_board(n, Vector3(0, 1.75, -hd + 0.18), Vector2(4.4, 1.5), (["Weights and measures", "1 dirham = 2.975 g", "What is a fair price?"] if old else ["Today: rivers", "Nile   Euphrates   Tigris", "7 x 8 = 56"]))
	Joinery.stamp(n, "teacher's desk", Vector3(-2.3, 0.03, back), PI, func(q: Node3D) -> void: Joinery.table(q, Vector3(1.6, 0.77, 0.7), WOOD, 3))
	single(n, "globe", Transform3D(Basis(), Vector3(-2.8, 0.80, back)))
	set_out(n, "book", [0, 1, 2].map(func(i: int) -> Transform3D: return Transform3D(Basis(Vector3.UP, i * 0.25), Vector3(0, i * 0.0335, 0))), 3).position = Vector3(-1.9, 0.80, back)
	single(n, "papers", Transform3D(Basis(Vector3.UP, 0.1), Vector3(-2.3, 0.80, back)))
	var high := 0.45 if old else 0.36
	var k := 0
	for z in int((hd * 2.0 - 4.6) / 1.5):
		for x: float in [-hw * 0.62, -hw * 0.27, hw * 0.27, hw * 0.62]:
			var p := Vector3(x, 0, back + 2.6 + z * 1.5)
			Joinery.stamp(n, "school desk %s %s" % [high, tone], p, 0.0, func(q: Node3D) -> void: _pupil_desk(q, high, tone))
			k += 1
			if k % 4 == 2 and k < 12:
				_someone(w, n, "%s_pupil_%d" % [info["id"], k], (["student", "sister", "student"] if old else ["boy", "girl", "boy"])[int(k / 4.0) % 3], p + Vector3(0, 0.02, 0.06), PI, "a student" if old else "a pupil", "bench", 8, 15)
				single(n, "notebook", Transform3D(Basis(), p + Vector3(0, high + 0.284, -0.42)), 24.0, k)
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
		Joinery.stamp(n, "quran case madrasa", c + Vector3(0, 0.03, 0.12), 0.0, func(q: Node3D) -> void: Joinery.quran_case(q, Vector3(1.6, 2.1, 0.4)))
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
		Joinery.stamp(n, "shoe rack 1.6", Vector3(s * 2.6, 0.03, hd - 0.45), PI, func(q: Node3D) -> void: Joinery.shoe_rack(q, 1.6))

## A folding stand with an open book, about knee high.
static func stand(n: Node3D, p: Vector3, yaw: float) -> void:
	Joinery.stamp(n, "rehal", p, yaw, func(q: Node3D) -> void: Joinery.rehal(q)).add_to_group("rehal")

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
	Kit.box(n, Vector3(r * 2, 0.02, r * 2), c + Vector3(0, 0.105, 0), Kit.mat(Color("e6e2d6"), 0.95)).set_meta("skin", 8)
	for e: float in [-1.0, 1.0]:  # A padded edge round the canvas, and a line inside the ropes.
		for turn: float in [0.0, PI / 2.0]:
			var side := Basis(Vector3.UP, turn)
			Joinery.cushion(Joinery._node(n, c + side * Vector3(0, 0.10, e * (r + 0.16)), turn), Vector3(r * 2 + 0.5, 0.07, 0.2), Vector3.ZERO, Color("33506e"), 0.42)
			Kit.box(Joinery._node(n, c + side * Vector3(0, 0.116, e * (r - 0.35)), turn), Vector3(r * 2 - 0.7, 0.003, 0.05), Vector3.ZERO, Kit.mat(Color("2f5880"), 0.95))
	Kit.put(n, Kit.lathe([Vector2(0.9, 0), Vector2(0.9, 0.006), Vector2(0, 0.006)], 24), Kit.mat(Color("c23b2e")), c + Vector3(0, 0.114, 0))
	var corners := [Vector3(r, 0, r), Vector3(-r, 0, r), Vector3(-r, 0, -r), Vector3(r, 0, -r)]
	var ropes := {0.55: Kit.mat(Color("f1eee6")), 0.92: Kit.mat(Color("33608c")), 1.3: red}
	for i in 4:
		var d: Vector3 = corners[i]
		var pad: Color = [Color("b03329"), Color("f1eee6"), Color("2f5880"), Color("f1eee6")][i]
		Joinery.stamp(n, "open ring post %s" % pad, c + d + Vector3(0, 0.1, 0), atan2(d.x, d.z), func(q: Node3D) -> void: Equipment.ring_post(q, pad))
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
		Joinery.stamp(n, "open bench press", p + Vector3(0, 0.03, 0), 0.0, Equipment.bench_press)
		_mark(w, n, info, "bench", p + Vector3(0.75, 0.03, 0.3), -PI / 2.0)
		_mark(w, n, info, "bench_lie", p + Vector3(0, 0.0, 0.05), 0.0)
	# Squat rack.
	var q := Vector3(hw - 1.6, 0, -hd + 1.6)
	Joinery.stamp(n, "open squat rack", q, 0.0, Equipment.squat_rack)
	_mark(w, n, info, "squat", q + Vector3(0, 0.03, 1.25), PI)
	# Treadmills in front of the windows.
	for i in 2:
		var t := Vector3(3.6 + i * 2.0, 0, hd - 2.0)
		Joinery.stamp(n, "open treadmill", t, 0.0, Equipment.treadmill)
		_mark(w, n, info, "treadmill", t + Vector3(0, 0.03, -1.3), 0.0)
		_mark(w, n, info, "treadmill_on", t + Vector3(0, 0.185, -0.1), 0.0)
	# Pull-up bar.
	var u := Vector3(hw - 1.6, 0, 2.6)
	Joinery.stamp(n, "open pull-up bar", u, 0.0, Equipment.pullup)
	_mark(w, n, info, "pullup", u + Vector3(0, 0.03, 0), -PI / 2.0)
	# Dumbbells on a rack under the mirror.
	var b := Vector3(-5.4, 0, -hd + 0.6)
	Joinery.stamp(n, "open weights", b + Vector3(0, 0.03, 0), 0.0, Equipment.weights)
	_mark(w, n, info, "dumbbell", b + Vector3(0, 0.03, 0.95), PI)
	# Frame for the heavy bags. The bags themselves swing, so gym.gd hangs them.
	for i in 2:
		var h := Vector3(-7.2 + i * 2.6, 0, -hd + 4.0)
		Kit.limb(n, h + Vector3(0, 3.35, 0), h + Vector3(0, 2.9, 0), 0.015, 0.015, chrome, 5)
		Kit.box(n, Vector3(0.5, 0.05, 0.5), h + Vector3(0, 3.36, 0), iron)
		_mark(w, n, info, "bag", h, 0.0)
	# Water, lockers, benches to rest on.
	Joinery.stamp(n, "water cooler", Vector3(2.2, 0.03, -hd + 0.45), 0.0, Equipment.cooler)
	_mark(w, n, info, "water", Vector3(2.2, 0.03, -hd + 1.3), PI)
	for i in 5:
		var tone_ := Color("5b7685") if i % 2 == 0 else Color("6a8796")
		Joinery.stamp(n, "locker %s" % tone_, Vector3(-hw + 0.45, 0.03, -hd + 5.0 + i * 0.52), PI / 2.0, func(q_: Node3D) -> void: Equipment.locker(q_, tone_))
	for x: float in [2.4, 6.4]:
		Joinery.stamp(n, "gym bench", Vector3(x, 0.03, 1.2), 0.0, func(q_: Node3D) -> void: Equipment.plank_bench(q_))
		_seat(w, n, Vector3(x, 0, 1.2), 0.0)

static func _barbell(n: Node3D, p: Vector3, long: float, plates: int) -> void:
	Equipment.barbell(n, p, long, plates)

static func dumbbell(n: Node3D, p: Vector3, r: float) -> void:
	Equipment.dumbbell(n, p, r)

# --- Shops -------------------------------------------------------------------

static func _butcher(n: Node3D, hw: float, hd: float, back: float, tone: Color) -> void:
	for i in int(hw * 2.0):
		for k in int(hd * 2.0):
			if (i + k) % 2 == 0:
				Kit.box(n, Vector3(0.98, 0.004, 0.98), Vector3(-hw + 0.6 + i, 0.034, -hd + 0.6 + k), Kit.mat(Color("e9e6de"), 0.3))
	Kit.box(n, Vector3(hw * 1.85, 1.5, 0.03), Vector3(0, 0.9, -hd + 0.16), Kit.mat(Color("eef1ee"), 0.25))
	# A cold counter with glass.
	Joinery.stamp(n, "open meat counter %s" % tone, Vector3(0, 0.03, back), 0.0, func(q: Node3D) -> void: Equipment.meat_counter(q, tone))
	var glass := Kit.box(n, Vector3(5.0, 0.45, 0.02), Vector3(0, 1.05, back + 0.38), n.get_parent().Fittings.glass(), true)
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Sides of lamb on a steel rail.
	Kit.limb(n, Vector3(-hw + 0.4, 2.55, -hd + 0.75), Vector3(hw - 0.4, 2.55, -hd + 0.75), 0.025, 0.025, Kit.mat(STEEL, 0.25), 8)
	for i in 6:
		var x := -hw * 0.78 + i * hw * 0.31
		Joinery.stamp(n, "lamb", Vector3(x, 2.55, -hd + 0.75), 0.3 * (i % 3 - 1), Equipment.carcass)
	Joinery.stamp(n, "butcher's block", Vector3(hw - 1.0, 0.03, back + 0.2), 0.0, Equipment.block)

static func _barber(w: Node3D, n: Node3D, info: Dictionary, hw: float, hd: float, back: float, tone: Color) -> void:
	_counter(n, back, 1.8, tone)
	for s: float in [-1.0, 1.0]:
		var p := Vector3(s * (hw - 1.35), 0, 0.2)
		Joinery.stamp(n, "barber station", Vector3(s * (hw - 0.36), 0.03, p.z), -s * PI / 2.0, func(q: Node3D) -> void: Joinery.barber_station(q))
		Joinery.stamp(n, "barber chair", p + Vector3(0, 0.02, 0), s * PI / 2.0, func(q: Node3D) -> void: Joinery.barber_chair(q, Color("7c2f3d")))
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
	var rolls := n.get_child_count()
	for y in 3:
		Kit.box(n, Vector3(hw * 1.5, 0.05, 0.4), Vector3(0, 0.7 + y * 0.62, -hd + 0.35), Kit.mat(WOOD))
		for i in int(hw * 1.5 / 0.24):
			var roll := Kit.put(n, Kit.lathe([Vector2(0.1, 0), Vector2(0.1, 0.38), Vector2(0, 0.38)], 12), Kit.mat(dyes[(i * 5 + y * 3) % 8]), Vector3(-hw * 0.75 + 0.14 + i * 0.24, 0.83 + y * 0.62, -hd + 0.17))
			roll.rotation.x = PI / 2
	Fitted.around(n, "cloth rolls", rolls)
	for s: float in [-1.0, 1.0]:  # Robes on rails along the walls, and two dressed figures by the windows.
		for i in maxi(1, int((hd * 2.0 - 4.0) / 1.9)):
			var k := i * 2 + (1 if s > 0.0 else 0)
			piece(n, "clothes_rail", Vector3(s * (hw - 0.55), 0.03, back + 1.6 + i * 1.9), PI / 2.0, [dyes[k % 8], dyes[(k + 3) % 8], dyes[(k + 5) % 8]])
		piece(n, "mannequin", Vector3(s * minf(hw * 0.62, 2.9), 0.03, hd - 0.75), s * 0.25, [dyes[1 if s < 0.0 else 0], dyes[2]])

static func _shoes(n: Node3D, hw: float, hd: float, back: float, tone: Color) -> void:
	_counter(n, back, 2.0, tone)
	for s: float in [-1.0, 1.0]:
		var first := n.get_child_count()
		for y in 4:
			Kit.box(n, Vector3(0.36, 0.03, hd * 1.3), Vector3(s * (hw - 0.3 - (3 - y) * 0.06), 0.35 + y * 0.42, 0.2), Kit.mat(WOOD))
			Kit.box(n, Vector3(0.012, 0.045, hd * 1.3), Vector3(s * (hw - 0.485 - (3 - y) * 0.06), 0.35 + y * 0.42, 0.2), Kit.mat(Color("f1ead2")))
		for z in 5:
			Joinery._wood(n, Vector3(0.5, 1.95, 0.035), Vector3(s * (hw - 0.38), 0.99, 0.2 + (z - 2) * hd * 0.325), WOOD.darkened(0.15))
		Joinery._wood(n, Vector3(0.56, 0.05, hd * 1.3 + 0.08), Vector3(s * (hw - 0.4), 1.98, 0.2), WOOD.darkened(0.05))
		Fitted.around(n, "shoe shelves %s" % s, first)
	var boxes := n.get_child_count()
	for i in 24:
		Kit.box(n, Vector3(0.34, 0.13, 0.22), Vector3(-1.9 + (i % 8) * 0.54, 0.4 + int(i / 8.0) * 0.14 + (i % 2) * 0.004, -hd + 0.4), Kit.mat([tone, Color("c98a2e"), Color("e9e4d6"), Color("33506e")][(i * 3) % 4]))
	Fitted.around(n, "shoe boxes", boxes)
	Joinery.stamp(n, "shoe bench %s" % tone, Vector3(0, 0.03, hd * 0.25), 0.0, func(q: Node3D) -> void:
		for x: float in [-0.6, 0.6]:
			for z: float in [-0.17, 0.17]:
				Joinery.leg(q, Vector3(x, 0, z), 0.32, WOOD, 0.028)
		Joinery._wood(q, Vector3(1.38, 0.06, 0.46), Vector3(0, 0.31, 0), WOOD)
		Joinery.cushion(q, Vector3(1.4, 0.13, 0.5), Vector3(0, 0.39, 0), tone.darkened(0.1), 0.42)
		for i in 5:
			Kit.blob(q, Vector3(-0.52 + i * 0.26, 0.452, 0), Vector3(0.014, 0.008, 0.014), Kit.mat(tone.darkened(0.4)), 8))

static func _flowers(n: Node3D, hw: float, hd: float, back: float, tone: Color) -> void:
	_counter(n, back, 2.0, tone)
	var k := 0
	for s: float in [-1.0, 1.0]:
		var long := hd * 1.35
		Joinery.stamp(n, "open flower steps %s" % snappedf(long, 0.01), Vector3(s * (hw - 0.725), 0.03, 0.3), PI if s > 0.0 else 0.0, func(q: Node3D) -> void: Equipment.flower_steps(q, long))
		for step in 2:
			var x := s * (hw - 0.45 - step * 0.55)
			for i in int(long / 0.46):
				k += 1
				var look := (k * 5) % 6
				Joinery.stamp(n, "flower bucket %d" % look, Vector3(x, 0.65 - step * 0.36, 0.3 - hd * 0.67 + 0.3 + i * 0.46), k * 1.3, func(q: Node3D) -> void: Equipment.bucket(q, look))
	_plant(n, Vector3(-1.4, 0.03, -hd + 0.6))
	_plant(n, Vector3(1.4, 0.03, -hd + 0.6))

# --- Real goods --------------------------------------------------------------

## One light mesh of an item, a surface for each colour.
static func shelf_mesh(id: String) -> Array:
	if baked.has(id):
		return baked[id]
	if Things.has(id) and Things.table()[id].has("kinds"):
		var bare := Things.whole(id, Things.RAW).mesh
		baked[id] = [Things.plain(bare, int(Things.table()[id].get("fine", 420))), bare.get_aabb(), Things.plain(bare, 110)]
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
	if Things.has("ball" if id == "football" else id):
		mesh = Things.light(mesh)
	baked[id] = [mesh, mesh.get_aabb()]
	return baked[id]

## A shelf unit filled with the things that are really for sale, each kind in a row of its own.
static func shelf(n: Node3D, p: Vector3, long: float, yaw: float, ids: Array, first := 0) -> void:
	var s := Joinery.stamp(n, "rack %s" % snappedf(long, 0.01), p, yaw, func(q: Node3D) -> void: Joinery.rack(q, long, WOOD))
	var parts := Joinery.bays(long)
	for y in 4:
		for q in parts:
			row(s, ids[(first + y * parts + q) % ids.size()], Vector3(-long / 2.0 + long * (q + 0.5) / parts, 0.117 + y * 0.52, 0.0), long / parts - 0.12, 0.42, 0.36)

## A row of one item along X, scaled down only when it is too big for the shelf.
static func row(parent: Node3D, id: String, p: Vector3, long: float, high := 0.42, deep := 0.36) -> void:
	var b: Array = shelf_mesh(id)
	var box: AABB = b[1]
	var k := minf(1.0, minf(high / maxf(box.size.y, 0.01), minf(long / maxf(box.size.x, 0.01), deep / maxf(box.size.z, 0.01))))
	var each := maxf(box.size.x * k + 0.05, 0.1)
	var many := clampi(int(long / each), 1, 7)
	var lines := 2 if box.size.z * k < deep * 0.45 else 1
	var mid := box.get_center()
	var places := []
	for i in many * lines:
		var at := Vector3((i % many - (many - 1) / 2.0) * long / many, 0, 0.0 if lines == 1 else (0.09 if i < many else -0.09))
		places.append(Transform3D(Basis().scaled(Vector3.ONE * k), at - Vector3(mid.x, box.position.y, mid.z) * k))
	set_out(parent, id, places, many).position = p

## Many of one thing, drawn as one. Each can be taken, knocked down or broken by itself: see systems/stock.gd. The kinds that it comes in
## stand side by side, `many` to a line; with `look` every single one has a kind of its own, or one alone has that one.
static func set_out(parent: Node3D, id: String, places: Array, many := 1, far := 24.0, look := -1) -> MultiMeshInstance3D:
	var kinds: Array = Things.kinds(id) if Things.has(id) else []
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = kinds.size() > 0
	mm.mesh = shelf_mesh(id)[2 if places.size() > 30 and shelf_mesh(id).size() > 2 else 0]  # In a heap nobody sees the small edges.
	mm.instance_count = places.size()
	var tones := []
	for i in places.size():
		mm.set_instance_transform(i, places[i])
		if kinds.size() > 0:
			var first := (id.length() + places.size()) % kinds.size() if many == 1 else 0
			tones.append(kinds[(first + (i % many) * mini(kinds.size(), many) / many) % kinds.size()] if look < 0 else kinds[(look + (absi(hash(i * 7 + look)) if places.size() > 1 else 0)) % kinds.size()])
			mm.set_instance_custom_data(i, tones[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	var one: AABB = shelf_mesh(id)[1]
	var all: AABB = (places[0] as Transform3D) * one
	for at: Transform3D in places:
		all = all.merge(at * one)
	node.set_meta("stock", {"id": id, "places": places, "tones": tones, "shop": Kit.shop, "box": all})
	node.add_to_group("stock")
	Kit.fade_far(node, far, 5.0)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

## One single thing. `look` picks one of its colours.
static func single(parent: Node3D, id: String, at: Transform3D, far := 24.0, look := -1) -> MultiMeshInstance3D:
	var n := set_out(parent, id, [Transform3D(at.basis, Vector3.ZERO)], 1, far, look)
	n.position = at.origin
	return n

## Puts a loose thing on top of a table, a chest or any other piece, at `at` from its middle.
static func on(piece_: Node3D, id: String, at: Vector2, yaw := 0.0, look := -1) -> MultiMeshInstance3D:
	return single(piece_, id, Transform3D(Basis(Vector3.UP, yaw), Vector3(at.x, top_of(piece_, at), at.y)), 24.0, look)

## How high the piece is at that place: what one would touch from above, not its highest edge.
static func top_of(piece_: Node3D, at := Vector2.ZERO) -> float:
	return maxf(0.0, _touch(piece_, Transform3D(), at))

static func _touch(n: Node3D, t: Transform3D, at: Vector2) -> float:
	var top := -INF
	for c: Node in n.get_children():
		if c is CollisionObject3D or not c is Node3D or c.has_meta("stock"):
			continue
		var here: Transform3D = t * c.transform
		if c is MeshInstance3D and c.mesh:
			var back := here.affine_inverse()
			var hit: Dictionary = Kit.real(c.mesh).generate_triangle_mesh().intersect_ray(back * Vector3(at.x, 4.0, at.y), (back.basis * Vector3.DOWN).normalized())
			if not hit.is_empty():
				top = maxf(top, (here * (hit["position"] as Vector3)).y)
		top = maxf(top, _touch(c, here, at))
	return top

## A picture on the wall: "hills", "sea", "flowers" or "stars". `p` is the middle of it, on the wall itself; it looks along `yaw`.
static func hang(n: Node3D, kind: String, p: Vector3, yaw: float, size := 1.0, look := 0) -> void:
	var id := "painted_" + kind
	var turn := Basis(Vector3.UP, yaw)
	var box: AABB = shelf_mesh(id)[1]
	single(n, id, Transform3D(turn.scaled(Vector3.ONE * size), p + turn * Vector3(0, -box.size.y / 2.0, box.size.z / 2.0 + 0.002) * size), 40.0, look)

## What lies on a desk of an office. `p` is on its top; the person sits at -Z of it.
static func desk_things(n: Node3D, p: Vector3, yaw: float, luck: int) -> void:
	var q := Joinery._node(n, p, yaw)
	for g: Array in [["monitor", 0.0, 0.16, PI], ["keyboard", 0.0, -0.17, PI], ["computer_mouse", -0.30, -0.16, PI], ["telephone", 0.52, 0.16, PI - 0.3], ["papers", 0.46, -0.16, 0.12], ["folder", -0.55, -0.12, -0.1], ["pens", -0.42, 0.22, 0.0], ["mug", 0.32, 0.20, 0.8]] + ([["stapler", 0.27, -0.2, 0.3]] if luck % 2 == 0 else [["desk_lamp", -0.62, 0.24, PI + 0.5]]):
		single(q, g[0], Transform3D(Basis(Vector3.UP, g[3]), Vector3(g[1], 0, g[2])), 24.0, absi(luck))

## Real books in a bookcase of Joinery: they stand close together, with a gap here and there. One drawing for each bay and kind.
static func library(case: Node3D, s: Vector3, luck: int) -> void:
	case.add_to_group("bookcase")  # One can read here: books.gd.
	case.set_meta("books", s)
	var rng := RandomNumberGenerator.new()
	rng.seed = luck
	var bays := Joinery.bays(s.x)
	var wide := s.x / bays
	for b in bays:
		var places := {"novel": [], "thick_book": []}
		for k in 5:
			var x := -s.x / 2.0 + b * wide + 0.035
			while true:
				var id := "thick_book" if rng.randf() < 0.32 else "novel"
				var box: AABB = shelf_mesh(id)[1]
				var size := rng.randf_range(0.9, 1.06)
				if x + box.size.x * size > -s.x / 2.0 + (b + 1) * wide - 0.035:
					break
				if rng.randf() < 0.05:
					x += rng.randf_range(0.03, 0.12)
					continue
				places[id].append(Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3(x + box.size.x * size / 2.0, (0.1005 + 0.398 * k) * s.y / 2.15, s.z / 2.0 - 0.055 - box.size.z * size / 2.0)))
				x += box.size.x * size + 0.0015
		for id: String in places:
			if places[id].size() > 0:
				set_out(case, id, places[id], 1, 24.0, luck + b)

const DRINKS := ["cola", "soda", "juice", "water_bottle", "milk"]

## A tall fridge with bottles and cans behind a pane that can be broken. `n` stands in the world, `p` is on the floor.
static func drinks_fridge(w: Node3D, n: Node3D, p: Vector3, yaw: float, ids: Array, tone: Color, owner_id: String) -> Node3D:
	var f := piece(n, "drinks_fridge", p, yaw, [tone, Color("f4f3ee")])
	for k in 5:
		row(f, ids[k % ids.size()], Vector3(0, 0.290 + k * 0.285, -0.03), 0.60, 0.24, 0.40)
	var here := Transform3D(Basis(Vector3.UP, yaw), p) * Transform3D(Basis(), Vector3(0, 0.985, 0.335))
	w.pane(here if n == w else n.transform * here, Vector3(0.60, 1.36, 0.012), owner_id)
	return f

## A tray or basket full of one thing, in layers.
static func heap(parent: Node3D, id: String, area: Vector2, far := 24.0) -> MultiMeshInstance3D:
	var box: AABB = shelf_mesh(id)[1]
	var many := Vector2i(maxi(1, int(area.x / (box.size.x + 0.006))), maxi(1, int(area.y / (box.size.z + 0.006))))
	var places := []
	for y in clampi(ceili(0.15 / box.size.y), 1, 3):
		var less := Vector2i(y % 2 if many.x > 2 else 0, y % 2 if many.y > 2 else 0)
		for x in many.x - less.x:
			for z in many.y - less.y:
				var off := Vector2(x - (many.x - 1 - less.x) * 0.5, z - (many.y - 1 - less.y) * 0.5) * area / Vector2(many)
				var turn := Basis(Vector3.UP, (hash(x * 31 + z * 7 + y) % 100) * 0.0012 - 0.06)
				places.append(Transform3D(turn, Vector3(off.x, y * box.size.y * 0.86, off.y) - turn * Vector3(box.get_center().x, box.position.y, box.get_center().z)))
	return set_out(parent, id, places, 1, far)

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
