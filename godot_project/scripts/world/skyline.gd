extends RefCounted
## Buildings around the home blocks, near ones with roofs and balconies, and the far city beyond the last road.

const Kit := preload("res://scripts/world/kit.gd")

static func build(w: Node3D) -> void:
	for b: Array in [[Vector3(-29.3, 0, -14.5), Vector3(8, 9.5, 11), "cdb8a4"], [Vector3(-24, 0, -29), Vector3(19, 13, 9), "d2cdc3"], [Vector3(-10, 0, -29), Vector3(7.4, 10, 9), "b8c0c2"],
		[Vector3(18, 0, -29.2), Vector3(22, 12, 8), "cdbfaa"], [Vector3(28.2, 0, 18), Vector3(11, 13, 12), "c2c7c9"], [Vector3(13, 0, 25.5), Vector3(14, 10, 12), "d2c0ab"]]:
		building(w, b[0], b[1], Color(b[2]))
	roof(w, Vector3(-16, 12.6, -14.5), Vector3(18.3, 0, 11.3))
	roof(w, Vector3(13, 9.8, 12), Vector3(10.2, 0, 9.2))
	for floor_no in 3:
		for x: float in [-21.2, -10.8]:
			balcony(w, Vector3(x, 4.15 + floor_no * 3.1, -8.2), 0.0, floor_no != 1)

## Rows of blocks beyond the walkable city. South of the river only the far bank is built up.
static func far(w: Node3D) -> void:
	var tones := [Color("b4b9bd"), Color("c4bbad"), Color("a4adb4"), Color("cbc4b9"), Color("ab9f91")]
	for ring: Vector3 in ([Vector3(236, 64, 16), Vector3(268, 60, 26), Vector3(305, 56, 38)] if w.wide else [Vector3(104, 34, 12), Vector3(126, 36, 20), Vector3(154, 40, 30)]):
		for i in int(ring.y):
			var a: float = TAU * i / ring.y + w.rng.randf() * 0.05
			var dir := Vector3(cos(a), 0, sin(a))
			var p: Vector3 = dir / maxf(absf(dir.x), absf(dir.z)) * ring.x * w.rng.randf_range(0.99, 1.05)
			if p.z > 94.0 and (p.z < 148.0 or w.wide):
				continue
			var size := Vector3(w.rng.randf_range(10, 15), ring.z * w.rng.randf_range(0.75, 1.7), w.rng.randf_range(10, 15))
			w._block(p, size, tones[w.rng.randi() % tones.size()], false)
			if ring.x < 110.0 or ring.x == 236.0:
				roof(w, p + Vector3(0, size.y, 0), size)
	for p: Vector3 in ([Vector3(-60, 62, -254), Vector3(72, 68, -252), Vector3(258, 64, 10)] if w.wide else [Vector3(-60, 42, -124), Vector3(72, 48, -122), Vector3(128, 44, 10)]):
		Kit.limb(w, Vector3(p.x, 0, p.z), p, 0.6, 0.12, Kit.mat(Color("8d9499"), 0.5), 6)
		Kit.blob(w, p, Vector3.ONE * 0.5, Kit.night_mat("mast", Color("8a2a24"), Color("ff3a2a"), 3.0), 8)

static func building(w: Node3D, c: Vector3, size: Vector3, color: Color) -> void:
	w._block(c, size, color)
	Kit.box(w, Vector3(size.x + 0.12, 0.9, size.z + 0.12), c + Vector3(0, 0.45, 0), Kit.mat(Color("8f8a81")))
	roof(w, c + Vector3(0, size.y, 0), size)

## Parapet, stair hut, water tank and air conditioners.
static func roof(w: Node3D, c: Vector3, size: Vector3) -> void:
	var wall := Kit.mat(Color("bdb7ab"))
	for s: float in [-1.0, 1.0]:
		Kit.box(w, Vector3(size.x + 0.2, 0.6, 0.2), c + Vector3(0, 0.3, s * size.z / 2.0), wall)
		Kit.box(w, Vector3(0.2, 0.6, size.z), c + Vector3(s * size.x / 2.0, 0.3, 0), wall)
	var x := size.x * 0.25
	var z := size.z * 0.2
	Kit.box(w, Vector3(2.2, 2.1, 2.2), c + Vector3(-x, 1.05, -z), wall)
	Kit.put(w, Kit.lathe([Vector2(0.75, 0), Vector2(0.75, 1.3), Vector2(0.3, 1.55), Vector2(0, 1.55)], 12), Kit.mat(Color("e8e8e4"), 0.6), c + Vector3(x, 0.4, -z))
	for i in 3:
		Kit.box(w, Vector3(0.9, 0.7, 0.5), c + Vector3(x * 0.2 + i * 1.3 - 1.3, 0.35, z), Kit.mat(Color("d9dbdb"), 0.6))

## `yaw` turns the open side (+Z) of the balcony.
static func balcony(w: Node3D, c: Vector3, yaw: float, plant: bool) -> void:
	var n := Node3D.new()
	n.position = c
	n.rotation.y = yaw
	w.add_child(n)
	var rail := Kit.mat(Color("3b4046"), 0.5)
	Kit.box(n, Vector3(3.0, 0.14, 1.3), Vector3.ZERO, Kit.mat(Color("cfc9bd")))
	for y: float in [0.45, 0.9]:
		Kit.box(n, Vector3(3.0, 0.05, 0.05), Vector3(0, y, 0.62), rail)
	for i in 7:
		Kit.box(n, Vector3(0.04, 0.9, 0.04), Vector3(-1.48 + i * 0.493, 0.45, 0.62), rail)
	if plant:
		Kit.blob(n, Vector3(1.0, 0.45, 0.3), Vector3(0.3, 0.38, 0.3), Kit.leaf(Color("5d8344")), 8, 0.12)
