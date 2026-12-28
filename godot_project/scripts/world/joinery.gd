extends RefCounted
## Furniture and room decoration. The shapes come from Blender (indoor.gd); here they are put together, stretched to the size that
## is asked for and coloured. Every piece stands on the floor round the middle of its footprint and looks to +Z. What can be picked
## up is not here: see Interiors.single() and data/shelves.json. The small helpers below are for the scripts that still draw.

const Kit := preload("res://scripts/world/kit.gd")
const Fitted := preload("res://scripts/world/fitted.gd")
const Indoor := preload("res://scripts/world/indoor.gd")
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
	Kit.take()
	var it := _safe_cushion(n, size, at, c, puff, skin)
	Kit.lock.unlock()
	return it

static func _safe_cushion(n: Node3D, size: Vector3, at: Vector3, c: Color, puff := 0.42, skin := 8) -> MeshInstance3D:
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
	Kit.take()
	var it := _safe_stamp(parent, key, at, yaw, make_it)
	Kit.lock.unlock()
	return it

static func _safe_stamp(parent: Node, key: String, at: Vector3, yaw: float, make_it: Callable) -> Node3D:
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
	if at.y < 0.25 and not key.begins_with("home shell") and not key.begins_with("shell") and not key.begins_with("house "):
		_solid(n, key)
	elif key.begins_with("house sofa") or key.begins_with("house fridge"):
		_solid(n, key)
	return n

## Whatever stands on the floor stops people, exactly where it can be seen: see fitted.gd.
static func _solid(n: Node3D, key: String) -> void:
	var box := AABB()
	for i in n.get_child_count():
		var b := Kit.bounds((n.get_child(i) as MeshInstance3D).mesh)
		box = b if i == 0 else box.merge(b)
	if box.size.y < 0.3 or box.position.y > 0.4 or maxf(box.size.x, box.size.z) > 14.0:
		return
	Fitted.put(n, key, n.get_children().map(func(m: MeshInstance3D) -> Array: return [m.mesh, Transform3D.IDENTITY]))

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
		var a: Array = mi.mesh.get_meta("plain") if mi.mesh.has_meta("plain") else Kit.arrays(mi.mesh, 0)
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
		if mi.has_meta("painted"):  # From Blender, with a colour for each corner.
			paint = a[Mesh.ARRAY_COLOR]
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

## Only for equipment.gd: drawers and doors in a case. `cells` gives the fronts: rows of widths, each "door", "drawers" or "open".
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

# --- Seats -------------------------------------------------------------------

static func sofa(n: Node3D, s: Vector3, c: Color, seats := 0) -> void:
	seats = clampi(seats if seats > 0 else roundi((s.x - 0.35) / 0.6), 1, 3)
	Indoor.model(n, "sofa%d" % seats, [c, WALNUT], Vector3.ZERO, 0.0, Vector3(s.x / [0.92, 1.55, 2.15][seats - 1], s.y / 0.85, s.z / 0.92))

## `cloth` alpha 0 leaves the seat bare wood.
static func chair(n: Node3D, s: Vector3, wood: Color, cloth: Color) -> void:
	Indoor.model(n, "chair", [wood, cloth if cloth.a > 0.0 else wood], Vector3.ZERO, 0.0, Vector3(s.x / 0.44, s.y / 0.92, s.z / 0.45))

static func office_chair(n: Node3D, s: Vector3, c: Color) -> void:
	Indoor.model(n, "office_chair", [c], Vector3.ZERO, 0.0, Vector3(s.x / 0.62, s.y / 1.1 if s.y > 0.7 else 1.0, s.x / 0.62))

# --- Tables ------------------------------------------------------------------

## `drawers` in the long side at +Z; low ones stand in the middle of a hall.
static func table(n: Node3D, s: Vector3, c: Color, drawers := 0) -> void:
	var id := "writing_table" if drawers > 0 else ("table" if s.y > 0.6 else "small_table")
	Indoor.model(n, id, [c], Vector3.ZERO, 0.0, s / {"writing_table": Vector3(1.6, 0.77, 0.7), "table": Vector3(1.6, 0.76, 0.9), "small_table": Vector3(1.1, 0.42, 0.6)}[id])

## A round table on one foot, as in a cafe.
static func round_table(n: Node3D, r: float, high: float, c: Color) -> void:
	Indoor.model(n, "cafe_table", [c.lerp(CREAM, 0.6)], Vector3.ZERO, 0.0, Vector3(r / 0.376, high / 0.757, r / 0.376))

# --- Cupboards ---------------------------------------------------------------

## Open bays side by side, empty. Interiors.library() puts the books in.
static func bookcase(n: Node3D, s: Vector3, c: Color) -> void:
	_bays(n, "bookcase", s, Vector3(1.1, 2.15, 0.36), [c])

## A piece one bay wide, repeated along X.
static func _bays(n: Node3D, id: String, s: Vector3, one: Vector3, colors: Array) -> void:
	var many := bays(s.x)
	for i in many:
		Indoor.model(n, id, colors, Vector3((i - (many - 1) / 2.0) * s.x / many, 0, 0), 0.0, s / Vector3(one.x * many, one.y, one.z))

static func bays(long: float) -> int:
	return maxi(1, roundi(long / 1.1))

static func tv_unit(n: Node3D, s: Vector3, c: Color) -> void:
	Indoor.model(n, "tv_unit", [c], Vector3.ZERO, 0.0, Vector3(s.x / 1.9, s.y / 0.55, s.z / 0.45))

# --- Beds --------------------------------------------------------------------

static func bed(n: Node3D, s: Vector3, wood: Color, cloth: Color, _pillows := 1) -> void:
	var id := "bed2" if s.x > 1.2 else "bed1"
	Indoor.model(n, id, [wood, cloth], Vector3.ZERO, 0.0, Vector3(s.x / (1.5 if s.x > 1.2 else 1.0), 1.0, s.z / 2.05))

# --- Kitchen -----------------------------------------------------------------

## A run of kitchen units: `parts` from left to right, each "cupboard", "drawers", "sink", "stove" or "gap".
static func kitchen(n: Node3D, s: Vector3, c: Color, parts: Array, top := Color("4b4f54"), upper := true) -> void:
	var w := s.x / parts.size()
	var z := s.z / 2.0
	for i in parts.size():
		var q := _node(n, Vector3((i - (parts.size() - 1) / 2.0) * w, 0, 0))
		unit(q, parts[i], Vector3(w, s.y, s.z), c, top)
	Indoor.model(n, "tile_panel", [Color("e6e9e4")], Vector3(0, s.y + 0.25, -z), 0.0, Vector3(s.x + 0.01, 0.5, 1))
	if upper:
		for i in parts.size():
			if parts[i] == "stove":
				hood(_node(n, Vector3((i - (parts.size() - 1) / 2.0) * w, 1.62, -z + 0.2)), w)
			elif parts[i] != "sink":
				var q := _node(n, Vector3((i - (parts.size() - 1) / 2.0) * w, 1.5, -z + 0.17))
				wall_unit(q, Vector3(w - 0.004, 0.68, 0.33), c)

static func unit(q: Node3D, part: String, s: Vector3, c: Color, top: Color) -> void:
	Indoor.model(q, {"stove": "stove", "sink": "kitchen_sink", "drawers": "kitchen_drawer"}.get(part, "kitchen_door"), [c, top.lerp(CREAM, 0.7)], Vector3.ZERO, 0.0, Vector3(s.x / 0.90, s.y / 0.90, s.z / 0.62))

static func wall_unit(q: Node3D, s: Vector3, c: Color) -> void:
	Indoor.model(q, "kitchen_upper", [c], Vector3.ZERO, 0.0, Vector3(s.x / 0.90, s.y / 0.72, s.z / 0.34))

static func hood(q: Node3D, w: float) -> void:
	Indoor.model(q, "hood", [], Vector3.ZERO, 0.0, Vector3(w / 0.90, 1, 1))

static func fridge(n: Node3D, s: Vector3, c := Color("dfe3e4")) -> void:
	Indoor.model(n, "fridge", [c], Vector3.ZERO, 0.0, s / Vector3(0.65, 1.83, 0.66))

# --- Bathroom ----------------------------------------------------------------

static func basin(n: Node3D, s: Vector3) -> void:
	Indoor.model(n, "basin", [], Vector3.ZERO, 0.0, Vector3(s.x / 0.60, minf(s.y, 0.88) / 0.853, s.x / 0.60))

static func toilet(n: Node3D, s: Vector3) -> void:
	Indoor.model(n, "toilet", [], Vector3.ZERO, 0.0, s / Vector3(0.40, 0.82, 0.69))

static func washer(n: Node3D, s: Vector3) -> void:
	Indoor.model(n, "washer", [], Vector3.ZERO, 0.0, s / Vector3(0.60, 0.855, 0.60))

# --- Lamps, plants, rugs, cloth ----------------------------------------------

## A lamp hanging from the ceiling. `n` stands at the ceiling. "lantern" is brass with stars, "shade" a plain dome, "crown" has arms.
static func pendant(n: Node3D, drop: float, kind: String) -> void:
	Indoor.model(n, "lamp_rose", [BRASS, BRASS])
	Indoor.model(n, "lamp_cord", [BRASS, BRASS], Vector3(0, -0.04, 0), 0.0, Vector3(1, drop - 0.04, 1))
	var id: String = {"lantern": "lantern", "crown": "crown"}.get(kind, "dome")
	Indoor.model(n, id + "_lamp", [Color("2f5d57")], Vector3(0, -drop, 0))
	Indoor.glow(n, id + "_glow", Color("fff0cf"), 1.4, Vector3(0, -drop, 0))

static func pot_plant(n: Node3D, high: float, r: float, pot := Color("b5653f")) -> void:
	var h := high * 0.36
	stamp(n, "pot of a plant %s %s %s" % [snappedf(r, 0.001), snappedf(h, 0.001), pot], Vector3.ZERO, 0.0, func(q: Node3D) -> void:
		Indoor.model(q, "plant_pot", [pot], Vector3.ZERO, 0.0, Vector3(r / 0.23, h / 0.45, r / 0.23)))
	var flora: GDScript = load("res://scripts/world/flora.gd")
	var luck := absi(hash(Vector2i(int(n.position.x * 7.0 + n.position.z * 31.0), int(high * 100.0))))
	var kind: String = (["monstera", "figpot", "banana", "snakeplant", "fernpot"] if high > 0.6 else ["snakeplant", "fernpot", "monstera"])[luck % (5 if high > 0.6 else 3)]
	var wide: float = r * (2.7 if kind != "snakeplant" else 2.2)  # The pot stops you, the leaves do not.
	flora.still(flora.fit(n, Vector3(0, h * 0.86, 0), kind, luck / 5 % 2, Vector3(wide, (high - h) * (1.15 if kind != "fernpot" else 0.8), wide)))

## A woven carpet with a border and a medal, and a fringe at both ends (along X).
static func rug(n: Node3D, size: Vector2, field: Color, band: Color) -> void:
	Indoor.model(n, "rug", [field, band], Vector3.ZERO, 0.0, Vector3(size.x / 2.4, 1, size.y / 1.59))

## Two curtains on a rod. The middle of the rod is the origin, the wall is behind it, and the cloth hangs `high` down.
static func curtains(n: Node3D, wide: float, high: float, c: Color) -> void:
	Indoor.model(n, "curtains", [c], Vector3.ZERO, 0.0, Vector3(wide / 1.6, high / 1.7, 1))

static func coat_rack(n: Node3D, high: float) -> void:
	Indoor.model(n, "coat_rack", [WALNUT, Color("4a5a6b")], Vector3.ZERO, 0.0, Vector3.ONE * high / 1.7)

static func bin(n: Node3D, high: float, r: float) -> void:
	Indoor.model(n, "trash_bin", [], Vector3.ZERO, 0.0, Vector3(r / 0.166, high / 0.48, r / 0.166))

static func speaker(n: Node3D, s: Vector3) -> void:
	Indoor.model(n, "speaker", [WALNUT.darkened(0.3)], Vector3.ZERO, 0.0, s / Vector3(0.24, 0.95, 0.27))

# --- Rooms -------------------------------------------------------------------

## Skirting, a moulding under the ceiling, and on it beams, coffers or a rose. The door is a gap in the +Z wall round x = `door`.
## The parts are modelled one metre long, along Z with the wall at -X, and made as long as the wall.
static func shell(n: Node3D, hw: float, hd: float, high: float, tone: Color, door: Vector2, luck: int, base := 0.03) -> void:
	var white := Color("f3eee4")
	var t := 0.13  # Half the wall, where its inside begins.
	var skirt := WALNUT if luck % 3 == 1 else white
	var strip := func(id: String, c: Color, from: Vector2, to: Vector2, y: float) -> void:  # With the room on the right hand.
		var way := to - from
		if way.length() > 0.1:
			Indoor.model(n, id, [c], Vector3((from.x + to.x) / 2.0, y, (from.y + to.y) / 2.0), atan2(-way.x, -way.y), Vector3(1, 1, way.length()))
	var a := Vector2(-hw + t, -hd + t)
	var b := Vector2(hw - t, hd - t)
	var walls := [[a, Vector2(b.x, a.y)], [Vector2(b.x, a.y), b], [b, Vector2(a.x, b.y)], [Vector2(a.x, b.y), a]]
	for i in 4:
		var w: Array = walls[i]
		strip.call("cornice", white, w[0], w[1], high)
		for part: Array in [w] if i != 2 else [[b, Vector2(door.x + door.y / 2.0, b.y)], [Vector2(door.x - door.y / 2.0, b.y), Vector2(a.x, b.y)]]:
			strip.call("skirting", skirt, part[0], part[1], base)
	match luck % 3:
		0: Indoor.model(n, "ceiling_rose", [white], Vector3(0, high, 0))
		1:
			var count := maxi(2, int(hd * 2.0 / 1.5))
			for i in count:
				Indoor.model(n, "ceiling_beam", [WALNUT], Vector3(0, high, -hd + hd * 2.0 * (i + 0.5) / count), 0.0, Vector3(hw * 2.0 - 0.26, 1, 1))
		2:
			var cols := maxi(1, int(hw * 2.0 / 2.0))
			var rows := maxi(1, int(hd * 2.0 / 2.0))
			for i in cols - 1:
				Indoor.model(n, "ceiling_bar", [white], Vector3(-hw + hw * 2.0 * (i + 1) / cols, high, 0), PI / 2.0, Vector3(hd * 2.0 - 0.26, 1, 1))
			for k in rows - 1:  # A little lower, so that nothing flickers where two bars cross.
				Indoor.model(n, "ceiling_bar", [white], Vector3(0, high, -hd + hd * 2.0 * (k + 1) / rows), 0.0, Vector3(hw * 2.0 - 0.26, 1.04, 0.97))
	# A rail at the height of a chair, with panels under it.
	if luck % 4 == 0:
		for i: int in [1, 3]:
			strip.call("chair_rail", skirt, walls[i][0], walls[i][1], 0.95)
			var long: float = hd * 2.0 - 0.4
			var count := maxi(1, int(long / 0.9))
			for k in count:
				var s := 1.0 if i == 1 else -1.0
				Indoor.model(n, "wall_panel", [skirt], Vector3(s * (hw - t), 0.53, (k - (count - 1) / 2.0) * long / count), -s * PI / 2.0, Vector3(long / count - 0.16, 0.6 / 0.625, 1))

## A shop counter: panels in front, a stone top with a round edge and a till. What stands on it are goods: Interiors._counter().
static func counter(n: Node3D, wide: float, tone: Color) -> void:
	var c := tone.lerp(Color("8a6748"), 0.6)
	var top := Color("e6dfd2")
	var count := maxi(1, roundi(wide / 0.95))
	for i in count:
		Indoor.model(n, "counter", [c, top], Vector3((i - (count - 1) / 2.0) * wide / count, 0, 0), 0.0, Vector3(wide / count, 1, 1))
	Indoor.model(n, "counter_end", [c, top], Vector3(wide / 2.0 + 0.02, 0, 0))
	Indoor.model(n, "counter_end", [c, top], Vector3(-wide / 2.0 - 0.02, 0, 0), PI)
	Indoor.model(n, "till", [], Vector3(wide * 0.30, 1.008, 0))

## A computer with its keyboard, on a table top at the origin. The user sits at -Z of it.
static func computer(n: Node3D) -> void:
	Indoor.model(n, "computer", [Color.WHITE, Color("3f6f8c")])

## An open wall unit with four boards 0.52 apart, the lowest at 0.116, for goods. Its back is at -Z.
static func rack(n: Node3D, long: float, wood: Color) -> void:
	_bays(n, "rack", Vector3(long, 2.18, 0.44), Vector3(1.1, 2.18, 0.44), [wood])

## A bed on wheels for a sick person: 2 m long along X, the head at +X when `s` is 1.
static func sick_bed(n: Node3D, s: float, tone: Color) -> void:
	Indoor.model(n, "sick_bed", [tone.lerp(CREAM, 0.35)], Vector3.ZERO, 0.0 if s > 0.0 else PI)

## A flat lamp let into the ceiling of a big room.
static func panel_lamp(n: Node3D) -> void:
	Indoor.model(n, "panel_lamp", [])
	Indoor.glow(n, "panel_glow", Color("fdfaf0"), 1.1)

static func wheelchair(n: Node3D) -> void:
	Indoor.model(n, "wheelchair", [])

## A steel trolley with bowls, bottles and folded cloth.
static func trolley(n: Node3D) -> void:
	Indoor.model(n, "trolley", [])

## A long reading table with green lamps, chairs on both sides are placed by the room.
static func reading_table(n: Node3D, long: float) -> void:
	Indoor.model(n, "reading_table", [WALNUT], Vector3.ZERO, 0.0, Vector3(long / 3.0, 1, 1))

## A leaf of a wooden door round the origin: panels on both sides and a handle, which keeps its own size. `side` is where the handle is.
static func door_leaf(n: Node3D, size: Vector3, c: Color, side: float) -> void:
	var wide := size.x > 0.95
	Indoor.model(n, "door_leaf2" if wide else "door_leaf1", [c], Vector3.ZERO, 0.0, size / Vector3(1.2 if wide else 0.7, 2.3, 0.05))
	for z: float in [1.0, -1.0]:
		Indoor.model(n, "door_handle", [], Vector3(side * (size.x / 2.0 - 0.055), 1.05 - size.y / 2.0, z * size.z / 2.0), 0.0, Vector3(side, 1, z))

# --- Masjid, barber, playground ----------------------------------------------

## The bookcase for copies of the Qur'an: arched bays between turned columns, a cornice with a crest, cupboards below.
static func quran_case(n: Node3D, s: Vector3, wood := WALNUT) -> void:
	Indoor.model(n, "quran_case", [wood], Vector3.ZERO, 0.0, s / Vector3(1.6, 2.0, 0.40))

## A folding stand of two carved boards that cross, with an open copy of the Qur'an. The reader sits at -Z.
static func rehal(n: Node3D, high := 0.34, wood := Color("7a5030")) -> void:
	Indoor.model(n, "rehal", [wood], Vector3.ZERO, 0.0, Vector3.ONE * high / 0.34)

static func shoe_rack(n: Node3D, long: float) -> void:
	Indoor.model(n, "shoe_rack", [OAK], Vector3.ZERO, 0.0, Vector3(long / 1.6, 1, 1))

## A mirror with bulbs over a shelf with drawers, bottles and brushes. Stands with its back at -Z.
static func barber_station(n: Node3D, wood := WALNUT) -> void:
	Indoor.model(n, "barber_station", [wood])
	Indoor.glow(n, "barber_glow", Color("fff0cf"), 1.3)

## A barber's chair, on a round foot with a pump, a footrest and a headrest. The sitter looks to +Z.
static func barber_chair(n: Node3D, c: Color) -> void:
	Indoor.model(n, "barber_chair", [c])

## A playhouse on posts with a ladder, a roof and a curved slide that runs to -Z.
static func slide(n: Node3D) -> void:
	Indoor.model(n, "slide", [])

# --- Instead of the simple models --------------------------------------------

const MADE := ["loungeSofa", "loungeSofaLong", "loungeChair", "tableCoffee", "table", "sideTable", "desk", "chairCushion", "chairDesk", "bookcaseOpen", "cabinetBedDrawerTable", "cabinetTelevision", "bedSingle", "kitchenCabinet", "kitchenCabinetDrawer", "kitchenSink",
	"kitchenStove", "kitchenCabinetUpper", "hoodModern", "pottedPlant", "plantSmall1", "coatRackStanding", "rugRectangle", "rugRounded", "speaker", "trashcan", "bathroomSink", "toilet", "washer"]

## Builds the detailed piece for one of the old model names in the same space. `tint` holds the colours asked for.
static func make(n: Node3D, item: String, s: Vector3, tint: Dictionary) -> void:
	n.set_meta("inside", true)
	var cloth := Color(str(tint.get("carpet", "5b7685")))
	var wood := Color(str(tint.get("wood", "a57a52")))
	match item:
		"loungeSofa", "loungeSofaLong": sofa(n, s, cloth)
		"loungeChair": sofa(n, s, cloth, 1)
		"tableCoffee":
			var long := s.x >= s.z
			Indoor.model(n, "coffee_table", [wood], Vector3.ZERO, 0.0 if long else PI / 2.0, Vector3(maxf(s.x, s.z) / 1.2, s.y / 0.40, minf(s.x, s.z) / 0.65))
		"table": table(n, s, wood)
		"sideTable", "cabinetBedDrawerTable": Indoor.model(n, "side_table", [wood], Vector3.ZERO, 0.0, s / Vector3(0.55, 0.55, 0.42))
		"desk": Indoor.model(n, "desk", [wood], Vector3.ZERO, PI, s / Vector3(1.5, 0.755, 0.75))
		"chairCushion": chair(n, s, wood, cloth)
		"chairDesk": office_chair(n, s, cloth)
		"bookcaseOpen": bookcase(n, s, wood)
		"cabinetTelevision": tv_unit(n, s, wood)
		"bedSingle": bed(n, Vector3(s.x, maxf(s.y, 1.0), s.z), wood, cloth)
		"kitchenCabinet": unit(n, "cupboard", s, wood, Color("4b4f54"))
		"kitchenCabinetDrawer": unit(n, "drawers", s, wood, Color("4b4f54"))
		"kitchenSink": unit(n, "sink", s, wood, Color("4b4f54"))
		"kitchenStove": unit(n, "stove", s, wood, Color("4b4f54"))
		"kitchenCabinetUpper": wall_unit(n, s, wood)
		"hoodModern": hood(n, s.x)
		"pottedPlant": pot_plant(n, maxf(s.y, 0.9), s.x * 0.42)
		"plantSmall1": pot_plant(n, maxf(s.y, 0.26), s.x * 0.45, Color("e9e2cf"))
		"coatRackStanding": coat_rack(n, s.y)
		"rugRectangle", "rugRounded": rug(n, Vector2(s.x, s.z), cloth, Color(str(tint.get("carpetDarker", "46606e"))))
		"speaker": speaker(n, s)
		"trashcan": bin(n, s.y, s.x / 2.0)
		"bathroomSink": basin(n, s)
		"toilet": toilet(n, s)
		"washer": washer(n, s)

## The floor of a room, `lift` above the street, and as solid as it looks: feet and dropped things rest on what one sees.
## `skin`: which floor one sees (skins in kit.gd), -1 leaves it to the colour.
static func ground(w: Node3D, size: Vector2, at: Vector3, color: Color, lift := 0.03, skin := -1) -> void:
	w._flat(size, at, color, lift)
	if skin >= 0:
		w.get_child(-1).set_meta("skin", skin)
	Kit.block(w, Vector3(size.x, lift, size.y), at + Vector3(0, lift / 2.0, 0))
