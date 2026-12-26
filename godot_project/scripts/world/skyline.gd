extends RefCounted
## The buildings around the neighbourhood, near ones with roofs and balconies, far ones plain.

const Kit := preload("res://scripts/world/kit.gd")

static func build(w: Node3D) -> void:
	for b: Array in [[Vector3(-30.5, 0, -14.5), Vector3(8, 9.5, 11), "cdb8a4"], [Vector3(-24, 0, -29), Vector3(19, 13, 9), "d2cdc3"], [Vector3(-9, 0, -29), Vector3(8, 10, 9), "b8c0c2"],
		[Vector3(18, 0, -30), Vector3(22, 12, 8), "cdbfaa"], [Vector3(28.5, 0, 18), Vector3(11, 13, 12), "c2c7c9"], [Vector3(13, 0, 25.5), Vector3(14, 10, 12), "d2c0ab"]]:
		w._block(b[0], b[1], Color(b[2]))
		_base(w, b[0], b[1])
		_roof(w, b[0] + Vector3(0, b[1].y, 0), b[1])
	_roof(w, Vector3(-16, 12.6, -14.5), Vector3(18.3, 0, 11.3))
	_roof(w, Vector3(13, 9.8, 12), Vector3(10.2, 0, 9.2))
	_balconies(w)
	# Rings of blocks beyond the outer road. The plots at the west and east ends of the main street
	# stay empty: the school (west) and the shopping street (east) open there in phase 5.
	var tones := [Color("b4b9bd"), Color("c4bbad"), Color("a4adb4"), Color("cbc4b9"), Color("ab9f91")]
	for ring: Vector3 in [Vector3(54, 22, 10), Vector3(77, 28, 17), Vector3(103, 34, 26)]:
		for i in int(ring.y):
			var a: float = TAU * i / ring.y + w.rng.randf() * 0.06
			var dir := Vector3(cos(a), 0, sin(a))
			var p: Vector3 = dir / maxf(absf(dir.x), absf(dir.z)) * ring.x * w.rng.randf_range(0.98, 1.08)
			if minf(absf(p.x), absf(p.z)) < 11.0:
				continue
			var size := Vector3(w.rng.randf_range(9, 14), ring.z * w.rng.randf_range(0.75, 1.7), w.rng.randf_range(9, 14))
			w._block(p, size, tones[w.rng.randi() % tones.size()], false)
			if ring.x < 60.0:
				_roof(w, p + Vector3(0, size.y, 0), size)
	# Masts with a red light, on two of the tallest roofs.
	for p: Vector3 in [Vector3(-48, 30, -72), Vector3(62, 34, -70)]:
		Kit.limb(w, Vector3(p.x, 0, p.z), p, 0.5, 0.12, Kit.mat(Color("8d9499"), 0.5), 6)
		Kit.blob(w, p, Vector3.ONE * 0.45, Kit.night_mat("mast", Color("8a2a24"), Color("ff3a2a"), 3.0), 8)

## A darker band at street level.
static func _base(w: Node3D, c: Vector3, size: Vector3) -> void:
	Kit.box(w, Vector3(size.x + 0.12, 0.9, size.z + 0.12), c + Vector3(0, 0.45, 0), Kit.mat(Color("8f8a81")))

## Parapet, stair hut, water tank and air conditioners.
static func _roof(w: Node3D, c: Vector3, size: Vector3) -> void:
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

## Balconies on the front of the home, above the door.
static func _balconies(w: Node3D) -> void:
	for floor_no in 3:
		for x: float in [-21.2, -10.8]:
			var c := Vector3(x, 4.15 + floor_no * 3.1, -8.2)
			Kit.box(w, Vector3(3.0, 0.14, 1.3), c, Kit.mat(Color("cfc9bd")))
			for y: float in [0.45, 0.9]:
				Kit.box(w, Vector3(3.0, 0.05, 0.05), c + Vector3(0, y, 0.62), Kit.mat(Color("3b4046"), 0.5))
			for i in 7:
				Kit.box(w, Vector3(0.04, 0.9, 0.04), c + Vector3(-1.48 + i * 0.493, 0.45, 0.62), Kit.mat(Color("3b4046"), 0.5))
			if floor_no != 1:
				Kit.blob(w, c + Vector3(1.0, 0.45, 0.3), Vector3(0.3, 0.38, 0.3), Kit.mat(Color("5d8344")), 8, 0.12)
