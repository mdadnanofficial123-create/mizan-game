extends RefCounted
## Furniture and room decoration with their detail, all built in code. Every piece stands on the floor round the middle of
## its footprint, looks to +Z, and fills the size it is given. furnish.gd, house.gd, rooms.gd and interiors.gd use it.

const Kit := preload("res://scripts/world/kit.gd")
const OAK := Color("a57a52")
const WALNUT := Color("6f4d34")
const CREAM := Color("efe9dc")
const STEEL := Color("aeb6ba")
const BRASS := Color("c9a03c")
const DARK := Color("2a2d31")

static var _soft := {}
static var _stamps := {}  # Finished pieces, so that the same chair is only built once.

# --- Small helpers -----------------------------------------------------------

static func _node(parent: Node, at: Vector3, yaw := 0.0) -> Node3D:
	var n := Node3D.new()
	n.position = at
	n.rotation.y = yaw
	n.set_meta("inside", true)
	parent.add_child(n)
	return n

static func _box(n: Node3D, size: Vector3, at: Vector3, c: Color, rough := 0.7, skin := -1) -> MeshInstance3D:
	var mi := Kit.box(n, size, at, Kit.mat(c, rough))
	if skin >= 0:
		mi.set_meta("skin", skin)
	return mi

static func _wood(n: Node3D, size: Vector3, at: Vector3, c: Color) -> MeshInstance3D:
	return _box(n, size, at, c, 0.6, 4 if size[size.max_axis_index()] > 0.3 else 0)

static func _turned(n: Node3D, profile: Array, at: Vector3, c: Color, rough := 0.6, seg := 14) -> MeshInstance3D:
	return Kit.put(n, Kit.lathe(profile, seg), Kit.mat(c, rough), at)

static func _rod(n: Node3D, a: Vector3, b: Vector3, r: float, c: Color, rough := 0.4) -> MeshInstance3D:
	return Kit.limb(n, a, b, r, r, Kit.mat(c, rough), 8)

## A stuffed shape: a box with wide round edges, as a cushion or a mattress has.
static func cushion(n: Node3D, size: Vector3, at: Vector3, c: Color, puff := 0.42, skin := 8) -> MeshInstance3D:
	var key := [size.snapped(Vector3.ONE * 0.005), puff]
	if not _soft.has(key):
		var sm := SphereMesh.new()
		sm.radius = 1.0
		sm.height = 2.0
		sm.radial_segments = 24
		sm.rings = 11
		var h := size / 2.0
		var low := minf(h.x, minf(h.y, h.z))
		var r := Vector3(minf(h.x, low * puff * 2.4), minf(h.y, low * puff * 2.4), minf(h.z, low * puff * 2.4))
		var f := sm.get_faces()
		var v := PackedVector3Array()
		var out := PackedVector3Array()
		for p in f:
			var s := Vector3(signf(p.x) if absf(p.x) > 0.001 else 0.0, signf(p.y) if absf(p.y) > 0.001 else 0.0, signf(p.z) if absf(p.z) > 0.001 else 0.0)
			v.append(s * (h - r) + p * r)
			out.append((p / r).normalized())
		_soft[key] = Kit._cached(Kit.shaped(v, out))
		_soft[key].set_meta("box", AABB(-size / 2.0, size))
	var mi := Kit.put(n, _soft[key] if Kit.building else Kit.real(_soft[key]), Kit.mat(c, 0.9), at)
	mi.set_meta("skin", skin)
	return mi

## A door or drawer front: a frame, a sunk panel with a raised middle, and a handle.
static func front(n: Node3D, size: Vector2, at: Vector3, c: Color, handle := "bar", metal := STEEL) -> void:
	var b := minf(0.06, minf(size.x, size.y) * 0.22)
	for s: float in [-1.0, 1.0]:
		_wood(n, Vector3(b, size.y, 0.022), at + Vector3(s * (size.x - b) / 2.0, 0, 0), c)
		_wood(n, Vector3(size.x - b * 2.0, b, 0.022), at + Vector3(0, s * (size.y - b) / 2.0, 0), c)
	_wood(n, Vector3(size.x - b * 2.0, size.y - b * 2.0, 0.010), at + Vector3(0, 0, -0.004), c.darkened(0.08))
	if size.y > 0.3 and size.x > 0.25:
		Kit.box(n, Vector3(size.x - b * 3.6, size.y - b * 3.6, 0.014), at, Kit.mat(c, 0.6)).set_meta("skin", 4)
	match handle:
		"bar":  # Lies across a drawer.
			_rod(n, at + Vector3(-0.07, 0, 0.034), at + Vector3(0.07, 0, 0.034), 0.0055, metal, 0.3)
			for s: float in [-0.055, 0.055]:
				_rod(n, at + Vector3(s, 0, 0.01), at + Vector3(s, 0, 0.034), 0.004, metal, 0.3)
		"left", "right":
			var x := (size.x / 2.0 - b * 0.5) * (1.0 if handle == "right" else -1.0)
			_rod(n, at + Vector3(x, -0.07, 0.034), at + Vector3(x, 0.07, 0.034), 0.0055, metal, 0.3)
			for s: float in [-0.055, 0.055]:
				_rod(n, at + Vector3(x, s, 0.01), at + Vector3(x, s, 0.034), 0.004, metal, 0.3)
		"knob":
			var k := _turned(n, [Vector2(0.006, 0), Vector2(0.006, 0.014), Vector2(0.014, 0.02), Vector2(0.013, 0.028), Vector2(0, 0.032)], at + Vector3(0, 0, 0.01), BRASS, 0.3, 12)
			k.rotation.x = PI / 2.0

static func leg(n: Node3D, at: Vector3, high: float, c: Color, r := 0.03) -> void:
	_turned(n, [Vector2(r * 0.55, 0), Vector2(r * 0.7, high * 0.03), Vector2(r * 0.55, high * 0.08), Vector2(r * 0.8, high * 0.45), Vector2(r, high * 0.62), Vector2(r * 0.62, high * 0.70), Vector2(r * 1.05, high * 0.75), Vector2(r * 1.05, high * 0.79), Vector2(r * 0.8, high * 0.81), Vector2(r * 1.1, high * 0.85), Vector2(r * 1.1, high), Vector2(0, high)], at, c)

## Puts a finished piece at `at`. `make` builds it on an empty node the first time a `key` is asked for.
static func stamp(parent: Node, key: String, at: Vector3, yaw: float, make_it: Callable) -> Node3D:
	if not _stamps.has(key):
		var draft := Node3D.new()
		make_it.call(draft)
		_stamps[key] = weld(draft)
		draft.free()
	var n := _node(parent, at, yaw)
	for part: Array in _stamps[key]:
		var mi := MeshInstance3D.new()
		mi.mesh = part[0] if Kit.building else Kit.real(part[0])
		mi.material_override = part[1]
		n.add_child(mi)
	if at.y < 0.2 and not key.begins_with("open ") and not key.begins_with("home shell") and not key.begins_with("shell") and not key.begins_with("house "):
		_solid(n, key)
	elif key.begins_with("house sofa") or key.begins_with("house fridge"):
		_solid(n, key)
	return n

## Whatever stands on the floor stops people. A chair only as high as its seat, so that one can sit on it.
static func _solid(n: Node3D, key: String) -> void:
	var box := AABB()
	for i in n.get_child_count():
		var b := Kit.bounds((n.get_child(i) as MeshInstance3D).mesh)
		box = b if i == 0 else box.merge(b)
	if box.size.y < 0.3 or box.position.y > 0.4 or box.size.x > 14.0:
		return
	if key.contains("chair") or key.contains("seat"):
		box = AABB(box.position + Vector3(0.03, 0, 0.03), Vector3(box.size.x - 0.06, minf(box.end.y, 0.44) - box.position.y, box.size.z - 0.06))
	elif key.begins_with("counter"):  # Up to the top. The till on it must not make it a wall.
		box.size.y = minf(box.end.y, 1.0) - box.position.y
	Kit.block(n, box.size, box.get_center())

## All pieces under a node joined into one mesh for each kind of surface: [[mesh, material], ...].
static func weld(root: Node3D) -> Array:
	var piles := {}
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var t := mi.transform
		var up := mi.get_parent()
		while up != root:
			t = (up as Node3D).transform * t
			up = up.get_parent()
		var m := mi.material_override as StandardMaterial3D
		var glows := m.emission_enabled
		var tint := m.albedo_color
		tint.a8 = 12 * (int(mi.get_meta("skin")) if mi.has_meta("skin") else Kit.skin_for(tint, m.roughness, m.normal_enabled, Kit.bounds(mi.mesh).size))
		var use: Material = m if glows else Kit.painted(m.roughness)
		var pile: Dictionary = piles.get_or_add(use, {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "glows": glows})
		var a: Array = mi.mesh.get_meta("plain") if mi.mesh.has_meta("plain") else mi.mesh.surface_get_arrays(0)
		var v: PackedVector3Array = t * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		var normals: PackedVector3Array = Transform3D(t.basis.inverse().transposed(), Vector3.ZERO) * (a[Mesh.ARRAY_NORMAL] as PackedVector3Array)
		if a[Mesh.ARRAY_INDEX] == null:
			pile["v"].append_array(v)
			pile["n"].append_array(normals)
		else:
			for k: int in a[Mesh.ARRAY_INDEX]:
				pile["v"].append(v[k])
				pile["n"].append(normals[k])
		var paint := PackedColorArray()
		paint.resize(pile["v"].size() - pile["c"].size())
		paint.fill(tint)
		pile["c"].append_array(paint)
	var out := []
	for use: Material in piles:
		var pile: Dictionary = piles[use]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = pile["v"]
		arrays[Mesh.ARRAY_NORMAL] = pile["n"]
		if not pile["glows"]:
			arrays[Mesh.ARRAY_COLOR] = pile["c"]
		var mesh := ArrayMesh.new()
		mesh.set_meta("cached", true)
		if Kit.building:
			Kit._drafts.append(mesh)
		else:
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.set_meta("plain", arrays)
		out.append([mesh, use])
	return out

# --- Seats -------------------------------------------------------------------

static func sofa(n: Node3D, s: Vector3, c: Color, seats := 0) -> void:
	seats = seats if seats > 0 else maxi(1, roundi((s.x - 0.35) / 0.75))
	var arm := clampf(s.x * 0.09, 0.14, 0.2)
	var seat := minf(s.y * 0.53, 0.42)
	var inner := s.x - arm * 2.0
	_box(n, Vector3(s.x - 0.04, seat * 0.42, s.z - 0.06), Vector3(0, seat * 0.42, 0), c.darkened(0.18), 0.9, 8)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_turned(n, [Vector2(0.016, 0), Vector2(0.028, seat * 0.22), Vector2(0, seat * 0.22)], Vector3(x * (s.x / 2.0 - 0.09), 0, z * (s.z / 2.0 - 0.09)), WALNUT)
		cushion(n, Vector3(arm, s.y * 0.50, s.z - 0.02), Vector3(x * (s.x - arm) / 2.0, seat * 0.22 + s.y * 0.25, 0), c.darkened(0.06), 0.42)
		cushion(n, Vector3(arm + 0.035, 0.09, s.z), Vector3(x * (s.x - arm) / 2.0, seat * 0.22 + s.y * 0.50, 0), c, 0.45)
	cushion(n, Vector3(s.x - 0.06, s.y * 0.72, 0.17), Vector3(0, seat * 0.22 + s.y * 0.40, -s.z / 2.0 + 0.09), c.darkened(0.1), 0.38)
	for i in seats:
		var w := inner / seats
		var x := (i - (seats - 1) / 2.0) * w
		cushion(n, Vector3(w - 0.012, 0.17, s.z - 0.24), Vector3(x, seat - 0.045, 0.10), c, 0.36)
		var back := cushion(n, Vector3(w - 0.02, s.y * 0.50, 0.19), Vector3(x, seat + s.y * 0.20, -s.z / 2.0 + 0.25), c.lightened(0.04), 0.44)
		back.rotation.x = -0.14
		# A seam with buttons.
		for k: float in [-0.22, 0.22]:
			Kit.blob(n, Vector3(x + k * w, seat + s.y * 0.24, -s.z / 2.0 + 0.335), Vector3(0.012, 0.012, 0.006), Kit.mat(c.darkened(0.3)), 8)

## `cloth` alpha 0 leaves the seat bare wood.
static func chair(n: Node3D, s: Vector3, wood: Color, cloth: Color) -> void:
	var high := minf(0.46, s.y * 0.5) - (0.05 if cloth.a > 0.0 else 0.0)
	var hx := s.x / 2.0 - 0.025
	var hz := s.z / 2.0 - 0.025
	for x: float in [-1.0, 1.0]:
		_rod(n, Vector3(x * hx, 0, hz), Vector3(x * hx, high, hz - 0.01), 0.018, wood, 0.6)
		_rod(n, Vector3(x * hx, 0, -hz - 0.02), Vector3(x * hx, high, -hz), 0.018, wood, 0.6)
		_rod(n, Vector3(x * hx, high, -hz), Vector3(x * hx * 0.95, s.y, -hz - 0.07), 0.017, wood, 0.6)
		_rod(n, Vector3(x * hx, high * 0.36, hz), Vector3(x * hx, high * 0.36, -hz), 0.010, wood, 0.6)
	_rod(n, Vector3(-hx, high * 0.36, 0), Vector3(hx, high * 0.36, 0), 0.010, wood, 0.6)
	_wood(n, Vector3(s.x, 0.035, s.z), Vector3(0, high, 0), wood)
	for z: float in [-hz, hz]:
		_wood(n, Vector3(s.x - 0.05, 0.05, 0.018), Vector3(0, high - 0.045, z), wood)
	if cloth.a > 0.0:
		cushion(n, Vector3(s.x - 0.03, 0.06, s.z - 0.03), Vector3(0, high + 0.035, 0.005), cloth, 0.42)
	var rise := s.y - high
	for i in 2:  # Bent rails at the top and in the middle.
		var y := high + rise * (0.92 if i == 0 else 0.35)
		var z := -hz - 0.07 * (y - high) / rise
		var last := Vector3.ZERO
		for k in 7:
			var t := k / 6.0 * 2.0 - 1.0
			var p := Vector3(t * hx * 0.95, y, z - 0.03 * (1.0 - t * t))
			if k > 0:
				var bar := _box(n, Vector3(p.distance_to(last) + 0.012, 0.075 if i == 0 else 0.04, 0.018), (p + last) / 2.0, wood, 0.6, 0)
				bar.rotation.y = -atan2(p.z - last.z, p.x - last.x)
			last = p
	for k in 5:
		var t := (k - 2) / 2.6
		var bow := -0.03 * (1.0 - t * t)
		_rod(n, Vector3(t * hx, high + rise * 0.36, -hz - 0.025 + bow), Vector3(t * hx, high + rise * 0.90, -hz - 0.063 + bow), 0.007, wood, 0.6)

static func office_chair(n: Node3D, s: Vector3, c: Color) -> void:
	for i in 5:
		var a := TAU * i / 5.0
		var p := Vector3(cos(a), 0, sin(a)) * s.x * 0.48
		_rod(n, Vector3(0, 0.10, 0), p + Vector3(0, 0.07, 0), 0.016, DARK)
		var wheel := _turned(n, [Vector2(0.028, -0.012), Vector2(0.028, 0.012), Vector2(0, 0.012)], p + Vector3(0, 0.03, 0), DARK, 0.4, 12)
		wheel.rotation = Vector3(PI / 2.0, 0, 0)
	_rod(n, Vector3(0, 0.08, 0), Vector3(0, 0.40, 0), 0.026, STEEL, 0.3)
	cushion(n, Vector3(s.x * 0.94, 0.09, s.x * 0.9), Vector3(0, 0.46, 0), c, 0.45)
	var back := cushion(n, Vector3(s.x * 0.86, 0.5, 0.08), Vector3(0, 0.80, -s.x * 0.42), c, 0.45)
	back.rotation.x = -0.14
	_rod(n, Vector3(0, 0.42, -0.1), Vector3(0, 0.7, -s.x * 0.48), 0.016, DARK)
	for x: float in [-1.0, 1.0]:
		_rod(n, Vector3(x * s.x * 0.42, 0.44, 0), Vector3(x * s.x * 0.50, 0.64, 0), 0.011, DARK)
		cushion(n, Vector3(0.05, 0.03, 0.24), Vector3(x * s.x * 0.50, 0.655, 0), DARK, 0.45, 0)

static func stool(n: Node3D, high: float, r: float, wood: Color, cloth: Color) -> void:
	for i in 4:
		var a := TAU * (i + 0.5) / 4.0
		var d := Vector3(cos(a), 0, sin(a))
		_rod(n, d * r * 1.05, d * r * 0.72 + Vector3(0, high - 0.03, 0), 0.014, wood, 0.6)
		var e := TAU * (i + 1.5) / 4.0
		_rod(n, d * r * 0.95 + Vector3(0, high * 0.3, 0), Vector3(cos(e), 0, sin(e)) * r * 0.95 + Vector3(0, high * 0.3, 0), 0.008, wood, 0.6)
	_turned(n, [Vector2(0, high - 0.05), Vector2(r * 0.96, high - 0.05), Vector2(r, high - 0.03), Vector2(r, high - 0.015), Vector2(r * 0.8, high), Vector2(0, high + 0.004)], Vector3.ZERO, wood)
	if cloth.a > 0.0:
		_turned(n, [Vector2(r * 0.94, high - 0.01), Vector2(r * 0.97, high + 0.02), Vector2(r * 0.8, high + 0.045), Vector2(0, high + 0.05)], Vector3.ZERO, cloth, 0.9)

# --- Tables ------------------------------------------------------------------

static func table(n: Node3D, s: Vector3, c: Color, drawers := 0) -> void:
	_wood(n, Vector3(s.x, 0.032, s.z), Vector3(0, s.y - 0.016, 0), c)
	_wood(n, Vector3(s.x - 0.03, 0.014, s.z - 0.03), Vector3(0, s.y - 0.039, 0), c.darkened(0.12))
	var r := clampf(s.y * 0.045, 0.02, 0.036)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			leg(n, Vector3(x * (s.x / 2.0 - 0.06), 0, z * (s.z / 2.0 - 0.06)), s.y - 0.045, c.darkened(0.06), r)
		_wood(n, Vector3(0.018, 0.08, s.z - 0.14), Vector3(x * (s.x / 2.0 - 0.06), s.y - 0.085, 0), c.darkened(0.06))
	for z: float in [-1.0, 1.0]:
		_wood(n, Vector3(s.x - 0.14, 0.08, 0.018), Vector3(0, s.y - 0.085, z * (s.z / 2.0 - 0.06)), c.darkened(0.06))
	for i in drawers:
		var w := (s.x - 0.2) / drawers
		front(n, Vector2(w - 0.02, 0.075), Vector3((i - (drawers - 1) / 2.0) * w, s.y - 0.087, s.z / 2.0 - 0.045), c, "knob")

## A round table on one foot, as in a cafe.
static func round_table(n: Node3D, r: float, high: float, c: Color) -> void:
	_turned(n, [Vector2(0, high - 0.035), Vector2(r * 0.94, high - 0.035), Vector2(r, high - 0.025), Vector2(r, high - 0.008), Vector2(r * 0.985, high), Vector2(0, high)], Vector3.ZERO, c, 0.5, 32)
	_turned(n, [Vector2(0.05, 0.05), Vector2(0.032, 0.1), Vector2(0.03, high * 0.4), Vector2(0.045, high * 0.5), Vector2(0.03, high * 0.6), Vector2(0.034, high - 0.1), Vector2(0.09, high - 0.035), Vector2(0, high - 0.035)], Vector3.ZERO, DARK, 0.5)
	for i in 4:
		var a := TAU * i / 4.0 + PI / 4.0
		var d := Vector3(cos(a), 0, sin(a))
		_rod(n, Vector3(0, 0.09, 0), d * r * 0.55 + Vector3(0, 0.03, 0), 0.017, DARK, 0.5)
		_turned(n, [Vector2(0.024, 0), Vector2(0.02, 0.02), Vector2(0, 0.024)], d * r * 0.55, DARK, 0.5, 10)

# --- Cupboards ---------------------------------------------------------------

## Drawers and doors in a case. `cells` gives the fronts: rows of widths, each "door", "drawers" or "open".
static func case(n: Node3D, s: Vector3, c: Color, cells: Array, plinth := 0.06, metal := STEEL) -> void:
	_wood(n, Vector3(s.x - 0.03, plinth, s.z - 0.05), Vector3(0, plinth / 2.0, -0.01), c.darkened(0.35))
	_wood(n, Vector3(s.x - 0.01, s.y - plinth - 0.03, s.z - 0.035), Vector3(0, (s.y + plinth) / 2.0 - 0.015, -0.01), c.darkened(0.1))
	_wood(n, Vector3(s.x + 0.02, 0.028, s.z + 0.015), Vector3(0, s.y - 0.014, 0.002), c.lightened(0.05))
	var w := s.x / cells.size()
	var high := s.y - plinth - 0.05
	for i in cells.size():
		var x := (i - (cells.size() - 1) / 2.0) * w
		var z := s.z / 2.0 - 0.017
		var mid := plinth + high / 2.0 + 0.005
		match cells[i]:
			"drawers":
				var count := clampi(roundi(high / 0.24), 2, 5)
				for k in count:
					front(n, Vector2(w - 0.02, high / count - 0.012), Vector3(x, plinth + high * (k + 0.5) / count + 0.005, z), c, "bar", metal)
			"open":
				_box(n, Vector3(w - 0.04, high - 0.02, 0.006), Vector3(x, mid, z + 0.004), c.darkened(0.55), 0.9, 0)
				for k in 3:
					_wood(n, Vector3(w - 0.03, 0.016, 0.03), Vector3(x, plinth + high * (k + 1) / 4.0, z), c)
			_:
				front(n, Vector2(w - 0.012, high - 0.012), Vector3(x, mid, z), c, "right" if i % 2 == 0 else "left", metal)

static func wardrobe(n: Node3D, s: Vector3, c: Color) -> void:
	case(n, s - Vector3(0, 0.06, 0), c, ["door", "door"] if s.x < 1.4 else ["door", "door", "door"], 0.1, BRASS)
	for k in 3:
		_wood(n, Vector3(s.x + 0.03 + k * 0.03, 0.022, s.z + 0.02 + k * 0.02), Vector3(0, s.y - 0.05 + k * 0.022, 0), c.lightened(0.04))

## Books of different height, width and colour, some lying or leaning, between x0 and x1.
static func books(n: Node3D, x0: float, x1: float, y: float, z: float, deep: float, room: float, luck: RandomNumberGenerator, tones: Array) -> void:
	var x := x0
	while x < x1 - 0.03:
		var pick := luck.randf()
		if pick < 0.07 and x1 - x > 0.26:  # A small pile.
			for k in 3:
				_box(n, Vector3(0.2 - k * 0.02, 0.03, deep * 0.75), Vector3(x + 0.11, y + 0.016 + k * 0.031, z), tones[luck.randi() % tones.size()], 0.8, 0).rotation.y = luck.randf_range(-0.1, 0.1)
			x += 0.24
			continue
		if pick < 0.12:
			x += luck.randf_range(0.03, 0.10)
			continue
		var w := luck.randf_range(0.018, 0.046)
		var h := minf(room - 0.03, luck.randf_range(0.17, 0.29))
		var c: Color = (tones[luck.randi() % tones.size()] as Color).lerp(Color("cbb48c"), luck.randf() * 0.25)
		var d := deep * luck.randf_range(0.72, 0.9)
		var lean := luck.randf_range(0.08, 0.16) if pick > 0.94 else 0.0
		var b := _box(n, Vector3(w, h, d), Vector3(x + w / 2.0 + lean * 0.12, y + h / 2.0, z + (deep - d) / 2.0 * 0.6), c, 0.75, 0)
		b.rotation.z = -lean
		if w > 0.028:  # Bands on the spine.
			for k: float in [0.2, 0.78]:
				Kit.box(n, Vector3(w * 0.92, 0.008, 0.002), Vector3(x + w / 2.0, y + h * k, z + (deep - d) / 2.0 * 0.6 + d / 2.0 + 0.001), Kit.mat(BRASS.lerp(c, 0.2), 0.4))
		x += w + 0.002 + lean * 0.2

static func bookcase(n: Node3D, s: Vector3, c: Color, tones: Array, shelves := 0) -> void:
	shelves = shelves if shelves > 0 else maxi(2, int(s.y / 0.38))
	var luck := RandomNumberGenerator.new()
	luck.seed = hash(s) + n.get_index()
	_wood(n, Vector3(s.x - 0.02, s.y - 0.04, 0.012), Vector3(0, s.y / 2.0, -s.z / 2.0 + 0.008), c.darkened(0.22))
	var bays := maxi(1, roundi(s.x / 1.1))
	for i in bays + 1:
		_wood(n, Vector3(0.026, s.y - 0.03, s.z), Vector3(-s.x / 2.0 + 0.013 + i * (s.x - 0.026) / bays, s.y / 2.0, 0), c)
	_wood(n, Vector3(s.x + 0.05, 0.03, s.z + 0.04), Vector3(0, s.y - 0.015, 0), c.lightened(0.05))
	_wood(n, Vector3(s.x + 0.02, 0.03, s.z + 0.02), Vector3(0, s.y - 0.045, 0), c)
	_wood(n, Vector3(s.x, 0.08, 0.02), Vector3(0, 0.04, s.z / 2.0 - 0.02), c.darkened(0.1))
	var room := (s.y - 0.16) / shelves
	for k in shelves:
		var y := 0.09 + room * k
		_wood(n, Vector3(s.x - 0.03, 0.022, s.z - 0.02), Vector3(0, y, 0), c)
		for i in bays:
			var x0 := -s.x / 2.0 + 0.04 + i * (s.x - 0.026) / bays
			books(n, x0, x0 + (s.x - 0.026) / bays - 0.05, y + 0.011, 0.0, s.z - 0.05, room, luck, tones)

static func tv_unit(n: Node3D, s: Vector3, c: Color) -> void:
	case(n, s, c, ["door", "open", "drawers"] if s.x > 1.3 else ["door", "door"], 0.08, DARK)
	_box(n, Vector3(0.34, 0.05, s.z * 0.5), Vector3(-s.x * 0.02, s.y * 0.36, s.z * 0.2), DARK, 0.4, 0)

# --- Beds --------------------------------------------------------------------

static func bed(n: Node3D, s: Vector3, wood: Color, cloth: Color, pillows := 1) -> void:
	var hz := s.z / 2.0
	var top := 0.50
	for x: float in [-1.0, 1.0]:
		_wood(n, Vector3(0.035, 0.20, s.z - 0.1), Vector3(x * (s.x / 2.0 - 0.02), 0.27, 0), wood)
		_turned(n, [Vector2(0.03, 0), Vector2(0.034, 0.62), Vector2(0.045, 0.66), Vector2(0.02, 0.69), Vector2(0.038, 0.74), Vector2(0, 0.785)], Vector3(x * (s.x / 2.0 - 0.03), 0, hz - 0.035), wood)
		_turned(n, [Vector2(0.03, 0), Vector2(0.034, s.y - 0.12), Vector2(0.045, s.y - 0.08), Vector2(0.02, s.y - 0.05), Vector2(0.04, s.y), Vector2(0, s.y + 0.04)], Vector3(x * (s.x / 2.0 - 0.03), 0, -hz + 0.035), wood)
	_wood(n, Vector3(s.x - 0.08, 0.34, 0.03), Vector3(0, 0.42, hz - 0.035), wood)
	_wood(n, Vector3(s.x - 0.08, s.y - 0.36, 0.03), Vector3(0, 0.28 + (s.y - 0.36) / 2.0, -hz + 0.035), wood)
	for i in 3:  # Panels in the head.
		var w := (s.x - 0.2) / 3.0
		_wood(n, Vector3(w - 0.04, s.y - 0.72, 0.012), Vector3((i - 1) * w, 0.34 + s.y * 0.36, -hz + 0.055), wood.lightened(0.07))
	_wood(n, Vector3(s.x - 0.02, 0.045, 0.06), Vector3(0, s.y - 0.09, -hz + 0.035), wood.lightened(0.04))
	cushion(n, Vector3(s.x - 0.08, 0.22, s.z - 0.12), Vector3(0, top - 0.11, 0), CREAM, 0.3)
	cushion(n, Vector3(s.x + 0.02, 0.17, s.z * 0.66), Vector3(0, top - 0.035, s.z * 0.13), cloth, 0.30)
	cushion(n, Vector3(s.x + 0.03, 0.18, 0.24), Vector3(0, top - 0.033, -s.z * 0.17), CREAM, 0.34)  # The sheet, turned over.
	for k in 3:  # Stripes woven into the blanket.
		_box(n, Vector3(s.x - 0.10, 0.004, 0.05), Vector3(0, top + 0.051, s.z * (0.02 + k * 0.1)), cloth.lightened(0.3), 0.9, 8)
	for i in pillows:
		var w := (s.x - 0.12) / pillows
		var p := cushion(n, Vector3(w - 0.05, 0.15, 0.40), Vector3((i - (pillows - 1) / 2.0) * w, top + 0.06, -hz + 0.34), Color("fbf7ea"), 0.44)
		p.rotation.x = -0.16

# --- Kitchen -----------------------------------------------------------------

## A run of kitchen units: `parts` from left to right, each "cupboard", "drawers", "sink", "stove" or "gap".
static func kitchen(n: Node3D, s: Vector3, c: Color, parts: Array, top := Color("4b4f54"), upper := true) -> void:
	var w := s.x / parts.size()
	var z := s.z / 2.0
	for i in parts.size():
		var q := _node(n, Vector3((i - (parts.size() - 1) / 2.0) * w, 0, 0))
		unit(q, parts[i], Vector3(w, s.y, s.z), c, top)
	_box(n, Vector3(s.x + 0.01, 0.5, 0.012), Vector3(0, s.y + 0.25, -z + 0.008), Color("e6e9e4"), 0.3, 13)
	if upper:
		for i in parts.size():
			if parts[i] == "stove":
				hood(_node(n, Vector3((i - (parts.size() - 1) / 2.0) * w, 1.62, -z + 0.2)), w)
			elif parts[i] != "sink":
				var q := _node(n, Vector3((i - (parts.size() - 1) / 2.0) * w, 1.5, -z + 0.17))
				wall_unit(q, Vector3(w - 0.004, 0.68, 0.33), c)

static func unit(q: Node3D, part: String, s: Vector3, c: Color, top: Color) -> void:
	var w := s.x
	var z := s.z / 2.0
	if part != "stove":
		case(q, Vector3(w - 0.002, s.y - 0.03, s.z - 0.03), c, ["drawers"] if part == "drawers" else (["door", "door"] if w > 0.7 else ["door"]), 0.1)
		if part == "sink":  # A sunk basin: a rim, dark inside, a tap with a bent neck.
			_box(q, Vector3(w, 0.036, s.z * 0.18), Vector3(0, s.y - 0.012, z - s.z * 0.09), top, 0.35, 5)
			_box(q, Vector3(w, 0.036, s.z * 0.24), Vector3(0, s.y - 0.012, -z + s.z * 0.12), top, 0.35, 5)
			for x: float in [-1.0, 1.0]:
				_box(q, Vector3(w * 0.13, 0.036, s.z * 0.6), Vector3(x * w * 0.437, s.y - 0.012, 0.018), top, 0.35, 5)
				_box(q, Vector3(0.02, 0.17, s.z * 0.58), Vector3(x * w * 0.37, s.y - 0.075, 0.018), STEEL, 0.25, 0)
			for zz: float in [-s.z * 0.27, s.z * 0.33]:
				_box(q, Vector3(w * 0.74, 0.17, 0.02), Vector3(0, s.y - 0.075, zz), STEEL, 0.25, 0)
			_box(q, Vector3(w * 0.74, 0.02, s.z * 0.58), Vector3(0, s.y - 0.02 - 0.0, 0.018) - Vector3(0, 0.0, 0), STEEL.darkened(0.3), 0.3, 0).position.y = s.y - 0.028
			_turned(q, [Vector2(0.03, 0), Vector2(0.03, 0.004), Vector2(0, 0.005)], Vector3(0, s.y - 0.017, 0.018), DARK, 0.3)
			tap(q, Vector3(0, s.y + 0.006, -z + 0.1))
		else:
			_box(q, Vector3(w, 0.036, s.z + 0.015), Vector3(0, s.y - 0.012, 0.006), top, 0.35, 5)
		return
	# A stove: burners with rests, knobs, and an oven with a window.
	_box(q, Vector3(w - 0.01, s.y - 0.09, s.z - 0.04), Vector3(0, (s.y - 0.09) / 2.0 + 0.06, -0.01), Color("d6dadb"), 0.35, 0)
	_box(q, Vector3(w - 0.03, 0.06, s.z - 0.1), Vector3(0, 0.03, -0.02), DARK, 0.6, 0)
	_box(q, Vector3(w - 0.004, 0.03, s.z), Vector3(0, s.y - 0.01, 0), Color("b9c0c4"), 0.25, 0)
	for x: float in [-1.0, 1.0]:
		for zz: float in [-1.0, 1.0]:
			var p := Vector3(x * w * 0.23, s.y + 0.005, zz * s.z * 0.22)
			_turned(q, [Vector2(0.075, 0), Vector2(0.075, 0.004), Vector2(0.045, 0.006), Vector2(0.045, 0.016), Vector2(0.03, 0.02), Vector2(0, 0.02)], p, DARK, 0.4, 18)
			for k in 4:
				var a := TAU * k / 4.0 + 0.4
				var d := Vector3(cos(a), 0, sin(a))
				_box(q, Vector3(0.085, 0.008, 0.008), p + d * 0.065 + Vector3(0, 0.03, 0), DARK, 0.5, 0).rotation.y = -a
	for k in 5:
		var knob := _turned(q, [Vector2(0.018, 0), Vector2(0.016, 0.02), Vector2(0, 0.022)], Vector3((k - 2) * w * 0.17, s.y - 0.075, z - 0.03), DARK, 0.4, 12)
		knob.rotation.x = PI / 2.0
	_box(q, Vector3(w - 0.05, s.y * 0.52, 0.02), Vector3(0, s.y * 0.44, z - 0.03), Color("c5cacc"), 0.3, 0)
	_box(q, Vector3(w - 0.2, s.y * 0.30, 0.006), Vector3(0, s.y * 0.43, z - 0.018), Color("15171a"), 0.08, 0)
	_rod(q, Vector3(-w * 0.38, s.y * 0.665, z + 0.012), Vector3(w * 0.38, s.y * 0.665, z + 0.012), 0.009, STEEL, 0.25)
	_box(q, Vector3(w - 0.05, s.y * 0.1, 0.018), Vector3(0, s.y * 0.12, z - 0.03), Color("c5cacc"), 0.3, 0)

static func wall_unit(q: Node3D, s: Vector3, c: Color) -> void:
	_wood(q, Vector3(s.x, s.y, s.z - 0.02), Vector3(0, s.y / 2.0, -0.01), c.darkened(0.08))
	var doors := 2 if s.x > 0.7 else 1
	for i in doors:
		var w := s.x / doors
		front(q, Vector2(w - 0.008, s.y - 0.01), Vector3((i - (doors - 1) / 2.0) * w, s.y / 2.0, s.z / 2.0 - 0.012), c, "right" if i % 2 == 0 else "left")
	_wood(q, Vector3(s.x + 0.012, 0.03, s.z + 0.02), Vector3(0, s.y + 0.012, 0), c.lightened(0.05))

static func hood(q: Node3D, w: float) -> void:
	_box(q, Vector3(w - 0.04, 0.06, 0.44), Vector3(0, 0.03, 0.03), STEEL, 0.25, 0)
	for k in 5:
		var t := k / 5.0
		_box(q, Vector3((w - 0.06) * (1.0 - t * 0.62), 0.045, 0.40 * (1.0 - t * 0.4)), Vector3(0, 0.08 + k * 0.042, 0.02 - t * 0.05), STEEL.lightened(0.05), 0.25, 0)
	_box(q, Vector3(0.24, 0.85, 0.22), Vector3(0, 0.68, -0.05), STEEL, 0.25, 0)
	for x: float in [-0.15, 0.15]:
		_box(q, Vector3(0.12, 0.004, 0.1), Vector3(x, -0.002, 0.1), Color("fff4d8"), 0.4, 0)

static func tap(n: Node3D, at: Vector3, high := 0.24) -> void:
	_turned(n, [Vector2(0.026, 0), Vector2(0.022, 0.02), Vector2(0.013, 0.03), Vector2(0.012, high * 0.7), Vector2(0, high * 0.7)], at, STEEL, 0.2)
	var last := at + Vector3(0, high * 0.68, 0)
	for k in 8:
		var a := PI * (k + 1) / 8.0
		var p := at + Vector3(0, high * 0.68 + sin(a) * 0.075, 0.075 - cos(a) * 0.075)
		_rod(n, last, p, 0.011, STEEL, 0.2)
		last = p
	_rod(n, last, last - Vector3(0, 0.03, 0), 0.012, STEEL, 0.2)
	for s: float in [-0.07, 0.07]:
		_turned(n, [Vector2(0.018, 0), Vector2(0.012, 0.03), Vector2(0.02, 0.04), Vector2(0.02, 0.05), Vector2(0, 0.055)], at + Vector3(s, 0, 0), STEEL, 0.2, 10)

static func fridge(n: Node3D, s: Vector3, c := Color("dfe3e4")) -> void:
	_box(n, Vector3(s.x, s.y - 0.05, s.z - 0.07), Vector3(0, s.y / 2.0 + 0.025, -0.035), c.darkened(0.12), 0.35, 0)
	_box(n, Vector3(s.x - 0.06, 0.06, s.z - 0.12), Vector3(0, 0.03, -0.03), DARK, 0.6, 0)
	for k: Array in [[0.06, s.y * 0.62], [s.y * 0.62 + 0.012, s.y - 0.004]]:
		cushion(n, Vector3(s.x - 0.004, k[1] - k[0], 0.066), Vector3(0, (k[0] + k[1]) / 2.0, s.z / 2.0 - 0.035), c, 0.16, 0)
	for y: Vector2 in [Vector2(s.y * 0.36, s.y * 0.58), Vector2(s.y * 0.66, s.y * 0.80)]:
		_rod(n, Vector3(-s.x * 0.40, y.x, s.z / 2.0 + 0.03), Vector3(-s.x * 0.40, y.y, s.z / 2.0 + 0.03), 0.011, STEEL, 0.2)
		for e: float in [y.x + 0.02, y.y - 0.02]:
			_rod(n, Vector3(-s.x * 0.40, e, s.z / 2.0 - 0.01), Vector3(-s.x * 0.40, e, s.z / 2.0 + 0.03), 0.008, STEEL, 0.2)
	for k in 4:  # Notes and a photo under magnets.
		var tone: Color = [Color("f4e08a"), Color("f6f2e6"), Color("bcd7e0"), Color("e3a9a0")][k]
		_box(n, Vector3(0.075, 0.075 + 0.03 * (k % 2), 0.002), Vector3(-0.05 + k * 0.095 - 0.04, s.y * (0.74 + 0.05 * (k % 2)), s.z / 2.0 + 0.001), tone, 0.9, 0).rotation.z = (k - 1.5) * 0.06

static func microwave(n: Node3D, s: Vector3) -> void:
	_box(n, s - Vector3(0, 0, 0.02), Vector3(0, s.y / 2.0, -0.01), Color("d6dadb"), 0.35, 0)
	_box(n, Vector3(s.x * 0.72, s.y * 0.86, 0.016), Vector3(-s.x * 0.12, s.y / 2.0, s.z / 2.0 - 0.006), Color("1a1c1f"), 0.1, 0)
	_rod(n, Vector3(s.x * 0.21, s.y * 0.2, s.z / 2.0 + 0.016), Vector3(s.x * 0.21, s.y * 0.8, s.z / 2.0 + 0.016), 0.006, STEEL, 0.2)
	_box(n, Vector3(s.x * 0.17, s.y * 0.16, 0.004), Vector3(s.x * 0.36, s.y * 0.78, s.z / 2.0 - 0.01), Color("2c5a4c"), 0.2, 0)
	for k in 9:
		_box(n, Vector3(0.018, 0.014, 0.006), Vector3(s.x * 0.36 + (k % 3 - 1) * 0.026, s.y * 0.55 - (k / 3) * 0.028, s.z / 2.0 - 0.008), Color("8d9499"), 0.5, 0)

# --- Bathroom ----------------------------------------------------------------

static func basin(n: Node3D, s: Vector3) -> void:
	var white := Color("f3f4f1")
	var r := minf(s.x, s.z) * 0.5
	_turned(n, [Vector2(r * 0.42, 0), Vector2(r * 0.38, 0.03), Vector2(r * 0.26, 0.2), Vector2(r * 0.28, s.y * 0.72), Vector2(r * 0.6, s.y * 0.8), Vector2(r * 0.96, s.y * 0.94), Vector2(r, s.y - 0.02), Vector2(r * 0.97, s.y), Vector2(r * 0.86, s.y), Vector2(r * 0.72, s.y - 0.06), Vector2(r * 0.3, s.y - 0.13), Vector2(0, s.y - 0.135)], Vector3(0, 0, 0.02), white, 0.15, 32)
	_box(n, Vector3(s.x * 0.8, 0.05, 0.14), Vector3(0, s.y - 0.025, -s.z / 2.0 + 0.07), white, 0.15, 0)
	tap(n, Vector3(0, s.y, -s.z / 2.0 + 0.08), 0.16)
	_turned(n, [Vector2(0.03, 0), Vector2(0.032, 0.1), Vector2(0.012, 0.115), Vector2(0.012, 0.14), Vector2(0, 0.14)], Vector3(s.x * 0.33, s.y, -s.z / 2.0 + 0.08), Color("5d9c8e"), 0.3)

static func toilet(n: Node3D, s: Vector3) -> void:
	var white := Color("f3f4f1")
	var r := s.x * 0.42
	var bowl := _turned(n, [Vector2(r * 0.62, 0), Vector2(r * 0.55, 0.05), Vector2(r * 0.55, 0.16), Vector2(r * 0.92, 0.32), Vector2(r, 0.38), Vector2(r, 0.40), Vector2(r * 0.74, 0.40), Vector2(r * 0.5, 0.27), Vector2(0, 0.24)], Vector3(0, 0, s.z * 0.12), white, 0.12, 28)
	bowl.scale = Vector3(1, 1, 1.3)
	var seat := _turned(n, [Vector2(r * 0.7, 0), Vector2(r * 1.02, 0), Vector2(r * 1.04, 0.012), Vector2(r * 0.98, 0.024), Vector2(r * 0.7, 0.022), Vector2(r * 0.7, 0)], Vector3(0, 0.402, s.z * 0.12), Color("fafaf7"), 0.2, 28)
	seat.scale = Vector3(1, 1, 1.3)
	cushion(n, Vector3(s.x * 0.92, 0.40, 0.18), Vector3(0, 0.60, -s.z / 2.0 + 0.09), white, 0.25, 0)
	cushion(n, Vector3(s.x * 0.96, 0.05, 0.2), Vector3(0, 0.81, -s.z / 2.0 + 0.1), white, 0.4, 0)
	_turned(n, [Vector2(0.022, 0), Vector2(0.02, 0.012), Vector2(0, 0.014)], Vector3(0, 0.834, -s.z / 2.0 + 0.1), STEEL, 0.2)
	var lid := cushion(n, Vector3(s.x * 0.86, 0.44, 0.03), Vector3(0, 0.64, -s.z / 2.0 + 0.21), Color("fafaf7"), 0.4, 0)
	lid.rotation.x = -0.1

static func washer(n: Node3D, s: Vector3) -> void:
	_box(n, Vector3(s.x, s.y, s.z), Vector3(0, s.y / 2.0, 0), Color("eceeec"), 0.3, 0)
	var ring := _turned(n, [Vector2(s.x * 0.24, 0), Vector2(s.x * 0.34, 0), Vector2(s.x * 0.34, 0.02), Vector2(s.x * 0.30, 0.035), Vector2(s.x * 0.25, 0.03), Vector2(s.x * 0.24, 0)], Vector3(0, s.y * 0.45, s.z / 2.0), STEEL, 0.25, 32)
	ring.rotation.x = PI / 2.0
	var glass := _turned(n, [Vector2(s.x * 0.25, 0.012), Vector2(s.x * 0.18, 0.02), Vector2(0, 0.026)], Vector3(0, s.y * 0.45, s.z / 2.0), Color("22303a"), 0.06, 32)
	glass.rotation.x = PI / 2.0
	_box(n, Vector3(s.x - 0.02, 0.1, 0.012), Vector3(0, s.y - 0.07, s.z / 2.0 + 0.004), Color("d6dadb"), 0.3, 0)
	_box(n, Vector3(s.x * 0.26, 0.07, 0.014), Vector3(-s.x * 0.32, s.y - 0.07, s.z / 2.0 + 0.008), Color("eceeec"), 0.3, 0)
	var knob := _turned(n, [Vector2(0.032, 0), Vector2(0.028, 0.022), Vector2(0, 0.024)], Vector3(0.02, s.y - 0.07, s.z / 2.0 + 0.01), STEEL, 0.2, 18)
	knob.rotation.x = PI / 2.0
	_box(n, Vector3(s.x * 0.24, 0.04, 0.012), Vector3(s.x * 0.31, s.y - 0.07, s.z / 2.0 + 0.008), Color("1d2a24"), 0.15, 0)

# --- Lamps, plants, rugs, cloth ----------------------------------------------

static func table_lamp(n: Node3D, s: Vector3, shade := Color("fff0cf")) -> void:
	var h := s.y
	_turned(n, [Vector2(s.x * 0.24, 0), Vector2(s.x * 0.24, h * 0.03), Vector2(s.x * 0.08, h * 0.07), Vector2(s.x * 0.2, h * 0.24), Vector2(s.x * 0.17, h * 0.36), Vector2(s.x * 0.05, h * 0.47), Vector2(s.x * 0.05, h * 0.6), Vector2(0, h * 0.6)], Vector3.ZERO, Color("3f6f7a"), 0.25, 20)
	var m := Kit.mat(shade, 0.85, false, 0.5)
	Kit.put(n, Kit.lathe([Vector2(s.x * 0.5, h * 0.52), Vector2(s.x * 0.32, h), Vector2(s.x * 0.31, h), Vector2(s.x * 0.49, h * 0.52)], 24), m)
	for y: Vector2 in [Vector2(s.x * 0.505, h * 0.52), Vector2(s.x * 0.325, h * 0.985)]:
		_turned(n, [Vector2(y.x, y.y), Vector2(y.x + 0.003, y.y + 0.008), Vector2(y.x, y.y + 0.012)], Vector3.ZERO, BRASS, 0.4, 24)

static func floor_lamp(n: Node3D, high: float) -> void:
	_turned(n, [Vector2(0.15, 0), Vector2(0.15, 0.015), Vector2(0.04, 0.04), Vector2(0.012, 0.06), Vector2(0.012, high - 0.3), Vector2(0, high - 0.3)], Vector3.ZERO, BRASS, 0.3, 20)
	Kit.put(n, Kit.lathe([Vector2(0.21, high - 0.38), Vector2(0.13, high), Vector2(0.125, high), Vector2(0.205, high - 0.38)], 24), Kit.mat(Color("fff0cf"), 0.85, false, 0.5))

## A lamp hanging from the ceiling. `n` stands at the ceiling. "lantern" is brass with holes, "shade" a plain cone, "crown" has arms.
static func pendant(n: Node3D, drop: float, kind: String) -> void:
	_turned(n, [Vector2(0.0, -0.05), Vector2(0.03, -0.045), Vector2(0.06, -0.015), Vector2(0.065, 0.0)], Vector3.ZERO, BRASS, 0.35, 18)
	_rod(n, Vector3(0, -drop, 0), Vector3(0, -0.03, 0), 0.006, BRASS)
	var glow := Kit.mat(Color("fff0cf"), 0.5, false, 1.4)
	match kind:
		"lantern":
			Kit.put(n, Kit.lathe([Vector2(0, -0.34), Vector2(0.09, -0.32), Vector2(0.15, -0.2), Vector2(0.15, -0.08), Vector2(0.05, 0.0), Vector2(0, 0)], 16), glow, Vector3(0, -drop, 0))
			for i in 8:
				var a := TAU * i / 8.0
				var last := Vector3(cos(a) * 0.02, -0.36, sin(a) * 0.02)
				for q: Vector2 in [Vector2(0.098, -0.325), Vector2(0.16, -0.2), Vector2(0.16, -0.08), Vector2(0.055, 0.005), Vector2(0.015, 0.05)]:
					var p := Vector3(cos(a) * q.x, q.y, sin(a) * q.x)
					_rod(n, last + Vector3(0, -drop, 0), p + Vector3(0, -drop, 0), 0.006, BRASS)
					last = p
			for y: Vector2 in [Vector2(0.16, -0.2), Vector2(0.16, -0.08), Vector2(0.16, -0.14)]:
				_turned(n, [Vector2(y.x - 0.004, y.y - 0.008), Vector2(y.x + 0.006, y.y), Vector2(y.x - 0.004, y.y + 0.008)], Vector3(0, -drop, 0), BRASS, 0.35, 20)
			_turned(n, [Vector2(0, -0.44), Vector2(0.018, -0.41), Vector2(0.008, -0.38), Vector2(0.03, -0.35), Vector2(0, -0.34)], Vector3(0, -drop, 0), BRASS, 0.35)
		"crown":
			_turned(n, [Vector2(0, -0.12), Vector2(0.03, -0.1), Vector2(0.05, -0.04), Vector2(0.02, 0.02), Vector2(0.03, 0.08), Vector2(0, 0.12)], Vector3(0, -drop, 0), BRASS, 0.3)
			for i in 6:
				var a := TAU * i / 6.0
				var d := Vector3(cos(a), 0, sin(a))
				var last := Vector3(0, -drop - 0.03, 0)
				for k in 6:
					var t := (k + 1) / 6.0
					var p := d * 0.34 * t + Vector3(0, -drop - 0.03 - sin(t * PI) * 0.09 + t * 0.04, 0)
					_rod(n, last, p, 0.008, BRASS)
					last = p
				_turned(n, [Vector2(0.03, 0), Vector2(0.035, 0.012), Vector2(0.012, 0.016), Vector2(0.012, 0.06), Vector2(0, 0.06)], last, BRASS, 0.3)
				Kit.put(n, Kit.lathe([Vector2(0.02, 0.06), Vector2(0.045, 0.09), Vector2(0.05, 0.14), Vector2(0, 0.17)], 14), glow, last)
		_:
			Kit.put(n, Kit.lathe([Vector2(0.21, -0.2), Vector2(0.06, 0.0), Vector2(0.03, 0.03), Vector2(0, 0.03)], 26), Kit.mat(Color("2f5d57"), 0.4), Vector3(0, -drop, 0))
			Kit.put(n, Kit.lathe([Vector2(0, -0.19), Vector2(0.2, -0.19), Vector2(0.06, -0.01), Vector2(0, -0.01)], 26), glow, Vector3(0, -drop, 0))

static func pot_plant(n: Node3D, high: float, r: float, pot := Color("b5653f")) -> void:
	var h := high * 0.36
	if high > 0.6:
		Kit.block(n, Vector3(r * 2.7, high * 0.8, r * 2.7), Vector3(0, high * 0.4, 0))
	_turned(n, [Vector2(r * 0.62, 0), Vector2(r * 0.70, h * 0.08), Vector2(r * 0.94, h * 0.78), Vector2(r * 1.06, h * 0.80), Vector2(r * 1.06, h), Vector2(r * 0.92, h), Vector2(r * 0.9, h * 0.88), Vector2(0, h * 0.88)], Vector3.ZERO, pot, 0.75, 22)
	_turned(n, [Vector2(r * 0.8, 0), Vector2(r * 0.95, 0.02), Vector2(r * 0.9, 0.022), Vector2(0, 0.012)], Vector3.ZERO, pot.darkened(0.1), 0.75, 22)
	var flora: GDScript = load("res://scripts/world/flora.gd")
	flora.still(flora.bush(n, Vector3(0, h + (high - h) * 0.5, 0), Vector3(r * 1.35, (high - h) * 0.52, r * 1.35)))

static func vase(n: Node3D, at: Vector3, high: float, c: Color, flowers := true) -> void:
	_turned(n, [Vector2(high * 0.18, 0), Vector2(high * 0.30, high * 0.25), Vector2(high * 0.32, high * 0.45), Vector2(high * 0.14, high * 0.8), Vector2(high * 0.19, high), Vector2(high * 0.15, high * 0.98), Vector2(0, high * 0.8)], at, c, 0.25, 22)
	if flowers:
		for i in 9:
			var a := i * 2.4
			var tip := at + Vector3(cos(a) * high * (0.2 + 0.05 * (i % 3)), high * (1.6 + 0.14 * (i % 4)), sin(a) * high * (0.2 + 0.05 * (i % 3)))
			_rod(n, at + Vector3(0, high * 0.9, 0), tip, 0.003, Color("4f7a3a"), 0.8)
			Kit.blob(n, tip, Vector3.ONE * high * 0.10, Kit.mat([Color("d9668a"), Color("f2ead8"), Color("e3b23c")][i % 3], 0.8), 8, 0.25)

## A woven carpet: a border, rows of diamonds and stars, a medal in the middle and a fringe at both ends (along X).
static func rug(n: Node3D, size: Vector2, field: Color, band: Color) -> void:
	var light := Color("e9dcc0")
	var y := [0.006]
	var lay := func(s: Vector2, at: Vector2, c: Color, turn := 0.0) -> void:
		y[0] += 0.0004
		var mi := _box(n, Vector3(s.x, 0.004, s.y), Vector3(at.x, y[0], at.y), c, 0.95, 8)
		mi.rotation.y = turn
	lay.call(size, Vector2.ZERO, band)
	lay.call(size - Vector2(0.10, 0.10), Vector2.ZERO, light)
	lay.call(size - Vector2(0.13, 0.13), Vector2.ZERO, band.darkened(0.2))
	lay.call(size - Vector2(0.44, 0.44), Vector2.ZERO, light)
	lay.call(size - Vector2(0.48, 0.48), Vector2.ZERO, field)
	y[0] += 0.0006
	for side in 2:
		var long := size.x - 0.3 if side == 0 else size.y - 0.3
		var count := maxi(2, int(long / 0.17))
		for i in count:
			var p := (i - (count - 1) / 2.0) * long / count
			for s: float in [-1.0, 1.0]:
				var at := Vector2(p, s * (size.y / 2.0 - 0.145)) if side == 0 else Vector2(s * (size.x / 2.0 - 0.145), p)
				_box(n, Vector3(0.062, 0.004, 0.062), Vector3(at.x, y[0], at.y), light if i % 2 == 0 else field.lightened(0.25), 0.95, 0).rotation.y = PI / 4.0
	# Small flowers all over the field.
	var cols := maxi(1, int((size.x - 0.7) / 0.34))
	var rows := maxi(1, int((size.y - 0.7) / 0.34))
	for i in cols:
		for k in rows:
			var at := Vector2((i - (cols - 1) / 2.0) * (size.x - 0.6) / cols, (k - (rows - 1) / 2.0) * (size.y - 0.6) / rows)
			_box(n, Vector3(0.10, 0.004, 0.10), Vector3(at.x, y[0] + 0.0003, at.y), field.darkened(0.28) if (i + k) % 2 == 0 else field.lightened(0.14), 0.95, 0).rotation.y = PI / 4.0
			_box(n, Vector3(0.036, 0.004, 0.036), Vector3(at.x, y[0] + 0.0008, at.y), light if (i + k) % 2 == 0 else band, 0.95, 0)
	var small := minf(size.x, size.y)
	for k in 5:
		lay.call(Vector2.ONE * small * (0.36 - k * 0.07), Vector2.ZERO, [band.darkened(0.2), light, field.darkened(0.25), light, band][k], PI / 4.0 if k % 2 == 0 else 0.0)
	for s: float in [-1.0, 1.0]:
		for t: float in [-1.0, 1.0]:
			lay.call(Vector2(small, small) * 0.09, Vector2(s * (size.x / 2.0 - 0.36), t * (size.y / 2.0 - 0.36)), light, PI / 4.0)
			lay.call(Vector2(small, small) * 0.055, Vector2(s * (size.x / 2.0 - 0.36), t * (size.y / 2.0 - 0.36)), band, PI / 4.0)
		var threads := int(size.y / 0.045)
		for i in threads:
			_box(n, Vector3(0.07, 0.003, 0.012), Vector3(s * (size.x / 2.0 + 0.03), 0.005, -size.y / 2.0 + 0.045 * (i + 0.5)), light, 0.95, 0).rotation.y = sin(i * 3.7) * 0.25

## A curtain that hangs in folds from a rod. `at` is the middle of the rod, the cloth hangs `high` down, `open` parts it.
static func curtains(n: Node3D, wide: float, high: float, c: Color, open := 0.62) -> void:
	_rod(n, Vector3(-wide / 2.0 - 0.14, 0, 0.07), Vector3(wide / 2.0 + 0.14, 0, 0.07), 0.013, BRASS, 0.35)
	for s: float in [-1.0, 1.0]:
		Kit.blob(n, Vector3(s * (wide / 2.0 + 0.16), 0, 0.07), Vector3.ONE * 0.028, Kit.mat(BRASS, 0.35), 10)
		_rod(n, Vector3(s * (wide / 2.0 + 0.06), 0, 0), Vector3(s * (wide / 2.0 + 0.06), 0, 0.07), 0.009, BRASS, 0.35)
		var broad := wide / 2.0 * (1.0 - open) + 0.10
		var cuts := 26
		var rows := 7
		var t := PackedVector3Array()
		var normals := PackedVector3Array()
		var at := func(i: int, k: int) -> Vector3:
			var u := float(i) / cuts
			var v := float(k) / rows
			var waist := 1.0 - 0.34 * exp(-pow((v - 0.62) / 0.16, 2.0))  # Held by a band.
			return Vector3(s * (wide / 2.0 + 0.10 - u * broad * waist), -v * high, 0.07 + sin(u * TAU * 5.0) * 0.028 * (0.6 + 0.5 * v))
		var lean := func(i: int, k: int) -> Vector3:
			var a: Vector3 = at.call(maxi(i - 1, 0), k)
			var b: Vector3 = at.call(mini(i + 1, cuts), k)
			return Vector3(-(b.z - a.z), 0, b.x - a.x).normalized() * signf(b.x - a.x)
		for i in cuts:
			for k in rows:
				var p := [at.call(i, k), at.call(i + 1, k), at.call(i + 1, k + 1), at.call(i, k + 1)]
				var q := [lean.call(i, k), lean.call(i + 1, k), lean.call(i + 1, k + 1), lean.call(i, k + 1)]
				var order := [0, 1, 2, 0, 2, 3]
				if ((p[2] as Vector3) - p[0]).cross((p[1] as Vector3) - p[0]).z < 0.0:
					order.reverse()
				for e: int in order:
					t.append(p[e])
					normals.append(q[e])
		Kit.put(n, Kit.shaped(t, normals), Kit.mat(c, 0.95)).set_meta("skin", 8)
		for i in 6:
			var ring := _turned(n, [Vector2(0.014, -0.004), Vector2(0.022, 0), Vector2(0.014, 0.004)], Vector3(s * (wide / 2.0 + 0.08 - i / 5.0 * (broad - 0.03)), 0, 0.07), BRASS, 0.35, 10)
			ring.rotation.z = PI / 2.0

## A picture in a moulded frame: "hills", "sea", "flowers" or "pattern". Hangs flat against the wall behind it.
static func picture(n: Node3D, size: Vector2, kind: String, wood := WALNUT) -> void:
	for k in 2:
		var b := 0.05 - k * 0.022
		var out := 0.018 + k * 0.012
		var s := size + Vector2.ONE * (0.10 - k * 0.022)
		for e: float in [-1.0, 1.0]:
			_wood(n, Vector3(b, s.y, out), Vector3(e * (s.x - b) / 2.0, 0, out / 2.0), wood.lightened(k * 0.12))
			_wood(n, Vector3(s.x - b * 2.0, b, out), Vector3(0, e * (s.y - b) / 2.0, out / 2.0), wood.lightened(k * 0.12))
	var z := [0.004]
	var sheet := func(poly: PackedVector2Array, c: Color) -> void:
		z[0] += 0.0012
		var t := PackedVector3Array()
		var idx := Geometry2D.triangulate_polygon(poly)
		for i in range(0, idx.size(), 3):
			var q := [poly[idx[i]], poly[idx[i + 1]], poly[idx[i + 2]]]
			if (q[1] - q[0]).cross(q[2] - q[0]) > 0.0:
				q.reverse()
			for p: Vector2 in q:
				t.append(Vector3(p.x * size.x, p.y * size.y, z[0]))
		Kit.put(n, Kit.faceted(t), Kit.mat(c, 0.85)).set_meta("skin", 0)
	var square := PackedVector2Array([Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)])
	var ridge := func(base: float, tall: float, seed_: float) -> PackedVector2Array:
		var out := PackedVector2Array([Vector2(0.5, -0.5), Vector2(-0.5, -0.5)])
		for i in 25:
			var x := i / 24.0 - 0.5
			out.append(Vector2(x, base + tall * (sin(x * 7.0 + seed_) * 0.5 + sin(x * 17.0 + seed_ * 2.0) * 0.18)))
		return out
	match kind:
		"sea":
			sheet.call(square, Color("f0c9a0"))
			sheet.call(PackedVector2Array([Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.0), Vector2(-0.5, 0.0)]), Color("3f7f97"))
			for i in 6:
				var y := -0.05 - i * 0.075
				sheet.call(PackedVector2Array([Vector2(-0.42 + i * 0.05, y), Vector2(0.1 + i * 0.05, y + 0.008), Vector2(-0.1 + i * 0.06, y + 0.02)]), Color("a9d3d9"))
			sheet.call(PackedVector2Array([Vector2(0.05, -0.02), Vector2(0.27, -0.02), Vector2(0.22, -0.09), Vector2(0.09, -0.09)]), Color("6f4d34"))
			sheet.call(PackedVector2Array([Vector2(0.15, 0.0), Vector2(0.27, 0.0), Vector2(0.15, 0.32)]), Color("f6f0e2"))
		"flowers":
			sheet.call(square, Color("e6dcc6"))
			for i in 9:
				var a := i * 2.4
				var p := Vector2(cos(a) * 0.2, 0.12 + sin(a) * 0.2)
				sheet.call(PackedVector2Array([Vector2(-0.008, -0.2), Vector2(0.008, -0.2), p + Vector2(0.008, 0), p - Vector2(0.008, 0)]), Color("5d8344"))
				var petals := PackedVector2Array()
				for k in 20:
					petals.append(p + Vector2(cos(TAU * k / 20.0), sin(TAU * k / 20.0)) * (0.075 + 0.018 * sin(k * TAU / 4.0)))
				sheet.call(petals, [Color("c2506a"), Color("e0a23a"), Color("f7f2e4"), Color("7a6aa8")][i % 4])
			sheet.call(PackedVector2Array([Vector2(-0.12, -0.14), Vector2(-0.16, -0.3), Vector2(-0.09, -0.42), Vector2(0.09, -0.42), Vector2(0.16, -0.3), Vector2(0.12, -0.14)]), Color("3f6f8c"))
		"pattern":  # Eight-pointed stars.
			sheet.call(square, Color("1f4a5a"))
			var cols := maxi(1, roundi(size.x / size.y * 2.0))
			for i in cols:
				for k in 2:
					var mid := Vector2((i + 0.5) / cols - 0.5, (k + 0.5) / 2.0 - 0.5)
					for ring: Array in [[0.46, Color("d9b65a")], [0.36, Color("2f7d6b")], [0.2, Color("efe6cf")]]:
						var star := PackedVector2Array()
						for e in 16:
							var r: float = ring[0] * (1.0 if e % 2 == 0 else 0.74)
							star.append(mid + Vector2(cos(TAU * e / 16.0) * r / cols, sin(TAU * e / 16.0) * r / 2.0))
						sheet.call(star, ring[1])
		_:
			sheet.call(square, Color("a9cfe0"))
			sheet.call(PackedVector2Array([Vector2(-0.5, -0.1), Vector2(0.5, -0.1), Vector2(0.5, 0.18), Vector2(-0.5, 0.1)]), Color("e6d3b0"))
			sheet.call(ridge.call(0.05, 0.22, 1.0), Color("7f9db0"))
			sheet.call(ridge.call(-0.08, 0.16, 3.2), Color("6f8f6a"))
			sheet.call(ridge.call(-0.24, 0.12, 5.1), Color("4f7340"))
			for i in 5:
				var x := -0.36 + i * 0.17
				sheet.call(PackedVector2Array([Vector2(x - 0.03, -0.28), Vector2(x + 0.03, -0.28), Vector2(x, -0.05 + 0.03 * (i % 2))]), Color("33522f"))

static func radio(n: Node3D, s: Vector3) -> void:
	_wood(n, s, Vector3(0, s.y / 2.0, 0), WALNUT)
	for i in 9:
		_box(n, Vector3(s.x * 0.5, 0.005, 0.004), Vector3(-s.x * 0.18, s.y * (0.18 + i * 0.075), s.z / 2.0 + 0.002), Color("d9c9a5"), 0.8, 0)
	_box(n, Vector3(s.x * 0.3, s.y * 0.3, 0.006), Vector3(s.x * 0.28, s.y * 0.68, s.z / 2.0 + 0.002), Color("f0e2b8"), 0.4, 0)
	for x: float in [0.2, 0.36]:
		var k := _turned(n, [Vector2(0.02, 0), Vector2(0.017, 0.016), Vector2(0, 0.018)], Vector3(s.x * x, s.y * 0.28, s.z / 2.0), BRASS, 0.3, 14)
		k.rotation.x = PI / 2.0
	_rod(n, Vector3(s.x * 0.4, s.y, -s.z * 0.3), Vector3(s.x * 0.62, s.y * 2.1, -s.z * 0.3), 0.003, STEEL, 0.2)

static func coat_rack(n: Node3D, high: float) -> void:
	_turned(n, [Vector2(0.03, 0.1), Vector2(0.024, 0.3), Vector2(0.03, high * 0.5), Vector2(0.022, high * 0.52), Vector2(0.02, high - 0.08), Vector2(0.035, high - 0.05), Vector2(0, high)], Vector3.ZERO, WALNUT)
	for i in 4:
		var a := TAU * i / 4.0
		var d := Vector3(cos(a), 0, sin(a))
		_rod(n, Vector3(0, 0.22, 0), d * 0.24, 0.016, WALNUT, 0.6)
		_rod(n, Vector3(0, high - 0.16, 0), d * 0.13 + Vector3(0, high - 0.08, 0), 0.011, WALNUT, 0.6)
		_rod(n, d * 0.13 + Vector3(0, high - 0.08, 0), d * 0.15 + Vector3(0, high - 0.02, 0), 0.011, WALNUT, 0.6)
	cushion(n, Vector3(0.26, 0.86, 0.16), Vector3(0.13, high - 0.60, 0.02), Color("4a5a6b"), 0.44)
	cushion(n, Vector3(0.09, 0.62, 0.10), Vector3(0.27, high - 0.55, 0.04), Color("445364"), 0.45)
	Kit.put(n, Kit.lathe([Vector2(0.1, 0), Vector2(0.11, 0.02), Vector2(0.095, 0.07), Vector2(0.04, 0.11), Vector2(0, 0.115)], 18), Kit.mat(Color("8c3b3b"), 0.95), Vector3(-0.14, high - 0.06, 0))

static func bin(n: Node3D, high: float, r: float) -> void:
	_turned(n, [Vector2(r * 0.86, 0), Vector2(r, high * 0.86), Vector2(r * 1.04, high * 0.87), Vector2(r * 1.04, high * 0.9), Vector2(r * 0.8, high * 0.98), Vector2(0, high)], Vector3.ZERO, STEEL, 0.3, 24)
	_box(n, Vector3(r * 0.5, 0.014, r * 0.5), Vector3(0, 0.03, r * 1.05), DARK, 0.5, 0)

static func toaster(n: Node3D, s: Vector3) -> void:
	cushion(n, Vector3(s.x, s.y, s.z), Vector3(0, s.y / 2.0 + 0.008, 0), Color("b8423a"), 0.35, 0)
	for z: float in [-0.028, 0.028]:
		_box(n, Vector3(s.x * 0.66, 0.006, 0.022), Vector3(0, s.y + 0.007, z), DARK, 0.5, 0)
	_box(n, Vector3(0.014, 0.016, 0.034), Vector3(s.x / 2.0 + 0.004, s.y * 0.66, 0), DARK, 0.4, 0)

static func speaker(n: Node3D, s: Vector3) -> void:
	_wood(n, s, Vector3(0, s.y / 2.0, 0), WALNUT.darkened(0.3))
	for k: Vector2 in [Vector2(0.74, 0.22), Vector2(0.48, 0.38), Vector2(0.22, 0.38)]:
		var c := _turned(n, [Vector2(s.x * k.y, 0.0), Vector2(s.x * k.y * 0.94, 0.012), Vector2(s.x * k.y * 0.8, 0.008), Vector2(s.x * k.y * 0.3, -0.004), Vector2(0, 0.008)], Vector3(0, s.y * k.x, s.z / 2.0), DARK, 0.5, 22)
		c.rotation.x = PI / 2.0

# --- Rooms -------------------------------------------------------------------

## Skirting, a moulding under the ceiling, and on it beams, coffers or a rose. The door is a gap in the +Z wall round x = `door`.
static func shell(n: Node3D, hw: float, hd: float, high: float, tone: Color, door: Vector2, luck: int, base := 0.03) -> void:
	var white := Color("f3eee4")
	var t := 0.13  # Half the wall, where its inside begins.
	var wood := luck % 3 == 1
	var skirt := WALNUT if wood else white
	for s: float in [-1.0, 1.0]:
		_box(n, Vector3(0.018, 0.11, hd * 2.0 - 0.28), Vector3(s * (hw - t - 0.009), base + 0.055, 0), skirt, 0.6, 0)
		for k in 3:
			_box(n, Vector3(0.03 + k * 0.032, 0.028, hd * 2.0 - 0.26), Vector3(s * (hw - t - (0.03 + k * 0.032) / 2.0), high - 0.075 + k * 0.027, 0), white, 0.8, 0)
			_box(n, Vector3(hw * 2.0 - 0.26, 0.028, 0.03 + k * 0.032), Vector3(0, high - 0.075 + k * 0.027, s * (hd - t - (0.03 + k * 0.032) / 2.0)), white, 0.8, 0)
	_box(n, Vector3(hw * 2.0 - 0.28, 0.11, 0.018), Vector3(0, base + 0.055, -hd + t + 0.009), skirt, 0.6, 0)
	for part: Vector2 in [Vector2(-hw + t, door.x - door.y / 2.0), Vector2(door.x + door.y / 2.0, hw - t)]:
		if part.y - part.x > 0.1:
			_box(n, Vector3(part.y - part.x, 0.11, 0.018), Vector3((part.x + part.y) / 2.0, base + 0.055, hd - t - 0.009), skirt, 0.6, 0)
	match luck % 3:
		0:  # A rose round the lamp.
			_turned(n, [Vector2(0.0, -0.035), Vector2(0.12, -0.035), Vector2(0.16, -0.02), Vector2(0.26, -0.026), Vector2(0.3, -0.012), Vector2(0.42, -0.016), Vector2(0.45, 0.0)], Vector3(0, high, 0), white, 0.8, 36)
		1:
			var count := maxi(2, int(hd * 2.0 / 1.5))
			for i in count:
				_wood(n, Vector3(hw * 2.0 - 0.26, 0.16, 0.14), Vector3(0, high - 0.08, -hd + hd * 2.0 * (i + 0.5) / count), WALNUT)
		2:
			var cols := maxi(1, int(hw * 2.0 / 2.0))
			var rows := maxi(1, int(hd * 2.0 / 2.0))
			for i in cols - 1:
				_box(n, Vector3(0.1, 0.05, hd * 2.0 - 0.3), Vector3(-hw + hw * 2.0 * (i + 1) / cols, high - 0.025, 0), white, 0.8, 0)
			for k in rows - 1:
				_box(n, Vector3(hw * 2.0 - 0.3, 0.05, 0.1), Vector3(0, high - 0.026, -hd + hd * 2.0 * (k + 1) / rows), white, 0.8, 0)
	# A rail at the height of a chair, with panels under it.
	if luck % 4 == 0:
		for s: float in [-1.0, 1.0]:
			_box(n, Vector3(0.026, 0.045, hd * 2.0 - 0.28), Vector3(s * (hw - t - 0.013), 0.95, 0), skirt, 0.6, 0)
			var count := maxi(1, int((hd * 2.0 - 0.4) / 0.9))
			for i in count:
				var z := (i - (count - 1) / 2.0) * (hd * 2.0 - 0.4) / count
				var w := (hd * 2.0 - 0.4) / count - 0.16
				for e: float in [-1.0, 1.0]:
					_box(n, Vector3(0.012, 0.025, w), Vector3(s * (hw - t - 0.006), 0.53 + e * 0.3, z), skirt, 0.6, 0)
					_box(n, Vector3(0.012, 0.6, 0.025), Vector3(s * (hw - t - 0.006), 0.53, z + e * w / 2.0), skirt, 0.6, 0)

## A shop counter: panels in front, a stone top with a round edge, a till, a bell and a pot of pens.
static func counter(n: Node3D, wide: float, tone: Color, bare := false) -> void:
	var c := tone.lerp(Color("8a6748"), 0.6)
	_wood(n, Vector3(wide - 0.04, 0.07, 0.52), Vector3(0, 0.035, 0), c.darkened(0.35))
	_wood(n, Vector3(wide, 0.86, 0.56), Vector3(0, 0.5, 0), c.darkened(0.08))
	var count := maxi(1, roundi(wide / 0.62))
	for i in count:
		front(n, Vector2(wide / count - 0.03, 0.76), Vector3((i - (count - 1) / 2.0) * wide / count, 0.49, 0.29), c, "")
	for x: float in [-1.0, 1.0]:
		_wood(n, Vector3(0.06, 0.84, 0.06), Vector3(x * (wide / 2.0 - 0.02), 0.5, 0.28), c.lightened(0.05))
	_box(n, Vector3(wide + 0.12, 0.045, 0.72), Vector3(0, 0.985, 0.01), Color("d9cfbd"), 0.35, 5)
	_wood(n, Vector3(wide + 0.06, 0.03, 0.65), Vector3(0, 0.948, 0.01), c.lightened(0.05))
	var x := wide * 0.30
	# The till, its screen turned to the keeper.
	_box(n, Vector3(0.32, 0.09, 0.30), Vector3(x, 1.052, -0.05), DARK, 0.45, 0)
	_box(n, Vector3(0.26, 0.004, 0.13), Vector3(x, 1.099, -0.1), Color("555c62"), 0.5, 0)
	for k in 12:
		_box(n, Vector3(0.017, 0.008, 0.02), Vector3(x - 0.07 + (k % 6) * 0.028, 1.103, -0.12 + (k / 6) * 0.04), Color("c9ced2"), 0.5, 0)
	_rod(n, Vector3(x, 1.09, 0.05), Vector3(x, 1.20, 0.05), 0.014, DARK)
	_box(n, Vector3(0.30, 0.20, 0.02), Vector3(x, 1.29, 0.05), DARK, 0.3, 0).rotation.x = 0.2
	_box(n, Vector3(0.12, 0.05, 0.012), Vector3(x, 1.27, 0.068), Color("5fc48f"), 0.4, 0).rotation.x = 0.2
	if bare:
		return
	_turned(n, [Vector2(0.045, 0), Vector2(0.045, 0.008), Vector2(0.038, 0.012), Vector2(0.032, 0.034), Vector2(0.008, 0.044), Vector2(0.008, 0.054), Vector2(0, 0.056)], Vector3(-wide * 0.12, 1.008, 0.16), BRASS, 0.2, 18)
	_turned(n, [Vector2(0.032, 0), Vector2(0.034, 0.09), Vector2(0.028, 0.09), Vector2(0, 0.02)], Vector3(-wide * 0.36, 1.008, 0.1), Color("3f6f8c"), 0.4, 14)
	for k in 4:
		_rod(n, Vector3(-wide * 0.36, 1.03, 0.1), Vector3(-wide * 0.36 + cos(k * 1.7) * 0.03, 1.15, 0.1 + sin(k * 1.7) * 0.03), 0.004, [Color("c23b2e"), Color("33506e"), DARK, Color("d9a441")][k], 0.5)
	_box(n, Vector3(0.2, 0.012, 0.28), Vector3(-wide * 0.24, 1.014, -0.05), Color("7c2f3d"), 0.8, 0)
	_box(n, Vector3(0.185, 0.014, 0.265), Vector3(-wide * 0.24, 1.016, -0.05), Color("f6f2e6"), 0.9, 0)

## A computer with its keyboard, on a table top at the origin. The user sits at -Z of it.
static func computer(n: Node3D) -> void:
	_turned(n, [Vector2(0.11, 0), Vector2(0.11, 0.008), Vector2(0.02, 0.016), Vector2(0.016, 0.16), Vector2(0, 0.16)], Vector3(0, 0, 0.12), DARK, 0.4, 20)
	_box(n, Vector3(0.56, 0.34, 0.022), Vector3(0, 0.31, 0.12), DARK, 0.35, 0)
	Kit.put(n, Kit.cuboid(Vector3(0.52, 0.30, 0.004)), Kit.mat(Color("5c93b0"), 0.3, false, 0.5), Vector3(0, 0.312, 0.108))
	_box(n, Vector3(0.42, 0.014, 0.14), Vector3(0, 0.008, -0.14), Color("2f3439"), 0.5, 0)
	for k in 40:
		_box(n, Vector3(0.032, 0.006, 0.024), Vector3(-0.18 + (k % 10) * 0.04, 0.017, -0.185 + (k / 10) * 0.03), Color("4a5056"), 0.5, 0)
	cushion(n, Vector3(0.06, 0.03, 0.1), Vector3(-0.28, 0.015, -0.14), DARK, 0.45, 0)

## Jars, tins, boxes and bottles between x0 and x1 on a shelf at height y.
static func jars(n: Node3D, x0: float, x1: float, y: float, luck: RandomNumberGenerator, tones: Array) -> void:
	var x := x0
	while x < x1 - 0.12:
		var c: Color = tones[luck.randi() % tones.size()]
		var kind := luck.randi() % 4
		var many := luck.randi_range(2, 4)
		for i in many:
			if x > x1 - 0.12:
				return
			for z: float in [0.09, -0.07]:
				var p := Vector3(x + 0.055, y, z)
				match kind:
					0: _turned(n, [Vector2(0.045, 0), Vector2(0.05, 0.02), Vector2(0.05, 0.13), Vector2(0.036, 0.155), Vector2(0.036, 0.165), Vector2(0, 0.165)], p, c, 0.2, 14)
					1:
						_turned(n, [Vector2(0.045, 0), Vector2(0.047, 0.004), Vector2(0.044, 0.01), Vector2(0.044, 0.11), Vector2(0.047, 0.116), Vector2(0.045, 0.12), Vector2(0, 0.118)], p, STEEL, 0.3, 14)
						_turned(n, [Vector2(0.0452, 0.016), Vector2(0.0452, 0.104)], p, c, 0.7, 14)
					2:
						_turned(n, [Vector2(0.036, 0), Vector2(0.038, 0.14), Vector2(0.014, 0.2), Vector2(0.014, 0.25), Vector2(0, 0.25)], p, c, 0.15, 14)
						_turned(n, [Vector2(0.0385, 0.04), Vector2(0.0385, 0.11)], p, CREAM, 0.8, 14)
						_turned(n, [Vector2(0.017, 0.24), Vector2(0.017, 0.265), Vector2(0, 0.265)], p, BRASS, 0.4, 10)
					_:
						_box(n, Vector3(0.09, 0.2, 0.055), p + Vector3(0, 0.1, 0), c, 0.8, 0)
						_box(n, Vector3(0.07, 0.07, 0.057), p + Vector3(0, 0.12, 0), CREAM, 0.8, 0)
			if kind == 0:
				for z: float in [0.09, -0.07]:
					_turned(n, [Vector2(0.041, 0.163), Vector2(0.041, 0.185), Vector2(0, 0.187)], Vector3(x + 0.055, y, z), BRASS, 0.35, 14)
			x += 0.112
		x += 0.05

## An open wall unit with four shelves 0.52 apart, the lowest at 0.1, for goods. Its back is at -Z.
static func rack(n: Node3D, long: float, wood: Color) -> void:
	_wood(n, Vector3(long, 2.08, 0.02), Vector3(0, 1.04, -0.205), wood.darkened(0.25))
	var bays := maxi(1, int(long / 1.1))
	for i in bays + 1:
		_wood(n, Vector3(0.035, 2.1, 0.42), Vector3(-long / 2.0 + 0.018 + i * (long - 0.036) / bays, 1.05, 0), wood.darkened(0.08))
	for y in 4:
		_wood(n, Vector3(long - 0.03, 0.028, 0.40), Vector3(0, 0.106 + y * 0.52 - 0.004, 0), wood)
		_box(n, Vector3(long - 0.04, 0.035, 0.008), Vector3(0, 0.10 + y * 0.52, 0.206), Color("f1ead2"), 0.6, 0)
		for i in bays * 2:
			_box(n, Vector3(0.09, 0.028, 0.003), Vector3(-long / 2.0 + long * (i + 0.5) / (bays * 2), 0.10 + y * 0.52, 0.212), Color("c23b2e") if (i + y) % 3 == 0 else Color("fbfaf4"), 0.7, 0)
	_wood(n, Vector3(long - 0.02, 0.09, 0.38), Vector3(0, 0.045, 0), wood.darkened(0.35))
	for k in 3:
		_wood(n, Vector3(long + 0.02 + k * 0.025, 0.024, 0.44 + k * 0.02), Vector3(0, 2.11 + k * 0.024, 0), wood.lightened(0.05))

## A bed on wheels for a sick person: 2 m long along X, the head at +X when `s` is 1.
static func sick_bed(n: Node3D, s: float, tone: Color) -> void:
	for z: float in [-0.44, 0.44]:
		_rod(n, Vector3(-1.0, 0.44, z), Vector3(1.0, 0.44, z), 0.02, STEEL, 0.3)
		_rod(n, Vector3(-s * 0.1, 0.78, z), Vector3(s * 0.75, 0.78, z), 0.014, STEEL, 0.3)
		for k in 5:
			_rod(n, Vector3(s * (-0.1 + k * 0.212), 0.45, z), Vector3(s * (-0.1 + k * 0.212), 0.78, z), 0.009, STEEL, 0.3)
	for x: float in [-0.9, 0.9]:
		_rod(n, Vector3(x, 0.42, -0.44), Vector3(x, 0.42, 0.44), 0.018, STEEL, 0.3)
		for z: float in [-0.4, 0.4]:
			_rod(n, Vector3(x, 0.10, z), Vector3(x, 0.44, z), 0.02, STEEL, 0.3)
			var wheel := _turned(n, [Vector2(0.03, -0.015), Vector2(0.055, -0.015), Vector2(0.06, 0), Vector2(0.055, 0.015), Vector2(0, 0.015)], Vector3(x, 0.06, z), DARK, 0.5, 16)
			wheel.rotation.x = PI / 2.0
	cushion(n, Vector3(1.96, 0.15, 0.88), Vector3(0, 0.555, 0), Color("f7f8f6"), 0.4)
	cushion(n, Vector3(1.05, 0.13, 0.94), Vector3(-s * 0.46, 0.585, 0), tone.lightened(0.45), 0.4)
	cushion(n, Vector3(0.20, 0.135, 0.95), Vector3(s * 0.1, 0.588, 0), Color("ffffff"), 0.44)
	cushion(n, Vector3(0.38, 0.13, 0.62), Vector3(s * 0.74, 0.67, 0), Color("ffffff"), 0.45)
	cushion(n, Vector3(0.045, 0.62, 0.94), Vector3(s * 1.03, 0.76, 0), Color("d9e2e0"), 0.4, 0)
	cushion(n, Vector3(0.045, 0.38, 0.94), Vector3(-s * 1.03, 0.62, 0), Color("d9e2e0"), 0.4, 0)
	_box(n, Vector3(0.012, 0.24, 0.18), Vector3(-s * 1.06, 0.66, 0.1), Color("8a6748"), 0.7, 0)  # The chart.
	_box(n, Vector3(0.014, 0.20, 0.15), Vector3(-s * 1.062, 0.65, 0.1), Color("fbfaf4"), 0.9, 0)

## A flat lamp let into the ceiling of a big room.
static func panel_lamp(n: Node3D) -> void:
	for s: float in [-1.0, 1.0]:
		_box(n, Vector3(1.24, 0.03, 0.04), Vector3(0, -0.015, s * 0.3), Color("dfe3e4"), 0.4, 0)
		_box(n, Vector3(0.04, 0.03, 0.6), Vector3(s * 0.6, -0.015, 0), Color("dfe3e4"), 0.4, 0)
	Kit.put(n, Kit.cuboid(Vector3(1.18, 0.01, 0.58)), Kit.mat(Color("fdfaf0"), 0.5, false, 1.1), Vector3(0, -0.008, 0))

static func wheelchair(n: Node3D) -> void:
	for s: float in [-1.0, 1.0]:
		var tyre := _turned(n, [Vector2(0.27, -0.014), Vector2(0.30, -0.012), Vector2(0.31, 0), Vector2(0.30, 0.012), Vector2(0.27, 0.014), Vector2(0.27, -0.014)], Vector3(s * 0.29, 0.31, -0.12), DARK, 0.7, 32)
		tyre.rotation.z = PI / 2.0
		for k in 10:
			var a := TAU * k / 10.0
			_rod(n, Vector3(s * 0.29, 0.31, -0.12), Vector3(s * 0.29, 0.31 + sin(a) * 0.275, -0.12 + cos(a) * 0.275), 0.003, STEEL, 0.3)
		var small := _turned(n, [Vector2(0.03, -0.012), Vector2(0.07, -0.012), Vector2(0.075, 0), Vector2(0.07, 0.012), Vector2(0, 0.012)], Vector3(s * 0.22, 0.075, 0.30), DARK, 0.7, 18)
		small.rotation.z = PI / 2.0
		_rod(n, Vector3(s * 0.23, 0.46, -0.24), Vector3(s * 0.23, 0.92, -0.30), 0.013, STEEL, 0.3)
		_rod(n, Vector3(s * 0.23, 0.92, -0.30), Vector3(s * 0.23, 0.93, -0.42), 0.017, DARK, 0.7)
		_rod(n, Vector3(s * 0.23, 0.46, -0.24), Vector3(s * 0.23, 0.46, 0.24), 0.013, STEEL, 0.3)
		_rod(n, Vector3(s * 0.23, 0.46, 0.24), Vector3(s * 0.20, 0.12, 0.42), 0.013, STEEL, 0.3)
		_rod(n, Vector3(s * 0.22, 0.12, 0.30), Vector3(s * 0.23, 0.46, 0.2), 0.011, STEEL, 0.3)
		_rod(n, Vector3(s * 0.24, 0.68, -0.27), Vector3(s * 0.24, 0.68, 0.10), 0.011, STEEL, 0.3)
		_rod(n, Vector3(s * 0.24, 0.68, 0.10), Vector3(s * 0.24, 0.46, 0.14), 0.011, STEEL, 0.3)
		cushion(n, Vector3(0.05, 0.03, 0.28), Vector3(s * 0.24, 0.70, -0.08), DARK, 0.45, 0)
		_box(n, Vector3(0.15, 0.012, 0.13), Vector3(s * 0.11, 0.11, 0.45), DARK, 0.6, 0)
	cushion(n, Vector3(0.44, 0.06, 0.44), Vector3(0, 0.48, 0), Color("2c4a63"), 0.42)
	cushion(n, Vector3(0.44, 0.40, 0.04), Vector3(0, 0.72, -0.27), Color("2c4a63"), 0.42).rotation.x = -0.13

## A steel trolley with bowls, bottles and folded cloth.
static func trolley(n: Node3D) -> void:
	for x: float in [-0.34, 0.34]:
		for z: float in [-0.2, 0.2]:
			_rod(n, Vector3(x, 0.09, z), Vector3(x, 0.92, z), 0.012, STEEL, 0.25)
			var wheel := _turned(n, [Vector2(0.02, -0.012), Vector2(0.045, -0.012), Vector2(0.045, 0.012), Vector2(0, 0.012)], Vector3(x, 0.045, z), DARK, 0.5, 14)
			wheel.rotation.x = PI / 2.0
	for y: float in [0.26, 0.86]:
		_box(n, Vector3(0.7, 0.012, 0.42), Vector3(0, y, 0), STEEL.lightened(0.1), 0.25, 0)
		for z: float in [-0.21, 0.21]:
			_rod(n, Vector3(-0.34, y + 0.05, z), Vector3(0.34, y + 0.05, z), 0.007, STEEL, 0.25)
	_turned(n, [Vector2(0.05, 0), Vector2(0.10, 0.07), Vector2(0.105, 0.072), Vector2(0.095, 0.07), Vector2(0, 0.02)], Vector3(-0.2, 0.866, 0.04), STEEL, 0.2, 20)
	for i in 3:
		_box(n, Vector3(0.2, 0.03, 0.24), Vector3(0.2, 0.882 + i * 0.031, 0), [Color("ffffff"), Color("cfe3e0"), Color("ffffff")][i], 0.95, 8)
		_turned(n, [Vector2(0.03, 0), Vector2(0.032, 0.11), Vector2(0.012, 0.13), Vector2(0.012, 0.16), Vector2(0, 0.16)], Vector3(-0.02 - i * 0.0 + 0.0, 0.866, -0.14 + i * 0.1), [Color("8a5a2c"), Color("cfe6ee"), Color("5d9c8e")][i], 0.2, 14)
	cushion(n, Vector3(0.5, 0.2, 0.34), Vector3(0, 0.37, 0), Color("dfe9e8"), 0.4)

## A long reading table with green lamps, chairs on both sides are placed by the room.
static func reading_table(n: Node3D, long: float) -> void:
	table(n, Vector3(long, 0.76, 1.1), WALNUT)
	for x: float in [-long * 0.26, long * 0.26]:
		_turned(n, [Vector2(0.09, 0), Vector2(0.09, 0.012), Vector2(0.02, 0.03), Vector2(0.012, 0.05), Vector2(0.012, 0.34), Vector2(0, 0.34)], Vector3(x, 0.76, 0), BRASS, 0.3, 18)
		var shade := Kit.put(n, Kit.lathe([Vector2(0.10, 0), Vector2(0.085, 0.05), Vector2(0.03, 0.08), Vector2(0, 0.082)], 20), Kit.mat(Color("2f8f63"), 0.3, false, 0.35), Vector3(x, 1.07, 0))
		shade.scale = Vector3(1.8, 1, 1)
	for k: Array in [[-0.36, 0.3, 0.2], [0.05, -0.28, 0.1], [0.38, 0.27, -0.3]]:
		var q := _node(n, Vector3(long * float(k[0]), 0.765, k[1]), k[2])
		_box(q, Vector3(0.36, 0.012, 0.25), Vector3(0, 0.006, 0), Color("7c2f3d"), 0.8, 0)
		for s: float in [-1.0, 1.0]:
			_box(q, Vector3(0.165, 0.012, 0.23), Vector3(s * 0.085, 0.018, 0), Color("fbf6e6"), 0.95, 0).rotation.z = s * 0.06
			for i in 7:
				_box(q, Vector3(0.12, 0.001, 0.005), Vector3(s * 0.085, 0.0255, -0.08 + i * 0.026), Color("6d675c"), 0.9, 0).rotation.z = s * 0.06

## A leaf of a wooden door in its own frame: panels on both sides, hinges, and a handle with its plate.
static func door_leaf(n: Node3D, size: Vector3, c: Color, side: float) -> void:
	_wood(n, size - Vector3(0, 0, 0.022), Vector3.ZERO, c.darkened(0.06))
	for z: float in [1.0, -1.0]:
		var q := _node(n, Vector3(0, 0, z * (size.z / 2.0 - 0.006)), 0.0 if z > 0.0 else PI)
		var cells := 2 if size.x > 0.8 else 1
		for i in cells:
			var w := (size.x - 0.06) / cells
			var x := (i - (cells - 1) / 2.0) * w
			front(q, Vector2(w, size.y * 0.52), Vector3(x, size.y * 0.20, 0), c, "")
			front(q, Vector2(w, size.y * 0.36), Vector3(x, -size.y * 0.27, 0), c, "")
		var hx := side * z * (size.x / 2.0 - 0.12)
		_box(q, Vector3(0.045, 0.2, 0.008), Vector3(hx, 1.05 - size.y / 2.0, 0.014), BRASS, 0.3, 0)
		_rod(q, Vector3(hx, 1.08 - size.y / 2.0, 0.01), Vector3(hx, 1.08 - size.y / 2.0, 0.055), 0.009, BRASS, 0.3)
		_rod(q, Vector3(hx, 1.08 - size.y / 2.0, 0.055), Vector3(hx - signf(hx) * 0.11, 1.075 - size.y / 2.0, 0.055), 0.010, BRASS, 0.3)

# --- Masjid, barber, playground ----------------------------------------------

## A copy of the Qur'an standing on a shelf: a dark cover with gold bands and a medal on the spine.
static func _mushaf(n: Node3D, at: Vector3, s: Vector3, c: Color) -> void:
	_box(n, s, at + Vector3(0, s.y / 2.0, 0), c, 0.55, 0)
	var z := s.z / 2.0 + 0.0012
	for k: float in [0.07, 0.13, 0.87, 0.93]:
		_box(n, Vector3(s.x * 0.96, 0.004, 0.002), at + Vector3(0, s.y * k, z), BRASS, 0.3, 0)
	_box(n, Vector3(s.x * 0.62, s.x * 0.62, 0.002), at + Vector3(0, s.y * 0.5, z), BRASS, 0.3, 0).rotation.z = PI / 4.0
	_box(n, Vector3(s.x * 0.34, s.x * 0.34, 0.003), at + Vector3(0, s.y * 0.5, z), c, 0.55, 0).rotation.z = PI / 4.0

## The bookcase for copies of the Qur'an: arched bays between turned columns, a cornice with a crest, cupboards below.
static func quran_case(n: Node3D, s: Vector3, wood := WALNUT) -> void:
	var luck := RandomNumberGenerator.new()
	luck.seed = hash(s)
	var bays := maxi(1, roundi(s.x / 0.8))
	var w := (s.x - 0.1) / bays
	var low := 0.5
	case(n, Vector3(s.x, low, s.z), wood, ["door", "door"] if bays == 1 else range(bays * 2).map(func(_i: int) -> String: return "door"), 0.07, BRASS)
	_wood(n, Vector3(s.x - 0.02, s.y - low - 0.1, 0.014), Vector3(0, (s.y + low - 0.1) / 2.0, -s.z / 2.0 + 0.01), wood.darkened(0.2))
	for i in bays + 1:
		var x := -s.x / 2.0 + 0.05 + i * w
		_wood(n, Vector3(0.05, s.y - low - 0.1, s.z - 0.05), Vector3(x, (s.y + low - 0.1) / 2.0, -0.02), wood)
		_turned(n, [Vector2(0.034, 0), Vector2(0.034, 0.05), Vector2(0.02, 0.07), Vector2(0.024, 0.12), Vector2(0.019, (s.y - low) * 0.45), Vector2(0.026, (s.y - low) * 0.5), Vector2(0.019, (s.y - low) * 0.55), Vector2(0.018, s.y - low - 0.2), Vector2(0.034, s.y - low - 0.15), Vector2(0.034, s.y - low - 0.1), Vector2(0, s.y - low - 0.1)], Vector3(x, low, s.z / 2.0 - 0.035), wood.lightened(0.06))
	var covers := [Color("14503f"), Color("1a4a5c"), Color("5c1f2b"), Color("1f3350"), Color("14503f")]
	var rows := maxi(2, int((s.y - low - 0.25) / 0.36))
	var room := (s.y - low - 0.22) / rows
	for i in bays:
		var x0 := -s.x / 2.0 + 0.08 + i * w
		for k in rows:
			var y := low + 0.005 + k * room
			if k > 0:
				_wood(n, Vector3(w - 0.05, 0.02, s.z - 0.07), Vector3(x0 + w / 2.0 - 0.03, y - 0.01, -0.02), wood)
				_box(n, Vector3(w - 0.05, 0.006, 0.004), Vector3(x0 + w / 2.0 - 0.03, y - 0.01, s.z / 2.0 - 0.053), BRASS, 0.35, 0)
			var x := x0 + 0.01
			var c: Color = covers[(i + k * 2) % covers.size()]
			while x < x0 + w - 0.12:
				if luck.randf() < 0.1:
					x += 0.05
					continue
				var thick := luck.randf_range(0.038, 0.052)
				_mushaf(n, Vector3(x + thick / 2.0, y, -0.03), Vector3(thick, minf(room - 0.05, 0.25 + 0.02 * (k % 2)), 0.18), c)
				x += thick + 0.003
		Kit.put(n, Kit.arch_wall(w - 0.03, 0.26, 0.03, [Vector3(0, w - 0.12, 0.2)]), Kit.mat(wood.lightened(0.05), 0.6), Vector3(x0 + w / 2.0 - 0.03, s.y - 0.36, s.z / 2.0 - 0.03)).set_meta("skin", 4)
	for k in 4:
		_wood(n, Vector3(s.x + 0.02 + k * 0.03, 0.026, s.z + 0.01 + k * 0.025), Vector3(0, s.y - 0.09 + k * 0.026, 0), wood.lightened(0.04 * (k % 2)))
	_box(n, Vector3(s.x + 0.03, 0.012, 0.004), Vector3(0, s.y - 0.1, s.z / 2.0 + 0.004), BRASS, 0.3, 0)
	Kit.put(n, Kit.extrude(PackedVector2Array([Vector2(-s.x * 0.3, 0), Vector2(s.x * 0.3, 0), Vector2(s.x * 0.16, 0.05), Vector2(0.06, 0.09), Vector2(0, 0.17), Vector2(-0.06, 0.09), Vector2(-s.x * 0.16, 0.05)]), 0.03), Kit.mat(wood.lightened(0.05), 0.6), Vector3(0, s.y + 0.01, s.z / 2.0 - 0.03)).set_meta("skin", 4)

## A folding stand of two carved boards that cross, with an open copy of the Qur'an. The reader sits at -Z.
static func rehal(n: Node3D, high := 0.34, wood := Color("7a5030")) -> void:
	for s: float in [-1.0, 1.0]:
		var board := _node(n, Vector3(0, high * 0.52, 0))
		board.rotation.z = s * 0.72
		var long := high * 1.30
		_wood(board, Vector3(0.016, long * 0.72, 0.26), Vector3(0, long * 0.12, 0), wood)
		for z: float in [-0.095, 0.095]:  # Feet with an arch between them.
			_wood(board, Vector3(0.016, long * 0.3, 0.07), Vector3(0, -long * 0.37, z), wood)
		for z: float in [-0.1, 0.1]:
			_box(board, Vector3(0.020, long * 0.6, 0.007), Vector3(0, long * 0.1, z), BRASS, 0.35, 0)
		for k: float in [-0.06, 0.24]:
			_box(board, Vector3(0.020, 0.075, 0.075), Vector3(0, long * k, 0), wood.lightened(0.16), 0.6, 0).rotation.x = PI / 4.0
			_box(board, Vector3(0.023, 0.035, 0.035), Vector3(0, long * k, 0), BRASS, 0.35, 0).rotation.x = PI / 4.0
	var y := high * 1.0
	for s: float in [-1.0, 1.0]:
		var side := _node(n, Vector3(s * 0.012, y - 0.035, 0))
		side.rotation.z = s * 0.52
		_box(side, Vector3(0.19, 0.008, 0.27), Vector3(s * 0.09, 0.0, 0), Color("14503f"), 0.6, 0)
		cushion(side, Vector3(0.178, 0.024, 0.25), Vector3(s * 0.089, 0.014, 0), Color("fbf4df"), 0.42, 0)
		for e: float in [-1.0, 1.0]:  # A gold frame round the lines.
			_box(side, Vector3(0.135, 0.0008, 0.003), Vector3(s * 0.09, 0.0268, e * 0.095), BRASS, 0.4, 0)
			_box(side, Vector3(0.003, 0.0008, 0.19), Vector3(s * 0.09 + e * 0.067, 0.0268, 0), BRASS, 0.4, 0)
		for i in 11:
			_box(side, Vector3(0.112 if i != 10 else 0.07, 0.0008, 0.0045), Vector3(s * 0.09, 0.0268, -0.080 + i * 0.016), Color("4a4038"), 0.9, 0)
	_box(n, Vector3(0.006, 0.002, 0.30), Vector3(0.0, y - 0.012, 0.03), Color("a3263b"), 0.8, 8)

static func shoe_rack(n: Node3D, long: float) -> void:
	for x: float in [-1.0, 1.0]:
		for z: float in [-0.15, 0.15]:
			_turned(n, [Vector2(0.02, 0), Vector2(0.024, 0.86), Vector2(0.03, 0.88), Vector2(0.012, 0.9), Vector2(0.024, 0.93), Vector2(0, 0.95)], Vector3(x * (long / 2.0 - 0.02), 0, z), OAK)
	for k in 3:
		for i in 5:
			_wood(n, Vector3(long - 0.04, 0.016, 0.052), Vector3(0, 0.09 + k * 0.32 + i * 0.012, 0.13 - i * 0.065), OAK)
		for i in int(long / 0.27):
			if (i * 7 + k * 5) % 4 == 3:
				continue
			for s: float in [-0.055, 0.055]:
				var c: Color = [Color("23272c"), Color("6b452b"), Color("8d9499"), Color("3d4654"), Color("a3463f"), Color("c9a878")][(i + k * 3) % 6]
				var q := _node(n, Vector3(-long / 2.0 + 0.18 + i * 0.27 + s, 0.13 + k * 0.32, 0.0))
				q.rotation.x = 0.18
				cushion(q, Vector3(0.082, 0.018, 0.26), Vector3(0, 0, 0), c.darkened(0.45), 0.45, 0)
				if (i + k) % 3 == 0:  # Sandals, else shoes.
					for e: float in [-1.0, 1.0]:
						_rod(q, Vector3(e * 0.036, 0.01, 0.02), Vector3(0, 0.035, 0.06), 0.006, c, 0.7)
					_rod(q, Vector3(-0.036, 0.012, -0.06), Vector3(0.036, 0.012, -0.06), 0.006, c, 0.7)
				else:
					Kit.blob(q, Vector3(0, 0.026, 0.055), Vector3(0.040, 0.034, 0.075), Kit.mat(c, 0.5), 14)
					_turned(q, [Vector2(0.039, 0), Vector2(0.041, 0.035), Vector2(0.037, 0.062), Vector2(0.031, 0.058), Vector2(0, 0.012)], Vector3(0, 0.005, -0.065), c, 0.5, 14).scale = Vector3(1, 1, 1.45)
					for e in 3:
						_box(q, Vector3(0.03, 0.003, 0.005), Vector3(0, 0.056 - e * 0.004, 0.012 + e * 0.02), Color("f1eee6"), 0.8, 0)

## A mirror with bulbs over a shelf with drawers, bottles and brushes. Stands with its back at -Z.
static func barber_station(n: Node3D, wood := WALNUT) -> void:
	var at := _node(n, Vector3(0, 0, 0.03))
	case(at, Vector3(1.4, 0.86, 0.4), wood, ["drawers", "door", "drawers"], 0.08, BRASS)
	_box(at, Vector3(1.46, 0.03, 0.44), Vector3(0, 0.875, 0.01), Color("e6e2da"), 0.25, 5)
	_box(at, Vector3(1.1, 1.15, 0.015), Vector3(0, 1.58, -0.19), Color("b9ccd4"), 0.05, 0)
	for s: float in [-1.0, 1.0]:
		_wood(at, Vector3(0.09, 1.33, 0.04), Vector3(s * 0.59, 1.58, -0.18), wood)
		_wood(at, Vector3(1.27, 0.09, 0.04), Vector3(0, 1.58 + s * 0.62, -0.18), wood)
		for k in 5:
			Kit.blob(at, Vector3(s * 0.59, 1.1 + k * 0.24, -0.14), Vector3.ONE * 0.028, Kit.mat(Color("fff0cf"), 0.3, false, 1.3), 12)
	for i in 7:
		var x := -0.6 + i * 0.13 + (0.3 if i > 3 else 0.0)
		_turned(at, [Vector2(0.026, 0), Vector2(0.028, 0.10), Vector2(0.012, 0.125), Vector2(0.012, 0.15), Vector2(0.016, 0.155), Vector2(0.016, 0.175), Vector2(0, 0.18)], Vector3(x, 0.89, -0.09), [Color("3d86b3"), Color("6f9a45"), Color("c98a2e"), Color("e6e2da")][i % 4], 0.15, 16)
	_turned(at, [Vector2(0.035, 0), Vector2(0.038, 0.1), Vector2(0.033, 0.1), Vector2(0, 0.02)], Vector3(0.05, 0.89, 0.02), Color("9fd0dc"), 0.1, 16)
	for k in 4:
		_rod(at, Vector3(0.05, 0.92, 0.02), Vector3(0.05 + cos(k * 1.6) * 0.035, 1.08, 0.02 + sin(k * 1.6) * 0.03), 0.005, [DARK, STEEL, Color("8a5a2c"), DARK][k], 0.4)
	for s: float in [-1.0, 1.0]:  # Scissors.
		_box(at, Vector3(0.13, 0.004, 0.011), Vector3(-0.1, 0.893, 0.1), STEEL, 0.15, 0).rotation.y = s * 0.22
	for i in 3:
		_box(at, Vector3(0.24, 0.026, 0.16), Vector3(0.52, 0.905 + i * 0.027, 0.08), [Color("f7f6f1"), Color("bcd7d2"), Color("f7f6f1")][i], 0.95, 8)

## A barber's chair, on a round foot with a pump, a footrest and a headrest. The sitter looks to +Z.
static func barber_chair(n: Node3D, c: Color) -> void:
	_turned(n, [Vector2(0.33, 0), Vector2(0.33, 0.015), Vector2(0.27, 0.05), Vector2(0.09, 0.075), Vector2(0.075, 0.1), Vector2(0.075, 0.24), Vector2(0.05, 0.25), Vector2(0.05, 0.36), Vector2(0, 0.36)], Vector3.ZERO, STEEL, 0.18, 32)
	_box(n, Vector3(0.42, 0.045, 0.44), Vector3(0, 0.375, 0), STEEL.darkened(0.2), 0.3, 0)
	cushion(n, Vector3(0.52, 0.13, 0.52), Vector3(0, 0.455, 0.02), c, 0.42)
	var back := cushion(n, Vector3(0.50, 0.60, 0.11), Vector3(0, 0.83, -0.27), c, 0.42)
	back.rotation.x = -0.12
	for k in 3:
		_box(n, Vector3(0.40, 0.006, 0.006), Vector3(0, 0.68 + k * 0.14, -0.2 - k * 0.017), c.darkened(0.35), 0.8, 0)
	cushion(n, Vector3(0.26, 0.15, 0.09), Vector3(0, 1.24, -0.33), c, 0.45)
	for s: float in [-1.0, 1.0]:
		_rod(n, Vector3(s * 0.07, 1.05, -0.33), Vector3(s * 0.07, 1.2, -0.35), 0.008, STEEL, 0.2)
		_rod(n, Vector3(s * 0.29, 0.40, -0.16), Vector3(s * 0.31, 0.68, -0.16), 0.014, STEEL, 0.2)
		_rod(n, Vector3(s * 0.29, 0.40, 0.16), Vector3(s * 0.31, 0.68, 0.16), 0.014, STEEL, 0.2)
		cushion(n, Vector3(0.075, 0.05, 0.44), Vector3(s * 0.31, 0.70, 0.0), c, 0.45)
		_rod(n, Vector3(s * 0.15, 0.36, 0.2), Vector3(s * 0.15, 0.14, 0.44), 0.012, STEEL, 0.2)
	_box(n, Vector3(0.38, 0.02, 0.15), Vector3(0, 0.14, 0.47), STEEL, 0.25, 0).rotation.x = -0.3
	_rod(n, Vector3(0.07, 0.2, 0.0), Vector3(0.38, 0.3, 0.06), 0.011, STEEL, 0.2)
	Kit.blob(n, Vector3(0.39, 0.303, 0.062), Vector3.ONE * 0.022, Kit.mat(DARK, 0.4), 12)

## A playhouse on posts with a ladder, a roof and a curved slide that runs to -Z.
static func slide(n: Node3D) -> void:
	var red := Color("c2453c")
	var blue := Color("3d86b3")
	var yellow := Color("d9a441")
	for x: float in [-0.5, 0.5]:
		for z: float in [-0.5, 0.5]:
			_turned(n, [Vector2(0.05, 0), Vector2(0.05, 2.5), Vector2(0.065, 2.52), Vector2(0.03, 2.58), Vector2(0, 2.6)], Vector3(x, 0, z), blue, 0.45, 16)
	for i in 8:
		_wood(n, Vector3(0.96, 0.04, 0.115), Vector3(0, 1.42, -0.42 + i * 0.12), OAK)
	for s: float in [-1.0, 1.0]:
		_rod(n, Vector3(s * 0.5, 2.1, -0.5), Vector3(s * 0.5, 2.1, 0.5), 0.022, red)
		for i in 6:
			_rod(n, Vector3(s * 0.5, 1.45, -0.36 + i * 0.145), Vector3(s * 0.5, 2.1, -0.36 + i * 0.145), 0.011, red)
		var half := _box(n, Vector3(0.78, 0.03, 1.4), Vector3(s * 0.33, 2.74, 0), red, 0.5, 0)
		half.rotation.z = -s * 0.5
		_rod(n, Vector3(s * 0.26, 0, 1.0), Vector3(s * 0.26, 2.1, 0.5), 0.024, yellow)
	for i in 5:
		_rod(n, Vector3(-0.26, 0.28 + i * 0.28, 1.0 - (0.28 + i * 0.28) * 0.238), Vector3(0.26, 0.28 + i * 0.28, 1.0 - (0.28 + i * 0.28) * 0.238), 0.018, STEEL)
	# The chute: steep, then level near the ground, with raised sides.
	var last := Vector2(-0.5, 1.44)
	for i in 14:
		var t := (i + 1) / 14.0
		var p := Vector2(-0.5 - 2.5 * t, 0.26 + 1.18 * pow(1.0 - t, 1.7))
		var mid := (p + last) / 2.0
		var long := p.distance_to(last) + 0.015
		var lean := atan2(last.y - p.y, last.x - p.x)
		var bed_ := _box(n, Vector3(0.62, 0.025, long), Vector3(0, mid.y, mid.x), yellow, 0.25, 0)
		bed_.rotation.x = -lean
		for s: float in [-1.0, 1.0]:
			var edge := _box(n, Vector3(0.035, 0.16, long), Vector3(s * 0.32, mid.y + 0.06, mid.x), yellow.darkened(0.06), 0.3, 0)
			edge.rotation.x = -lean
			_rod(n, Vector3(s * 0.32, last.y + 0.145, last.x), Vector3(s * 0.32, p.y + 0.145, p.x), 0.024, yellow.lightened(0.1), 0.3)
		last = p
	for z: float in [-1.7, -2.8]:
		for s: float in [-1.0, 1.0]:
			_rod(n, Vector3(s * 0.4, 0, z), Vector3(s * 0.3, 0.26 + 1.18 * pow(1.0 - (-z - 0.5) / 2.5, 1.7), z), 0.022, blue)

# --- Instead of the simple models --------------------------------------------

const MADE := ["loungeSofa", "loungeSofaLong", "loungeChair", "tableCoffee", "table", "sideTable", "desk", "chairCushion", "chairDesk", "bookcaseOpen", "cabinetBedDrawerTable", "cabinetTelevision", "bedSingle", "kitchenCabinet", "kitchenCabinetDrawer", "kitchenSink",
	"kitchenStove", "kitchenCabinetUpper", "hoodModern", "kitchenMicrowave", "toaster", "lampRoundTable", "pottedPlant", "plantSmall1", "coatRackStanding", "rugRectangle", "rugRounded", "pillow", "speaker", "radio", "trashcan", "bathroomSink", "toilet", "washer"]

## Builds the detailed piece for one of the old model names in the same space. `tint` holds the colours asked for.
static func make(n: Node3D, item: String, s: Vector3, tint: Dictionary) -> void:
	n.set_meta("inside", true)
	var cloth := Color(str(tint.get("carpet", "5b7685")))
	var wood := Color(str(tint.get("wood", "a57a52")))
	match item:
		"loungeSofa", "loungeSofaLong": sofa(n, s, cloth)
		"loungeChair": sofa(n, s, cloth, 1)
		"tableCoffee":
			table(n, s, wood)
			_wood(n, Vector3(s.x - 0.16, 0.018, s.z - 0.16), Vector3(0, s.y * 0.35, 0), wood)
		"table": table(n, s, wood)
		"sideTable": table(n, s, wood, 1)
		"desk": table(n, s, wood, 2)
		"chairCushion": chair(n, s, wood, cloth)
		"chairDesk": office_chair(n, s, cloth)
		"bookcaseOpen": bookcase(n, s, wood, [Color("5a3a28"), Color("7c2f3d"), Color("3f5d4c"), Color("33506e"), Color("a8743f")])
		"cabinetBedDrawerTable": case(n, s, wood, ["drawers"], 0.05, BRASS)
		"cabinetTelevision": tv_unit(n, s, wood)
		"bedSingle": bed(n, Vector3(s.x, maxf(s.y, 1.0), s.z), wood, cloth)
		"kitchenCabinet": unit(n, "cupboard", s, wood, Color("4b4f54"))
		"kitchenCabinetDrawer": unit(n, "drawers", s, wood, Color("4b4f54"))
		"kitchenSink": unit(n, "sink", s, wood, Color("4b4f54"))
		"kitchenStove": unit(n, "stove", s, wood, Color("4b4f54"))
		"kitchenCabinetUpper": wall_unit(n, s, wood)
		"hoodModern": hood(n, s.x)
		"kitchenMicrowave": microwave(n, s)
		"toaster": toaster(n, s)
		"lampRoundTable": table_lamp(n, s)
		"pottedPlant": pot_plant(n, maxf(s.y, 0.9), s.x * 0.42)
		"plantSmall1": pot_plant(n, maxf(s.y, 0.26), s.x * 0.45, Color("e9e2cf"))
		"coatRackStanding": coat_rack(n, s.y)
		"rugRectangle", "rugRounded": rug(n, Vector2(s.x, s.z), cloth, Color(str(tint.get("carpetDarker", "46606e"))))
		"pillow": cushion(n, Vector3(s.x, s.y, maxf(s.z, 0.14)), Vector3(0, s.y / 2.0, 0), cloth, 0.46).rotation.x = -0.2
		"speaker": speaker(n, s)
		"radio": radio(n, s)
		"trashcan": bin(n, s.y, s.x / 2.0)
		"bathroomSink": basin(n, s)
		"toilet": toilet(n, s)
		"washer": washer(n, s)
