extends RefCounted
## What lies on the ground of the streets: kerbs with their gutters, dropped kerbs at crossings, paint, covers, patches and
## tree pits, the gutters and lanterns of the alleys, bollards and overhead lines. All pieces come from street_kit.gd.

const Kit := preload("res://scripts/world/kit.gd")
const Roads := preload("res://scripts/world/roads.gd")
const StreetKit := preload("res://scripts/world/street_kit.gd")

const KERB := 3.55  # The middle line of the kerb, from the middle of the road.
const END := 5.8  # Along each road the kerb begins here, counted from the junction.
const CROSSING := 4.8
## Where the cables hang on a pole, as in tools/blender/streets.py.
const WIRES := [Vector2(-0.78, 6.62), Vector2(-0.28, 6.62), Vector2(0.28, 6.62), Vector2(0.78, 6.62), Vector2(0.0, 5.75)]

## A place on the ground whose z looks along `ahead`.
static func facing(at: Vector3, ahead: Vector3, stretch := 1.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP.cross(ahead) * stretch, Vector3.UP, ahead), at)

# --- Kerbs -------------------------------------------------------------------

## Kerb stones from a to b. `road` points towards the road.
static func run(w: Node3D, a: Vector3, b: Vector3, road: Vector3, drains := false) -> void:
	var long := a.distance_to(b)
	if long < 0.05:
		return
	var n := maxi(1, roundi(long / 4.0))
	for i in n:
		var at := a.lerp(b, (i + 0.5) / n)
		StreetKit.lay(w, "kerb", facing(at, road, long / (n * 4.0)))
		if drains and i % 5 == 2:
			StreetKit.lay(w, "gully", facing(at, road))

## A road of the city on this side, or an avenue that leads out to the island.
static func _way(n: Vector2i, d: Vector2i) -> bool:
	return Roads.has_road(n, n + d) or Roads.neighbours(n).any(func(m: Vector2i) -> bool: return Roads.heading(n, m).dot(Vector3(d.x, 0, d.y)) > 0.8)

static func corner(w: Node3D, n: Vector2i) -> void:
	var at := Roads.at(n)
	var crossing := Roads.neighbours(n).size() >= 3
	for d: Vector2i in Roads.DIRS:
		if _way(n, d):
			continue
		# No road on this side: the kerb goes straight on.
		var out := Vector3(d.x, 0, d.y)
		var ends := []
		for t: int in [-1, 1]:
			var side := Roads.right_of(out) * t
			var end := KERB + 0.09
			if _way(n, Vector2i(roundi(side.x), roundi(side.z))):
				end = END
				if crossing:
					StreetKit.lay(w, "kerb_drop", facing(at + out * KERB + side * CROSSING, -out))
					end = CROSSING - 1.0
			ends.append(at + out * KERB + side * end)
		run(w, ends[0], ends[1], -out)
	for x: int in [-1, 1]:
		for z: int in [-1, 1]:
			if _way(n, Vector2i(x, 0)) and _way(n, Vector2i(0, z)):
				var first := Vector3(x, 0, 0) if x == z else Vector3(0, 0, z)
				StreetKit.lay(w, "kerb_corner" if crossing else "kerb_corner_high", Transform3D(Basis(first, Vector3.UP, first.cross(Vector3.UP)), at + Vector3(x, 0, z) * KERB))

# --- On the road -------------------------------------------------------------

static func paint(w: Node3D, a: Vector2i, b: Vector2i) -> void:
	var from := Roads.at(a)
	var d := Roads.heading(a, b)
	var side := Roads.right_of(d)
	var length := from.distance_to(Roads.at(b))
	var k := 8.5
	while k < length - 7.5:
		StreetKit.lay(w, "mark_dash", facing(from + d * k, d))
		k += 3.0
	for end: Array in [[a, d], [b, -d]]:
		var n: Vector2i = end[0]
		var out: Vector3 = end[1]
		var ways := Roads.neighbours(n)
		if ways.size() < 3:
			continue
		var at := Roads.at(n)
		for i in 6:
			StreetKit.lay(w, "mark_zebra", facing(at + out * CROSSING + side * (-2.75 + i * 1.1), out))
		if not Roads.open(a, b):
			continue
		var lane := -Roads.right_of(out) * 1.75  # Of those who drive towards the junction.
		StreetKit.lay(w, "mark_stop", facing(at + out * 6.2 + lane, -out))
		var may := ""
		for w_: Array in [["s", -out], ["l", Roads.right_of(out)], ["r", -Roads.right_of(out)]]:
			var to: Vector3 = w_[1]
			if n + Vector2i(roundi(to.x), roundi(to.z)) in ways:
				may += w_[0]
		if length > 36.0 and may in ["slr", "sl", "sr", "lr"]:
			StreetKit.lay(w, "mark_arrow_" + may, facing(at + out * 12.5 + lane, -out))
		if length > 55.0 and absi(hash([a, b, n])) % 3 == 0:
			StreetKit.lay(w, "mark_40", facing(at + out * 23.0 - lane, out))

## Covers, tar patches and cracks, always the same for the same road.
static func wear(w: Node3D, a: Vector2i, b: Vector2i) -> void:
	if Roads.bridge(a, b):
		return
	var from := Roads.at(a)
	var d := Roads.heading(a, b)
	var side := Roads.right_of(d)
	var length := from.distance_to(Roads.at(b))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([a, b, "wear"])
	var s := rng.randf_range(9.0, 15.0)
	var k := rng.randi() % 6
	while s < length - 9.0:
		var lane := (1.0 if rng.randf() < 0.5 else -1.0) * rng.randf_range(0.9, 2.2)
		var what: String = ["crack_a", "manhole", "patch_a", "crack_c", "patch_b", "crack_b", "patch_c", "manhole", "crack_a"][k % 9]
		var turn := rng.randf_range(-0.12, 0.12) + (PI / 2.0 if what in ["patch_c", "crack_a", "crack_c"] and k % 2 == 0 else 0.0)
		# Nothing may run over the gutter: what lies across the road stays near its middle.
		var most: float = {"manhole": 2.2, "patch_b": 2.2, "patch_a": 1.7, "crack_b": 1.2}.get(what, 1.3 if absf(turn) > 1.0 else 0.0)
		var at := from + d * s + side * clampf(lane, -most, most)
		StreetKit.lay(w, what, facing(at, d.rotated(Vector3.UP, turn if what != "manhole" else rng.randf() * TAU)))
		k += 1
		s += rng.randf_range(6.0, 13.0)

## When the surfaces are known: pits for trees that stand on paving, and covers in the pavement.
static func finish(w: Node3D) -> void:
	var paved := func(p: Vector3, reach: float) -> bool:
		for o: Vector2 in [Vector2.ZERO, Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			if w.ground.at(p + Vector3(o.x, 0, o.y) * reach) != "paving":
				return false
		return true
	for t: Vector3 in w.trees:
		if absf(t.x) < 224.0 and paved.call(Vector3(t.x, 0, t.z), 0.9) and not w.is_indoors(Vector3(t.x, 0, t.z)):
			StreetKit.lay(w, "pit", Transform3D(Basis.IDENTITY, Vector3(t.x, 0.012, t.z)))
	for e: Array in Roads.city().edges:
		if Roads.bridge(e[0], e[1]):
			continue
		var d := Roads.heading(e[0], e[1])
		var luck := absi(hash([e[0], e[1], "cover"]))
		var at := Roads.at(e[0]).lerp(Roads.at(e[1]), 0.3 + 0.4 * (luck % 100) / 100.0) + Roads.right_of(d) * (5.3 if luck % 2 == 0 else -5.3)
		if paved.call(at, 0.8):
			StreetKit.lay(w, "cover", facing(at, Roads.right_of(d)))

# --- Old quarter -------------------------------------------------------------

## Stone gutters along the alleys, lanterns beside the doors, and iron bollards where the alleys meet the road.
static func alleys(w: Node3D) -> void:
	for i in 7:
		var x := -187.0 + i * 13.0
		var z := -198.0
		var k := 0
		while z < -97.0:
			if not (absf(x + 148.0) < 15.0 and absf(z + 148.0) < 16.0):
				StreetKit.lay(w, "channel_drain" if k % 5 == 2 else "channel", Transform3D(Basis.IDENTITY, Vector3(x, 0.01, z)))
			z += 3.0
			k += 1
	var n := 0
	for f: Dictionary in w.fronts:
		var at: Vector3 = f["at"]
		if at.x > -94.0 or at.z > -94.0 or at.x < -202.0 or at.y > 0.5:
			continue
		var turn := Basis(Vector3.UP, f["yaw"])
		StreetKit.lay(w, "lantern", Transform3D(turn, at + turn * Vector3(1.05, 2.72, 0.03)))
		if n % 3 == 0:
			w._lamp(at + turn * Vector3(1.05, 2.4, 0.9), 1.3, 7.0)
		n += 1
	for k in 7:
		for s: float in [-0.78, 0.78]:
			var z := -187.0 + k * 13.0 + s
			StreetKit.stand(w, "sign", [["bollard_old", Transform3D.IDENTITY]], Transform3D(Basis.IDENTITY, Vector3(-95.4, 0, z)), Vector3(0.2, 0.95, 0.2), Vector3(0, 0.475, 0))

## Steel bollards in a row from a to b.
static func bollards(w: Node3D, a: Vector3, b: Vector3, count: int) -> void:
	for i in count:
		StreetKit.stand(w, "sign", [["bollard", Transform3D.IDENTITY]], Transform3D(Basis.IDENTITY, a.lerp(b, i / float(count - 1))), Vector3(0.14, 0.92, 0.14), Vector3(0, 0.46, 0))

# --- Overhead lines ----------------------------------------------------------

## Wooden poles with cables along the outer roads. They stand across from the lamps.
static func lines(w: Node3D) -> void:
	for street: Array in [[Vector2i(-2, -2), Vector2i(0, 1), 6], [Vector2i(-2, 6), Vector2i(1, 0), 8], [Vector2i(6, -2), Vector2i(0, 1), 6]]:
		var last: Dictionary = {}
		var last_at := Vector3.ZERO
		for i in street[2]:
			var a: Vector2i = street[0] + street[1] * i
			var b: Vector2i = a + street[1]
			if not Roads.has_road(a, b):
				last = {}
				continue
			var d := Roads.heading(a, b)
			var side := Roads.right_of(d)
			var out := 1.0 if side.dot(Roads.at(a)) > 0.0 else -1.0
			var length := Roads.at(a).distance_to(Roads.at(b))
			var count := int(length / 17.0)
			for k in count:
				if (1.0 if k % 2 == 0 else -1.0) == out:  # A lamp stands there.
					continue
				var at := Roads.at(a) + d * (length * (k + 0.8) / (count + 0.6)) + side * out * 4.0
				if w.trees.any(func(t: Vector3) -> bool: return Vector2(t.x - at.x, t.z - at.z).length() < 2.2) or w.get_meta("stops", []).any(func(p: Vector3) -> bool: return p.distance_to(at) < 5.0):
					continue
				var f: Dictionary = StreetKit.stand(w, "post", [["pole_box" if k % 4 == 1 and i % 2 == 0 else "pole", Transform3D(Basis(Vector3.UP, atan2(d.x, d.z)), Vector3.ZERO)]], Transform3D(Basis.IDENTITY, at), Vector3(0.25, 3, 0.25), Vector3(0, 1.5, 0))
				if not last.is_empty() and last_at.distance_to(at) < 70.0:
					_cables(w, last, last_at, f, at, d)
				last = f
				last_at = at

## The cables of one span. They are gone while one of the two poles is down or has been knocked askew.
## `two` is empty when that pole belongs to another tile of the island.
static func _cables(w: Node3D, one: Dictionary, a: Vector3, two: Dictionary, b: Vector3, d: Vector3) -> void:
	var tris := PackedVector3Array()
	var normals := PackedVector3Array()
	var turn := Basis(Vector3.UP, atan2(d.x, d.z))
	var long := a.distance_to(b)
	for c: Vector2 in WIRES:
		var r := 0.011 if c.y > 6.0 else 0.016
		var sag := long * long * 0.0007 * (1.0 if c.y > 6.0 else 1.25) * (1.0 + 0.08 * c.x)
		var off := turn * Vector3(c.x, c.y, 0.115 if c.y > 6.0 else 0.17)
		var ring: Array = [Vector3(0, r, 0), turn * Vector3(r * 0.87, -r * 0.5, 0), turn * Vector3(-r * 0.87, -r * 0.5, 0)]
		var parts := 12
		for i in parts:
			var ends := []
			for q in 2:
				var t := float(i + q) / parts
				ends.append(a.lerp(b, t) + off - Vector3(0, 4.0 * sag * t * (1.0 - t), 0))
			for k in 3:
				var n0: Vector3 = ring[k] / r
				var n1: Vector3 = ring[(k + 1) % 3] / r
				var p: Array = [ends[0] + ring[k], ends[1] + ring[k], ends[1] + ring[(k + 1) % 3], ends[0] + ring[(k + 1) % 3]]
				tris.append_array([p[0], p[1], p[2], p[0], p[2], p[3]])
				normals.append_array([n0, n0, n1, n0, n1, n1])
	var line := Cable.new()
	line.mesh = Kit.shaped(tris, normals)
	line.material_override = Kit.mat(Color("1b1c1d"), 0.6)
	line.ends = [one["node"]] if two.is_empty() else [one["node"], two["node"]]
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Kit.fade_far(line, 130.0, 30.0)
	w.add_child(line)
	for n: Node3D in line.ends:
		n.visibility_changed.connect(line.check)
		n.child_entered_tree.connect(line.check.unbind(1), CONNECT_DEFERRED)
		n.child_exiting_tree.connect(line.check.unbind(1), CONNECT_DEFERRED)

class Cable extends MeshInstance3D:
	var ends: Array = []  # The two poles. While one of them only holds its solid box, it stands as it should.

	func check() -> void:
		visible = ends.all(func(n: Variant) -> bool: return is_instance_valid(n) and n.visible and n.get_children().all(func(c: Node) -> bool: return c is StaticBody3D or c.is_queued_for_deletion()))
