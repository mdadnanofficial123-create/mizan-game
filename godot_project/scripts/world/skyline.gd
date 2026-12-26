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
			var real: bool = w.wide and p.z < -224.0  # The island itself stands there. The dice are thrown all the same, so that the rest stays as it was.
			var size := Vector3(w.rng.randf_range(10, 15), ring.z * w.rng.randf_range(0.75, 1.7), w.rng.randf_range(10, 15))
			var tone: Color = tones[w.rng.randi() % tones.size()]
			if not real:
				w._mass(p, size, tone, "far", false)
	for p: Vector3 in ([Vector3(258, 64, 10)] if w.wide else [Vector3(-60, 42, -124), Vector3(72, 48, -122), Vector3(128, 44, 10)]):
		Kit.limb(w, Vector3(p.x, 0, p.z), p, 0.6, 0.12, Kit.mat(Color("8d9499"), 0.5), 6)
		Kit.blob(w, p, Vector3.ONE * 0.5, Kit.night_mat("mast", Color("8a2a24"), Color("ff3a2a"), 3.0), 8)

static func building(w: Node3D, c: Vector3, size: Vector3, color: Color, kind := "") -> void:
	if kind == "":
		kind = "tower" if size.y > 19.0 else ("mid" if size.y > 7.5 else "low")
	w._mass(c, size, color, kind)

## Parapet, stair hut, water tank and air conditioners.
static func roof(w: Node3D, c: Vector3, size: Vector3) -> void:
	var wall := Kit.mat(Color("bdb7ab"))
	for s: float in [-1.0, 1.0]:
		Kit.box(w, Vector3(size.x + 0.2, 0.6, 0.2), c + Vector3(0, 0.3, s * size.z / 2.0), wall)
		Kit.box(w, Vector3(0.2, 0.6, size.z), c + Vector3(s * size.x / 2.0, 0.3, 0), wall)
	var x := size.x * 0.25
	var z := size.z * 0.2
	var tone := Color("bdb7ab")
	w.Facade.on_roof(w, "roof_hut", c + Vector3(-x, 0, -z), 0.0, tone, Vector3(2.1, 2.4, 2.1))
	w.Facade.on_roof(w, "roof_tank", c + Vector3(x, 0, -z), 0.0, tone, Vector3(1.4, 2.0, 1.4))
	w.Facade.on_roof(w, "roof_cooler", c + Vector3(x * 0.2, 0, z), 0.0, tone, Vector3(1.6, 1.1, 0.8))
	w.Facade.roof_things(w, c, size)

## `yaw` turns the open side (+Z) of the balcony.
static func balcony(w: Node3D, c: Vector3, yaw: float, plant: bool) -> void:
	# Modelled in Blender. `c` is the middle of the floor plate, 1.3 m deep.
	var turn := Basis(Vector3.UP, yaw)
	w.porches.append(["lived" if plant else "balcony", Transform3D(turn.scaled_local(Vector3(1.28, 1.0, 1.35)), c + turn * Vector3(0, 0.1, -0.66)), Color("d9d3c7")])
