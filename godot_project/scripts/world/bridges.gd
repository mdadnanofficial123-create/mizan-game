extends RefCounted
## Bridges with their detail: covered bridges for people over busy roads, the arched footbridge over the river,
## and the stone sides of the road bridges.

const Kit := preload("res://scripts/world/kit.gd")
const Massing := preload("res://scripts/world/massing.gd")
const HIGH := 5.3
const OVER := [[Vector3(-27.5, 0, 39.5), 1, "Garden Street"], [Vector3(88, 0, -75.0), 0, "City centre"], [Vector3(148, 0, -135.0), 0, "Old Quarter"]]
const FOOT_X := -39.5
const FOOT := Vector2(99.6, 144.4)

static func build(w: Node3D) -> void:
	for o: Array in OVER:
		_over(w, o[0], PI / 2.0 if o[1] == 1 else 0.0, o[2])
		w._map(o[0] + (Vector3(0.1, 0, 0) if o[1] == 1 else Vector3(0, 0, 0.1)), Vector2(2.4, 15.9) if o[1] == 1 else Vector2(15.9, 2.4), Color("d9dbdb"))

# --- Over a road -------------------------------------------------------------

## The deck crosses along X, and the stairs come down along +Z on both pavements. `yaw` turns the whole bridge.
static func _over(w: Node3D, at: Vector3, yaw: float, far: String) -> void:
	var n := Node3D.new()
	n.position = at
	n.rotation.y = yaw
	w.add_child(n)
	var steel := Kit.mat(Color("2f6f7a"), 0.5)
	var grey := Kit.mat(Color("8d9499"), 0.5)
	var stone := Kit.mat(Color("bdb7ab"))
	var dark := Kit.mat(Color("3b4046"), 0.5)
	var yellow := Kit.mat(Color("e0b030"), 0.6)
	var half := 7.95
	# Deck: a slab on two girders, with cross beams below and tiles on top.
	Kit.box(n, Vector3(half * 2.0, 0.16, 2.4), Vector3(0, HIGH - 0.08, 0.1), stone, true).set_meta("skin", 10)
	for z: float in [-1.02, 1.22]:
		Kit.box(n, Vector3(half * 2.0, 0.12, 0.26), Vector3(0, HIGH - 0.10, z), steel)
		Kit.box(n, Vector3(half * 2.0, 0.44, 0.05), Vector3(0, HIGH - 0.34, z), steel)
		Kit.box(n, Vector3(half * 2.0, 0.06, 0.26), Vector3(0, HIGH - 0.58, z), steel)
		for i in 21:
			Kit.box(n, Vector3(0.03, 0.42, 0.2), Vector3(-half + 0.3 + i * 0.767, HIGH - 0.34, z), steel)
	for i in 11:
		Kit.box(n, Vector3(0.1, 0.2, 2.2), Vector3(-7.2 + i * 1.44, HIGH - 0.28, 0.1), steel)
	# Trusses at the sides, and between them bars that no child can climb through.
	for z: float in [-1.02, 1.22]:
		var from := -half
		var to := half
		if z > 0.0:  # Open where the stairs arrive.
			from = -6.0
			to = 6.0
		for y: float in [0.06, 1.12, 2.35]:
			Kit.box(n, Vector3(half * 2.0 if y > 2.0 else to - from, 0.09, 0.09), Vector3(0, HIGH + y, z), steel)
		var bays := 8
		for i in bays + 1:
			var x := -half + 0.06 + i * (half * 2.0 - 0.12) / bays
			if absf(x) <= to + 0.1 or i in [0, bays] or z < 0.0:
				Kit.box(n, Vector3(0.09, 2.35, 0.09), Vector3(x, HIGH + 1.18, z), steel)
			if i < bays and maxf(absf(x), absf(x + 1.98)) <= to + 0.1:
				var a := Vector3(x, HIGH + (0.1 if i % 2 == 0 else 2.3), z)
				Kit.limb(n, a, Vector3(x + 1.96, HIGH + (2.3 if i % 2 == 0 else 0.1), z), 0.032, 0.032, steel, 8)
		var bars := int((to - from) / 0.13)
		for i in bars:
			Kit.box(n, Vector3(0.016, 1.02, 0.016), Vector3(from + 0.13 * (i + 0.5), HIGH + 0.58, z + 0.02), dark)
		Kit.limb(n, Vector3(from, HIGH + 0.92, z - 0.11 * signf(z)), Vector3(to, HIGH + 0.92, z - 0.11 * signf(z)), 0.028, 0.028, grey, 10)
		Kit.block(n, Vector3(to - from, 2.4, 0.12), Vector3(0, HIGH + 1.2, z))
	for s: float in [-1.0, 1.0]:  # The two ends.
		Kit.box(n, Vector3(0.05, 1.06, 2.2), Vector3(s * (half - 0.03), HIGH + 0.58, 0.1), steel)
		Kit.block(n, Vector3(0.12, 2.4, 2.4), Vector3(s * half, HIGH + 1.2, 0.1))
	# A bent roof on bows, with a gutter and lamps under it.
	var arc := PackedVector2Array()
	for i in 13:
		var a := PI * i / 12.0
		arc.append(Vector2(cos(a) * 1.5, sin(a) * 0.55))
	for i in 13:
		var a := PI * (12 - i) / 12.0
		arc.append(Vector2(cos(a) * 1.46, sin(a) * 0.51))
	var roof := Kit.put(n, Kit.extrude(arc, half * 2.0 + 0.6), Kit.mat(Color("b9d3da"), 0.3), Vector3(0, HIGH + 2.4, 0.1))
	roof.rotation.y = PI / 2.0
	roof.set_meta("skin", 0)
	for i in 9:
		var x := -half + 0.06 + i * (half * 2.0 - 0.12) / 8.0
		for k in 8:
			var a := PI * k / 8.0
			var b := PI * (k + 1) / 8.0
			Kit.limb(n, Vector3(x, HIGH + 2.38 + sin(a) * 0.51, 0.1 + cos(a) * 1.42), Vector3(x, HIGH + 2.38 + sin(b) * 0.51, 0.1 + cos(b) * 1.42), 0.03, 0.03, steel, 6)
		if i % 2 == 1:
			Kit.box(n, Vector3(0.9, 0.05, 0.12), Vector3(x + 0.6, HIGH + 2.72, 0.1), Kit.night_mat("bridge_lamp", Color("eeeae0"), Color("ffe9c4"), 2.6))
	for x: float in [-4.5, 4.5]:
		w._lamp(w.to_global(n.transform * Vector3(x, HIGH + 2.3, 0.1)), 1.5, 9.0)
	for z: float in [-1.42, 1.62]:
		Kit.limb(n, Vector3(-half - 0.3, HIGH + 2.4, z), Vector3(half + 0.3, HIGH + 2.4, z), 0.055, 0.055, grey, 8)
	# Flower boxes outside, over the traffic.
	for x: float in [-4.7, 4.7]:  # The road signs hang between them.
		Kit.box(n, Vector3(1.5, 0.24, 0.26), Vector3(x, HIGH + 0.2, -1.22), Kit.mat(Color("9c5a3c")))
		for k in 4:
			load("res://scripts/world/flora.gd").bush(n, Vector3(x - 0.55 + k * 0.37, HIGH + 0.42, -1.24), Vector3(0.24, 0.18, 0.2))
	# Pillars with feet and heads.
	for s: float in [-1.0, 1.0]:
		for q: Vector2 in [Vector2(4.28, 0.1), Vector2(7.45, -0.55)]:
			var foot := Vector3(s * q.x, 0, q.y)
			var r := 0.17
			Kit.put(n, Kit.lathe([Vector2(r * 2.0, 0), Vector2(r * 2.0, 0.32), Vector2(r * 1.7, 0.4), Vector2(r, 0.42), Vector2(r, HIGH - 0.95), Vector2(r * 1.7, HIGH - 0.72), Vector2(r * 1.7, HIGH - 0.6), Vector2(0, HIGH - 0.6)], 20), grey, foot)
			Kit.put(n, Kit.lathe([Vector2(r + 0.004, 0), Vector2(r + 0.004, 0.18)], 20), yellow, foot + Vector3(0, 0.75, 0))
			Kit.put(n, Kit.lathe([Vector2(r + 0.004, 0), Vector2(r + 0.004, 0.18)], 20), yellow, foot + Vector3(0, 1.15, 0))
			Kit.block(n, Vector3(0.4, HIGH, 0.4), foot + Vector3(0, HIGH / 2.0, 0))
	for s: float in [-1.0, 1.0]:
		_stairs(n, s * 7.0, steel, grey, stone, yellow, dark)
	# Signs for the drivers on both sides, and how high a load may be.
	for back in 2:
		var z := -1.36 if back == 0 else 1.40
		var face := PI if back == 0 else 0.0
		for x: float in [-1.9, 1.9]:
			var board := Node3D.new()
			board.position = Vector3(x, HIGH + 0.62, z)
			board.rotation.y = face
			n.add_child(board)
			var stands: Transform3D = n.transform * board.transform
			w.signs.append({"pos": stands.origin, "yaw": stands.basis.get_euler().y, "size": Vector2(3.2, 1.15), "text": "road sign", "both": false})
			Kit.box(board, Vector3(3.3, 1.25, 0.06), Vector3.ZERO, Kit.mat(Color("e9ebe8"), 0.6))
			Kit.box(board, Vector3(3.2, 1.15, 0.07), Vector3.ZERO, Kit.mat(Color("1f6b52"), 0.6)).set_meta("skin", 0)
			var l := Label3D.new()
			l.text = ("%s\n\u2191" % far) if (x > 0.0) == (back == 0) else "Riverside\n\u2192"
			l.font_size = 64
			l.outline_size = 0
			l.pixel_size = 0.0055
			l.position.z = 0.042
			Kit.fade_far(l, 120.0, 20.0)
			board.add_child(l)
		for i in 26:
			Kit.box(n, Vector3(0.22, 0.13, 0.03), Vector3(-3.3 + i * 0.264, HIGH - 0.34, (-1.07 if back == 0 else 1.27)), yellow if i % 2 == 0 else dark)

static func _stairs(n: Node3D, x: float, steel: Material, grey: Material, stone: Material, yellow: Material, dark: Material) -> void:
	const STEPS := 28
	var rise := HIGH / STEPS
	var run := 0.295
	var rest := 1.25  # A landing half way.
	var z := 1.3
	var y := HIGH
	var points := [Vector3(x, HIGH, z)]
	for i in STEPS:
		if i == STEPS / 2:
			Kit.box(n, Vector3(1.75, 0.1, rest), Vector3(x, y - 0.05, z + rest / 2.0), stone, true).set_meta("skin", 10)
			points.append(Vector3(x, y, z))
			z += rest
			points.append(Vector3(x, y, z))
		y -= rise
		Kit.box(n, Vector3(1.75, 0.05, run + 0.03), Vector3(x, y - 0.025, z + run / 2.0), stone).set_meta("skin", 10)
		Kit.box(n, Vector3(1.75, rise, 0.03), Vector3(x, y + rise / 2.0 - 0.03, z + 0.01), steel)
		Kit.box(n, Vector3(1.75, 0.012, 0.05), Vector3(x, y + 0.002, z + run - 0.01), yellow)
		z += run
	points.append(Vector3(x, 0, z))
	for k in points.size() - 1:
		var a: Vector3 = points[k]
		var b: Vector3 = points[k + 1]
		var mid := (a + b) / 2.0
		var long := a.distance_to(b)
		var lean := atan2(a.y - b.y, b.z - a.z)
		if lean > 0.01:  # What the feet stand on: a smooth slope over the steps.
			var body := StaticBody3D.new()
			var cs := CollisionShape3D.new()
			var shape := BoxShape3D.new()
			shape.size = Vector3(1.75, 0.16, long + 0.1)
			cs.shape = shape
			body.position = mid + Vector3(0, -0.06, 0)
			body.rotation.x = lean
			body.set_meta("steps", {"from": a, "way": Vector3.BACK, "run": run, "rise": rise, "count": STEPS / 2})
			body.add_child(cs)
			n.add_child(body)
		for s: float in [-1.0, 1.0]:
			var off := Vector3(s * 0.93, 0, 0)
			var beam := Kit.box(n, Vector3(0.07, 0.36, long + 0.12), mid + off + Vector3(0, -0.12, 0), steel)
			beam.rotation.x = lean
			for high: float in [0.62, 0.98]:
				Kit.limb(n, a + off + Vector3(0, high, 0), b + off + Vector3(0, high, 0), 0.026, 0.026, grey, 10)
			var count := maxi(2, int(long / 0.16))
			for i in count + 1:
				var p := a.lerp(b, float(i) / count) + off
				Kit.box(n, Vector3(0.014 if i % 8 else 0.05, 0.92, 0.014 if i % 8 else 0.05), p + Vector3(0, 0.5, 0), dark if i % 8 else steel)
			var side := StaticBody3D.new()
			var cs := CollisionShape3D.new()
			var shape := BoxShape3D.new()
			shape.size = Vector3(0.08, 1.2, long)
			cs.shape = shape
			side.position = mid + off + Vector3(0, 0.55, 0)
			side.rotation.x = lean
			side.add_child(cs)
			n.add_child(side)
	# Posts under the landing.
	for s: float in [-0.75, 0.75]:
		Kit.limb(n, Vector3(x + s, 0, 1.3 + run * STEPS / 2.0 + rest / 2.0), Vector3(x + s, HIGH / 2.0 - 0.1, 1.3 + run * STEPS / 2.0 + rest / 2.0), 0.08, 0.08, grey, 12)
	Kit.box(n, Vector3(1.9, 0.06, 0.6), Vector3(x, 0.03, z + 0.3), yellow).set_meta("skin", 10)

# --- Over the river ----------------------------------------------------------

static func foot_high(z: float) -> float:
	return 0.04 + 2.4 * sin(PI * clampf((z - FOOT.x) / (FOOT.y - FOOT.x), 0.0, 1.0))

## A bridge for people only: a bent deck of boards, hung from two steel bows.
static func footbridge(w: Node3D) -> void:
	var steel := Kit.mat(Color("e4e6e4"), 0.5)
	var dark := Kit.mat(Color("3b4046"), 0.5)
	var grey := Kit.mat(Color("8d9499"), 0.5)
	var stone := Kit.mat(Color("bdb5a3"))
	var tones := [Kit.mat(Color("8a6748")), Kit.mat(Color("7d5c40")), Kit.mat(Color("936f4f"))]
	var cuts := 22
	var step := (FOOT.y - FOOT.x) / cuts
	for i in cuts:
		var a := Vector3(FOOT_X, foot_high(FOOT.x + i * step), FOOT.x + i * step)
		var b := Vector3(FOOT_X, foot_high(FOOT.x + (i + 1) * step), FOOT.x + (i + 1) * step)
		var mid := (a + b) / 2.0
		var long := a.distance_to(b)
		var lean := atan2(a.y - b.y, b.z - a.z)
		var part := Node3D.new()
		part.position = mid
		part.rotation.x = lean
		w.add_child(part)
		Kit.block(part, Vector3(4.0, 0.3, long + 0.1), Vector3(0, -0.15, 0))
		for k in 5:
			Kit.box(part, Vector3(3.7, 0.06, long / 5.0 - 0.015), Vector3(0, -0.03, (k - 2) * long / 5.0), tones[(i * 5 + k * 2) % 3]).set_meta("skin", 4)
		Kit.box(part, Vector3(3.2, 0.16, 0.14), Vector3(0, -0.2, 0), grey)
		for s: float in [-1.0, 1.0]:
			Kit.box(part, Vector3(0.22, 0.34, long + 0.03), Vector3(s * 1.95, -0.14, 0), steel)
			Kit.block(part, Vector3(0.12, 1.3, long + 0.05), Vector3(s * 1.95, 0.6, 0))
			Kit.box(part, Vector3(0.05, 1.12, 0.09), Vector3(s * 1.95, 0.55, -long / 2.0), dark)
			for k in 6:
				Kit.limb(part, Vector3(s * 1.95, 0.14 + k * 0.15, -long / 2.0), Vector3(s * 1.95, 0.14 + k * 0.15, long / 2.0), 0.007, 0.007, grey, 4)
			Kit.box(part, Vector3(0.13, 0.05, long + 0.03), Vector3(s * 1.95, 1.12, 0), tones[1]).set_meta("skin", 4)
			if i % 2 == 0:
				Kit.box(part, Vector3(0.04, 0.05, 0.5), Vector3(s * 1.9, 1.07, 0), Kit.night_mat("bridge_lamp", Color("eeeae0"), Color("ffe9c4"), 2.6))
	# The bows lean a little outwards, and rods hang from them.
	for s: float in [-1.0, 1.0]:
		var last := Vector3.ZERO
		for i in 25:
			var t := i / 24.0
			var z := lerpf(FOOT.x + 3.0, FOOT.y - 3.0, t)
			var up := sin(PI * t)
			var p := Vector3(FOOT_X + s * (2.15 + up * 0.75), foot_high(z) - 0.7 + up * 7.4, z)
			if i > 0:
				Kit.limb(w, last, p, 0.15, 0.15, steel, 14)
			last = p
			if i > 2 and i < 22:
				Kit.limb(w, p, Vector3(FOOT_X + s * 1.98, foot_high(z), z), 0.014, 0.014, grey, 6)
	for t: float in [0.34, 0.5, 0.66]:  # Bars between the bows, high over the walkers.
		var z := lerpf(FOOT.x + 3.0, FOOT.y - 3.0, t)
		var up := sin(PI * t)
		var y := foot_high(z) - 0.7 + up * 7.4
		Kit.limb(w, Vector3(FOOT_X - 2.15 - up * 0.75, y, z), Vector3(FOOT_X + 2.15 + up * 0.75, y, z), 0.09, 0.09, steel, 12)
	for z: float in [111.0, 133.0]:
		for s: float in [-1.0, 1.0]:
			Kit.put(w, Kit.lathe([Vector2(0.75, 0), Vector2(0.62, 1.9), Vector2(0.62, 2.1), Vector2(0.34, 2.3), Vector2(0.30, foot_high(z) + 2.75), Vector2(0, foot_high(z) + 2.75)], 20), stone, Vector3(FOOT_X + s * 1.3, -3.0, z))
		Kit.box(w, Vector3(3.6, 0.3, 0.5), Vector3(FOOT_X, foot_high(z) - 0.42, z), stone)
	# Stone posts with lamps where one walks on.
	for z: float in [FOOT.x - 0.2, FOOT.y + 0.2]:
		for s: float in [-1.0, 1.0]:
			var p := Vector3(FOOT_X + s * 2.35, 0, z)
			Kit.box(w, Vector3(0.6, 1.3, 0.6), p + Vector3(0, 0.65, 0), stone, true)
			Kit.box(w, Vector3(0.74, 0.12, 0.74), p + Vector3(0, 1.36, 0), stone)
			Kit.put(w, Kit.lathe([Vector2(0.12, 0), Vector2(0.17, 0.05), Vector2(0.19, 0.3), Vector2(0.1, 0.4), Vector2(0, 0.42)], 16), Kit.night_mat("street_lamp", Color("e6e2d6"), Color("ffdca4"), 2.5), p + Vector3(0, 1.42, 0))
	w._lamp(Vector3(FOOT_X, foot_high(122.0) + 3.4, 122), 1.6, 14.0)
	w._flat(Vector2(4.6, 5.0), Vector3(FOOT_X, 0, 147.0), Color("c9a184"), 0.03, Kit.ground_mat(Color("c9a184"), 0.5))
	w._map(Vector3(FOOT_X, 0, 122), Vector2(3.6, 45), Color("a08062"))
	w.sign_board(Vector3(FOOT_X + 2.9, 2.35, FOOT.x - 0.9), PI, "Footbridge", Vector2(1.5, 0.34), Color("1f6b52"), true)
	Kit.limb(w, Vector3(FOOT_X + 2.9, 0, FOOT.x - 0.9), Vector3(FOOT_X + 2.9, 2.2, FOOT.x - 0.9), 0.04, 0.04, dark, 8)

## The side of a road bridge at `x`: turned stone posts under a rail, lamps, and arches over the water.
static func stone_side(w: Node3D, x: float, out: float) -> void:
	var stone := Kit.mat(Color("cfc7b4"))
	var from := 99.7
	var long := 44.6
	Kit.block(w, Vector3(0.34, 1.2, long), Vector3(x, 0.55, 122))
	Kit.box(w, Vector3(0.44, 0.22, long), Vector3(x, 0.11, 122), stone)
	Kit.box(w, Vector3(0.46, 0.14, long), Vector3(x, 1.02, 122), stone)
	Kit.box(w, Vector3(0.36, 0.06, long), Vector3(x, 1.12, 122), stone)
	var post := Kit.lathe([Vector2(0.09, 0), Vector2(0.09, 0.07), Vector2(0.05, 0.1), Vector2(0.09, 0.26), Vector2(0.085, 0.36), Vector2(0.04, 0.55), Vector2(0.05, 0.62), Vector2(0.09, 0.66), Vector2(0.09, 0.74)], 10)
	for i in 113:
		if i % 14 != 0:
			Kit.put(w, post, stone, Vector3(x, 0.22, from + 0.4 + i * 0.391))
	for i in 9:
		var p := Vector3(x, 0, from + 0.4 + i * 14 * 0.391)
		Kit.box(w, Vector3(0.5, 1.3, 0.5), p + Vector3(0, 0.65, 0), stone)
		Kit.box(w, Vector3(0.62, 0.1, 0.62), p + Vector3(0, 1.34, 0), stone)
		if i % 2 == 0:
			Kit.limb(w, p + Vector3(0, 1.35, 0), p + Vector3(0, 3.7, 0), 0.06, 0.045, Kit.mat(Color("33383c"), 0.5), 12)
			Kit.put(w, Kit.lathe([Vector2(0.07, 0), Vector2(0.18, 0.08), Vector2(0.2, 0.36), Vector2(0.08, 0.5), Vector2(0, 0.6)], 14), Kit.night_mat("street_lamp", Color("e6e2d6"), Color("ffdca4"), 2.5), p + Vector3(0, 3.7, 0))
			w._lamp(p + Vector3(-out * 0.6, 3.5, 0), 1.8, 10.0)
		else:
			Kit.put(w, Kit.lathe([Vector2(0.2, 0), Vector2(0.1, 0.06), Vector2(0.2, 0.2), Vector2(0.17, 0.34), Vector2(0, 0.44)], 14), stone, p + Vector3(0, 1.38, 0))
	for i in 4:
		var arch := Kit.put(w, Kit.arch_wall(11.2, 2.75, 0.5, [Vector3(0, 9.4, 2.35)]), stone, Vector3(x - out * 0.05, -3.2, from + 5.6 + i * 11.13))
		arch.rotation.y = PI / 2.0
