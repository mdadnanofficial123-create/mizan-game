extends RefCounted
## Roads, pavements, kerbs, street lamps, signs, parked cars and the outer road.

const Kit := preload("res://scripts/world/kit.gd")
const Car := preload("res://scripts/world/car.gd")

const ASPHALT := Color("55585d")
const PAVING := Color("b3aea3")
const PAINT := Color("e4e2da")
const KERB := Color("c8c5bc")
const METAL := Color("3b4046")
const OUTER := 39.5  # Centre of the outer road, measured from the middle of the map.

static func build(w: Node3D) -> void:
	w._flat(Vector2(240, 240), Vector3.ZERO, PAVING, 0.0, Kit.ground_mat(PAVING, 0.6))
	var tar := Kit.ground_mat(ASPHALT)
	w._flat(Vector2(180, 7), Vector3.ZERO, ASPHALT, 0.012, tar)
	w._flat(Vector2(7, 180), Vector3.ZERO, ASPHALT, 0.016, tar)
	for s: float in [-1.0, 1.0]:
		w._flat(Vector2(OUTER * 2 + 7, 7), Vector3(0, 0, s * OUTER), ASPHALT, 0.02, tar)
		w._flat(Vector2(7, OUTER * 2 + 7), Vector3(s * OUTER, 0, 0), ASPHALT, 0.024, tar)
	_paint(w)
	_kerbs(w)
	for x: float in [-27.0, -12.0, 10.0, 24.0]:
		_lamp(w, Vector3(x, 0, -4.3), Vector3(0, 0, 1.2))
	for z: float in [-28.0, -14.0, 13.0, 27.0]:
		_lamp(w, Vector3(4.3, 0, z), Vector3(-1.2, 0, 0))
	for i in range(-2, 3):
		for s: float in [-1.0, 1.0]:
			_lamp(w, Vector3(i * 17.0 + 8.0, 0, s * (OUTER + 4.2)), Vector3(0, 0, -s * 1.2), false)
			_lamp(w, Vector3(s * (OUTER + 4.2), 0, i * 17.0 + 8.0), Vector3(-s * 1.2, 0, 0), false)
	for p: Array in [["car", Vector3(-20, 0, 2.4), PI / 2, "c9ccd0"], ["car", Vector3(-27, 0, 2.4), PI / 2, "7a2f34"], ["van", Vector3(18, 0, -2.4), -PI / 2, "e9e6de"],
		["car", Vector3(-2.4, 0, 22), 0.0, "33506e"], ["car", Vector3(2.4, 0, -24), PI, "6f7a5c"], ["car", Vector3(-2.4, 0, 28), 0.0, "e9e6de"]]:
		var car := Car.build(p[0], Color(p[3]))
		car.position = p[1]
		car.rotation.y = p[2]
		w.add_child(car)
		Kit.block(car, Vector3(1.8, 1.5, 4.2), Vector3(0, 0.75, 0))
	_signs(w)
	_bus_stop(w, Vector3(-30.5, 0, -6.2))

static func _paint(w: Node3D) -> void:
	for i in range(-11, 12):
		if absi(i) > 2:
			w._flat(Vector2(1.5, 0.14), Vector3(i * 3.0, 0, 0), PAINT, 0.03)
			w._flat(Vector2(0.14, 1.5), Vector3(0, 0, i * 3.0), PAINT, 0.03)
	for i in range(-12, 13):
		for s: float in [-1.0, 1.0]:
			w._flat(Vector2(1.5, 0.14), Vector3(i * 3.0, 0, s * OUTER), PAINT, 0.034)
			w._flat(Vector2(0.14, 1.5), Vector3(s * OUTER, 0, i * 3.0), PAINT, 0.034)
	for s: float in [-1.0, 1.0]:
		for i in 6:
			var k := -2.75 + i * 1.1
			w._flat(Vector2(1.6, 0.55), Vector3(s * 4.8, 0, k), PAINT, 0.032)
			w._flat(Vector2(0.55, 1.6), Vector3(k, 0, s * 4.8), PAINT, 0.032)
	for p: Vector3 in [Vector3(-9, 0, 1.2), Vector3(1.0, 0, -10), Vector3(16, 0, 1.4), Vector3(-1.1, 0, 15)]:
		Kit.put(w, Kit.lathe([Vector2(0.36, 0), Vector2(0.36, 0.012), Vector2(0, 0.012)], 18), Kit.mat(Color("3a3d41"), 0.6), p + Vector3(0, 0.017, 0))

## Low kerbs along the roads. They have no collision, so nobody trips on them.
static func _kerbs(w: Node3D) -> void:
	var m := Kit.mat(KERB)
	for s: float in [-1.0, 1.0]:
		for t: float in [-1.0, 1.0]:
			var length := OUTER - 3.5 - 5.8
			var middle := 5.8 + length / 2.0
			Kit.box(w, Vector3(length, 0.08, 0.18), Vector3(t * middle, 0.04, s * 3.55), m)
			Kit.box(w, Vector3(0.18, 0.08, length), Vector3(s * 3.55, 0.04, t * middle), m)
		Kit.box(w, Vector3(OUTER * 2 + 7.4, 0.08, 0.18), Vector3(0, 0.04, s * (OUTER + 3.6)), m)
		Kit.box(w, Vector3(0.18, 0.08, OUTER * 2 + 7.4), Vector3(s * (OUTER + 3.6), 0.04, 0), m)
		# A rail between the pavement and the outer road.
		for y: float in [0.45, 0.85]:
			Kit.box(w, Vector3(70.4, 0.06, 0.06), Vector3(0, y, s * 35.2), Kit.mat(METAL, 0.5))
			Kit.box(w, Vector3(0.06, 0.06, 70.4), Vector3(s * 35.2, y, 0), Kit.mat(METAL, 0.5))
		for i in 25:
			var k := -35.2 + i * 70.4 / 24.0
			Kit.box(w, Vector3(0.07, 0.9, 0.07), Vector3(k, 0.45, s * 35.2), Kit.mat(METAL, 0.5))
			Kit.box(w, Vector3(0.07, 0.9, 0.07), Vector3(s * 35.2, 0.45, k), Kit.mat(METAL, 0.5))

static func _lamp(w: Node3D, pos: Vector3, over: Vector3, shines := true) -> void:
	var metal := Kit.mat(METAL, 0.5)
	Kit.limb(w, pos, pos + Vector3(0, 0.7, 0), 0.12, 0.1, metal, 8)
	Kit.limb(w, pos, pos + Vector3(0, 5.0, 0), 0.08, 0.05, metal, 8)
	Kit.limb(w, pos + Vector3(0, 5.0, 0), pos + over + Vector3(0, 5.15, 0), 0.05, 0.04, metal, 6)
	Kit.box(w, Vector3(0.5, 0.1, 0.5), pos + over + Vector3(0, 5.16, 0), metal)
	Kit.box(w, Vector3(0.42, 0.04, 0.42), pos + over + Vector3(0, 5.1, 0), Kit.night_mat("street_lamp", Color("e6e2d6"), Color("ffdca4"), 2.5))
	if shines:
		Kit.block(w, Vector3(0.25, 3, 0.25), pos + Vector3(0, 1.5, 0))
		w._lamp(pos + over + Vector3(0, 4.7, 0), 2.4, 12.0)

static func _signs(w: Node3D) -> void:
	var metal := Kit.mat(METAL, 0.5)
	# Crossing signs, one for each approach.
	for p: Array in [[Vector3(6.6, 0, 4.2), -PI / 2], [Vector3(-6.6, 0, -4.2), PI / 2], [Vector3(4.2, 0, -6.6), PI], [Vector3(-4.2, 0, 6.6), 0.0]]:
		Kit.limb(w, p[0], p[0] + Vector3(0, 2.6, 0), 0.035, 0.035, metal, 6)
		var plate := Node3D.new()
		plate.position = p[0] + Vector3(0, 2.4, 0)
		plate.rotation.y = p[1]
		w.add_child(plate)
		Kit.box(plate, Vector3(0.55, 0.55, 0.03), Vector3.ZERO, Kit.mat(Color("2a62a8"), 0.5))
		var tri := Kit.put(plate, Kit.extrude(PackedVector2Array([Vector2(-0.2, -0.16), Vector2(0.2, -0.16), Vector2(0, 0.19)]), 0.036), Kit.mat(PAINT))
		tri.position.z = 0.002
	# Street names, on the corner by the masjid.
	var c := Vector3(5.0, 0, -5.0)
	Kit.limb(w, c, c + Vector3(0, 3.0, 0), 0.04, 0.04, metal, 6)
	Kit.block(w, Vector3(0.15, 3, 0.15), c + Vector3(0, 1.5, 0))
	for n: Array in [["Noor Street", 2.85, 0.0], ["School Road", 2.55, PI / 2]]:
		var plate := Node3D.new()
		plate.position = c + Vector3(0, n[1], 0)
		plate.rotation.y = n[2]
		w.add_child(plate)
		Kit.box(plate, Vector3(1.3, 0.26, 0.04), Vector3(0.6, 0, 0), Kit.mat(Color("1f6b52"), 0.5))
		for back in 2:
			var l := Label3D.new()
			l.text = n[0]
			l.font_size = 40
			l.pixel_size = 0.004
			l.position = Vector3(0.6, 0, 0.025 if back == 0 else -0.025)
			l.rotation.y = back * PI
			plate.add_child(l)

static func _bus_stop(w: Node3D, c: Vector3) -> void:
	var metal := Kit.mat(METAL, 0.5)
	for x: float in [-1.6, 1.6]:
		Kit.limb(w, c + Vector3(x, 0, -0.6), c + Vector3(x, 2.4, -0.6), 0.05, 0.05, metal, 6)
		Kit.box(w, Vector3(0.05, 1.7, 1.0), c + Vector3(x, 1.2, -0.1), w.Fittings.glass(), true)
	Kit.box(w, Vector3(3.2, 1.7, 0.05), c + Vector3(0, 1.2, -0.6), w.Fittings.glass(), true)
	Kit.box(w, Vector3(3.6, 0.1, 1.7), c + Vector3(0, 2.45, 0), metal)
	Kit.box(w, Vector3(2.4, 0.08, 0.4), c + Vector3(0, 0.48, -0.3), Kit.mat(Color("8a6748")), true)
	for x: float in [-0.9, 0.9]:
		Kit.box(w, Vector3(0.08, 0.45, 0.3), c + Vector3(x, 0.23, -0.3), metal)
	Kit.limb(w, c + Vector3(2.4, 0, 0.6), c + Vector3(2.4, 2.8, 0.6), 0.04, 0.04, metal, 6)
	Kit.box(w, Vector3(0.05, 0.5, 0.5), c + Vector3(2.4, 2.6, 0.6), Kit.mat(Color("2f7d6b"), 0.5))
