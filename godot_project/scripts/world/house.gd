extends RefCounted
## A home you can walk into: a living room in front, a kitchen and a bedroom behind it.
## `side` is the side of the door, as in rooms.gd. The people and the rules of visiting are in systems/homes.gd.
## `info`: {id, family, who (type), color, roof (gable color or ""), floors}

const Kit := preload("res://scripts/world/kit.gd")
const Joinery := preload("res://scripts/world/joinery.gd")
const Rooms := preload("res://scripts/world/rooms.gd")
const Interiors := preload("res://scripts/world/interiors.gd")
const H := 2.9

static func build(w: Node3D, c: Vector3, wide: float, deep: float, side: int, info: Dictionary) -> void:
	var yaw := side * PI / 2.0
	var turn := Basis(Vector3.UP, yaw)
	var size := Vector2(wide, deep) if side % 2 == 0 else Vector2(deep, wide)
	var at := func(x: float, y: float, z: float) -> Vector3: return c + turn * Vector3(x, y, z)
	var tone := Color(info["color"])
	var paint := Kit.mat(tone)
	var inner := Kit.mat(Color("efe7d8"))
	var hw := wide / 2.0
	var hd := deep / 2.0
	var i: int = absi(hash(str(info["id"])))
	var n := Node3D.new()
	n.position = c
	n.rotation.y = yaw
	w.add_child(n)
	# Outer walls: the door left of the middle and a window beside it.
	var dx := -hw * 0.45
	w._wall(at.call(-hw, 0, hd), at.call(hw, 0, hd), H, paint, [Vector2(hw + dx - 0.6, 1.2), Vector2(hw + hw * 0.4 - 0.8, 1.6)], 0.25, 2.2)
	Kit.box(n, Vector3(1.6, 0.9, 0.25), Vector3(hw * 0.4, 0.45, hd), paint, true)
	w.pane(Transform3D(Basis(Vector3.UP, yaw), at.call(hw * 0.4, 1.55, hd)), Vector3(1.6, 1.3, 0.04), str(info["id"]))
	w._wall(at.call(-hw, 0, -hd), at.call(hw, 0, -hd), H, paint)
	for x: float in [-hw, hw]:
		w._wall(at.call(x, 0, -hd), at.call(x, 0, hd), H, paint)
	w.clad.append([at.call(-hw - 0.125, 0, -hd - 0.125), at.call(hw + 0.125, 0, -hd - 0.125), turn * Vector3(0, 0, -1), H, tone])
	for s: float in [-1.0, 1.0]:
		w.clad.append([at.call(s * (hw + 0.125), 0, -hd - 0.125), at.call(s * (hw + 0.125), 0, hd + 0.125), turn * Vector3(s, 0, 0), H, tone])
	# Inside: a wall across with two openings, and one between kitchen and bedroom.
	var mid := -deep * 0.08
	w._wall(at.call(-hw, 0, mid), at.call(hw, 0, mid), H, inner, [Vector2(hw * 0.35, 1.1), Vector2(hw * 1.45, 1.0)], 0.14, 2.15)
	w._wall(at.call(0.1, 0, -hd), at.call(0.1, 0, mid), H, inner, [], 0.14)
	Joinery.ground(w, size, c, Color("b08d66"))
	Kit.box(n, Vector3(wide + 0.1, 0.12, deep + 0.1), Vector3(0, H + 0.06, 0), inner, true)
	var top := H + 0.12
	var floors: float = info.get("floors", 1.0)
	if floors > 0.0:
		if str(info.get("roof", "")) != "":
			w._block(c + Vector3(0, top, 0), Vector3(size.x, floors * 2.8, size.y), tone)
		else:
			w._mass(c + Vector3(0, top, 0), Vector3(size.x, floors * 2.8, size.y), tone, "house" if floors < 3.0 else "mid")
		top += floors * 2.8
	if str(info.get("roof", "")) != "":
		Kit.put(n, Kit.extrude(PackedVector2Array([Vector2(-hw - 0.5, 0), Vector2(0, 2.8), Vector2(hw + 0.5, 0)]), deep + 0.8), Kit.mat(Color(info["roof"])), Vector3(0, top, 0))
		Kit.box(n, Vector3(2.0, 0.12, 1.3), Vector3(dx, 2.5, hd + 0.6), Kit.mat(Color(info["roof"])))
	elif floors <= 0.0:
		for s: float in [-1.0, 1.0]:
			Kit.box(n, Vector3(wide + 0.2, 0.4, 0.2), Vector3(0, top + 0.2, s * hd), Kit.mat(tone.darkened(0.1)))
			Kit.box(n, Vector3(0.2, 0.4, deep), Vector3(s * hw, top + 0.2, 0), Kit.mat(tone.darkened(0.1)))
	var id: String = info["id"]
	w.Fittings.door(w, id, at.call(dx, 0, hd), 1.2, 2.2, 1, Kit.mat(Color(["6f4d34", "1f7a78", "7c2f3d", "3f6f8c"][i % 4])), false, false, yaw)
	var f := Node3D.new()  # Everything that stands in the rooms.
	f.transform = n.transform
	f.set_meta("inside", true)
	w.add_child(f)
	Joinery.stamp(f, "house %s %s %d" % [hw, hd, i % 12], Vector3.ZERO, 0.0, func(q: Node3D) -> void: Joinery.shell(q, hw, hd, H, tone, Vector2(dx, 1.2), i))
	Kit.shop = "home:" + id  # Whose the loose things are, see stock.gd.
	_living(w, f, hw, hd, mid, i, at, yaw)
	_kitchen(f, hw, hd, mid, i)
	_bedroom(f, hw, hd, mid, i)
	Kit.shop = ""
	var l := OmniLight3D.new()
	l.position = at.call(0, 2.5, hd * 0.35)
	l.light_color = Color("ffe6c4")
	l.light_energy = 1.3
	l.omni_range = maxf(wide, deep) * 0.8 + 1.0
	l.distance_fade_enabled = true
	l.distance_fade_begin = 20.0
	l.distance_fade_length = 6.0
	w.add_child(l)
	w.rooms.append(Rect2(c.x - size.x / 2.0, c.z - size.y / 2.0, size.x, size.y))
	var host: Vector3 = at.call(hw * 0.12, 0.03, hd * 0.42)
	w.homes[id] = {"id": id, "family": info["family"], "type": info["who"], "door": at.call(dx, 0, hd + 1.0), "in": at.call(dx, 0.03, hd - 1.1), "host": host, "chest": at.call(hw - 0.75, 0, -hd + 1.5), "rect": w.rooms[-1], "guest": at.call(-hw + 0.75, 0.03, hd * 0.1)}
	var face: Vector3 = at.call(dx, 0, hd) - host
	w.keepers.append({"id": id, "type": info["who"], "pos": [host.x, 0.03, host.z], "yaw": rad_to_deg(atan2(face.x, face.z)), "from": 0, "to": 24, "near": 30.0, "title": "of the %s family" % info["family"]})

static func _living(w: Node3D, n: Node3D, hw: float, hd: float, mid: float, i: int, at: Callable, yaw: float) -> void:
	var cloth: Color = [Color("7c2f3d"), Color("3f6f8c"), Color("6f7a3c"), Color("b5733a")][i % 4]
	var wood: Color = [Color("7a5638"), Color("a57a52"), Color("5f3f2a")][i % 3]
	var z := (hd + mid) / 2.0
	var rug := Vector2((hd - mid) * 0.62, hw * 1.1)
	Joinery.stamp(n, "rug %s %d" % [rug, i % 4], Vector3(-0.1, 0.036, z), PI / 2.0, func(q: Node3D) -> void: Joinery.rug(q, rug, cloth, [Color("33506e"), Color("8c3b3b"), Color("b5863a"), Color("2f5d57")][i % 4]))
	Joinery.stamp(n, "curtains %d" % (i % 4), Vector3(hw * 0.4, 2.36, hd - 0.13), PI, func(q: Node3D) -> void: Joinery.curtains(q, 1.6, 1.62, cloth.lerp(Color("e9dcc6"), 0.35)))
	var lamp: String = ["lantern", "shade", "crown"][i / 3 % 3]
	Joinery.stamp(n, "house lamp %s" % lamp, Vector3(0, H, z), 0.0, func(q: Node3D) -> void: Joinery.pendant(q, 0.2, lamp))
	# A long seat along the right wall and one by the partition, as in many homes here.
	for s: Array in [[Vector3(hw - 0.55, 0, z - 0.1), -PI / 2.0, 2.0], [Vector3(-hw + 0.95, 0, mid + 0.6), 0.0, 1.35]]:
		var long: float = s[2]
		var q := Joinery.stamp(n, "house sofa %s %d" % [long, i % 4], (s[0] as Vector3) + Vector3(0, 0.03, 0), s[1], func(d: Node3D) -> void: Joinery.sofa(d, Vector3(long, 0.82, 0.8), cloth, 2 if long < 1.6 else 3))
		for e: float in [-0.5, 0.5]:
			Interiors.single(q, "cushion", Transform3D(Interiors.LEAN, Vector3(e * (long - 0.75), 0.60, -0.04)), 24.0, i + (1 if e < 0.0 else 0))
			var p: Vector3 = s[0] + Basis(Vector3.UP, s[1]) * Vector3(e * long * 0.5, 0, 0.08)
			w.seats.append({"pos": at.call(p.x, 0.03, p.z), "yaw": yaw + s[1], "high": 0.45})
	var low := Joinery.stamp(n, "low table %s" % wood, Vector3(hw * 0.36, 0.03, z - 0.1), 0.0, func(q: Node3D) -> void: Joinery.make(q, "tableCoffee", Vector3(0.6, 0.375, 1.0), {"wood": wood.to_html(false)}))
	Interiors.on(low, "flower_vase" if i % 2 == 0 else "fruit_bowl", Vector2(0, 0.08), 0.0, i)
	Interiors.on(low, "teapot", Vector2(0.06, -0.22), 0.6, i)
	Interiors.on(low, "mint_tea", Vector2(0.18, -0.36), 0.0)
	# Books, a picture and a plant.
	Rooms._shelves(n, Vector3(0.1, 0, mid + 0.32), 1.1, 0.0, true)
	Interiors.hang(n, ["hills", "sea", "flowers", "stars"][i / 2 % 4], Vector3(-hw + 0.125, 1.75, z), PI / 2.0, 1.0, i)
	Joinery.pot_plant(Joinery._node(n, Vector3(hw - 0.4, 0.03, hd - 0.4)), 1.05, 0.18)

static func _kitchen(n: Node3D, hw: float, hd: float, mid: float, i: int) -> void:
	var long := hw - 0.5
	var tone: Color = [Color("7f9a86"), Color("d9cfbd"), Color("8a6748"), Color("5f7d8c")][int(hw * 10.0 + hd * 7.0) % 4]
	var q := Joinery.stamp(n, "kitchen %s %s" % [snappedf(long, 0.01), tone], Vector3(-hw / 2.0, 0.03, -hd + 0.445), 0.0, func(d: Node3D) -> void: Joinery.kitchen(d, Vector3(long, 0.9, 0.62), tone, ["drawers", "sink", "stove", "cupboard"] if long > 2.6 else ["sink", "stove", "cupboard"]))
	var parts := 4 if long > 2.6 else 3
	var each := long / parts
	var left := -hw / 2.0 - long / 2.0
	var back := -hd + 0.445
	Interiors.single(n, "pots", Transform3D(Basis(), Vector3(left + each * (parts - 1.5) - 0.12, 0.966, back - 0.09)), 24.0, i)
	Interiors.single(n, "microwave", Transform3D(Basis(), Vector3(left + each * (parts - 0.5), 0.93, back - 0.06)), 24.0, i)
	if parts == 4:
		for k in 3:
			Interiors.single(n, "kitchen_jar", Transform3D(Basis(Vector3.UP, k * 0.2), Vector3(left + 0.12 + k * 0.125, 0.93, back - 0.2)), 24.0, k + i)
		Interiors.single(n, "kettle", Transform3D(Basis(Vector3.UP, 0.5), Vector3(left + 0.2, 0.93, back + 0.1)), 24.0, i)
	var f := Joinery.stamp(n, "house fridge", Vector3(-0.35, 0.03, mid - 0.45), PI, func(d: Node3D) -> void: Joinery.fridge(d, Vector3(0.62, 1.8, 0.62)))

static func _bedroom(n: Node3D, hw: float, hd: float, mid: float, i: int) -> void:
	var wood: Color = [Color("7a5638"), Color("a57a52"), Color("5f3f2a")][i % 3]
	var cloth: Color = [Color("6f8aa3"), Color("a86f6a"), Color("7f9a6a")][i % 3]
	var b := Joinery.stamp(n, "double bed %d" % (i % 3), Vector3(1.05, 0.03, -hd + 1.2), 0.0, func(q: Node3D) -> void: Joinery.bed(q, Vector3(1.4, 1.05, 2.0), wood, cloth, 2))
	var c := Joinery.stamp(n, "chest %d" % (i % 3), Vector3(hw - 0.4, 0.03, -hd + 0.8), -PI / 2.0, func(q: Node3D) -> void: Joinery.Indoor.model(q, "drawers", [wood]))
	Interiors.on(c, "table_lamp", Vector2(-0.3, -0.02), 0.0, i)
	Interiors.on(c, "alarm_clock", Vector2(0.02, 0.08), 0.2, i)
	Interiors.on(c, "book", Vector2(0.28, 0.02), 0.3, i)
	if mid + hd > 3.5 and hw > 3.0:
		var r := Joinery.stamp(n, "wardrobe %d" % (i % 3), Vector3(hw - 0.44, 0.03, -hd + 2.6), -PI / 2.0, func(q: Node3D) -> void: Joinery.Indoor.model(q, "wardrobe", [wood]))
