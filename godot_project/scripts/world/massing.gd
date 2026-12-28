extends RefCounted
## The shapes of the buildings. Each house is made of parts, and a part is any outline drawn up from one height to
## another. Walls, windows, ledges and roofs follow the outline. The same house always gets the same shape.
## The outline never leaves the plot, apart from bays that hang over the pavement above the ground floor.

const Kit := preload("res://scripts/world/kit.gd")
const Facade := preload("res://scripts/world/facade.gd")
const STEP := 3.1
const SHAPES := {
	"tower": ["steps", "drum", "twin", "chamfer", "round", "hex", "slant", "steps", "cross", "crown"],
	"mid": ["L", "U", "round", "steps", "bays", "loggia", "cross", "court", "chamfer", "hip", "L", "bays"],
	"low": ["L", "loggia", "hip", "round", "vault", "bays", "steps"],
	"old": ["dome", "court", "loggia", "L", "dome", "vault", "room"],
	"bazaar": ["dome", "vault", "domes", "room", "vault"],
	"front": ["U_back", "L_back", "hip", "loggia"],
	"house": ["L_back", "loggia", "hip", "room", "steps", "L"],
	"far": ["steps", "drum", "twin", "chamfer", "hex", "slant", "box", "cross", "crown"]}

## Mouldings from top to bottom: how far out of the wall, and how high above the line they are given for.
const CORNICE := [[0.0, -0.01], [0.30, -0.01], [0.315, -0.03], [0.315, -0.085], [0.29, -0.10], [0.275, -0.14], [0.235, -0.19], [0.18, -0.225], [0.165, -0.235], [0.165, -0.30], [0.14, -0.315], [0.125, -0.35], [0.085, -0.395], [0.06, -0.405], [0.06, -0.46], [0.035, -0.48], [0.0, -0.48]]
const BAND := [[0.0, 0.10], [0.13, 0.085], [0.14, 0.07], [0.14, 0.02], [0.115, 0.0], [0.09, -0.045], [0.05, -0.075], [0.045, -0.11], [0.0, -0.11]]
const STRING := [[0.0, 0.05], [0.055, 0.04], [0.065, 0.02], [0.065, -0.01], [0.04, -0.045], [0.0, -0.05]]

static var last_shape := ""

## `kind` is a list in SHAPES or the name of one shape. `near` is false for the far city: no small pieces there.
## `ground` is how high the full plot is built over before the shape begins.
static func build(w: Node3D, c: Vector3, size: Vector3, color: Color, kind: String, near := true, ground := -1.0, solid := true) -> void:
	var luck := absi(hash(Vector2i(roundi(c.x * 2.0), roundi(c.z * 2.0))) * 7 + 3)
	var shape: String = SHAPES[kind][luck % SHAPES[kind].size()] if SHAPES.has(kind) else kind
	var h := size.y
	if h < 5.0 and shape in ["U", "cross", "court", "twin", "drum", "bays", "U_back"]:
		shape = "L_back" if kind == "front" else "room"
	if h < 5.5 and shape == "loggia":
		shape = "room" if h < 3.5 else "loggia"
	last_shape = shape
	var g := ground
	if g < 0.0:
		g = 3.4 if c.y == 0.0 and h > 5.5 else 0.0
	var parts := _parts(shape, size, g, luck)
	for p: Dictionary in parts:
		if kind == "tower" and ground > 0.0 and p["y0"] <= 0.0 and p["y1"] <= ground + 0.1:
			p["blind"] = true  # The glass lobby stands in front of it.
		_part(w, c, p, size, color, luck, near, solid)

# --- Outlines ----------------------------------------------------------------

static func _rect(x0: float, z0: float, x1: float, z1: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1)])

## A rectangle with some corners rounded off. `cut` one straight line makes a slanted corner.
static func _round(hx: float, hz: float, r: float, corners: Array, cuts: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 4:
		var s := Vector2([-1, 1, 1, -1][i], [-1, -1, 1, 1][i])
		var corner := s * Vector2(hx, hz)
		if not corners.has(i):
			out.append(corner)
			continue
		var mid := corner - s * r
		var from := [PI, -PI / 2.0, 0.0, PI / 2.0][i] as float
		for k in cuts + 1:
			var a := from + PI / 2.0 * k / cuts
			out.append(mid + Vector2(cos(a), sin(a)) * r)
	return out

static func _circle(rx: float, rz: float, n: int, turn := 0.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n:
		out.append(Vector2(cos(TAU * i / n + turn) * rx, sin(TAU * i / n + turn) * rz))
	return out

static func _flip(p: PackedVector2Array, fx: float, fz: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for v in p:
		out.append(v * Vector2(fx, fz))
	return out

# --- Shapes ------------------------------------------------------------------

static func _parts(shape: String, size: Vector3, g: float, luck: int) -> Array:
	var hx := size.x / 2.0
	var hz := size.z / 2.0
	var h := size.y
	var all := _rect(-hx, -hz, hx, hz)
	var fx := 1.0 if luck / 7 % 2 == 0 else -1.0
	var fz := 1.0 if luck / 13 % 2 == 0 else -1.0
	var floors := maxi(1, int((h - g) / STEP))
	var base := [{"poly": all, "y0": 0.0, "y1": g, "roof": "terrace"}] if g > 0.0 else []
	match shape:
		"L", "L_back":
			if shape == "L_back":
				fz = -1.0  # The missing corner is behind.
			var x := hx * 0.10
			var z := hz * 0.05
			var poly := PackedVector2Array([Vector2(-hx, -hz), Vector2(hx, -hz), Vector2(hx, z), Vector2(x, z), Vector2(x, hz), Vector2(-hx, hz)])
			if g == 0.0:  # Over a room: the corner is a terrace.
				return [{"poly": _flip(_rect(x, z, hx, hz), fx, fz), "y0": 0.0, "y1": 0.12, "roof": "terrace", "blind": true}, {"poly": _flip(poly, fx, fz), "y0": 0.0, "y1": h, "roof": "flat"}]
			return base + [{"poly": _flip(poly, fx, fz), "y0": g, "y1": h, "roof": "flat"}]
		"U", "U_back":
			if shape == "U_back":
				fz = -1.0
			var x := hx * 0.36
			var z := -hz * 0.15
			var poly := PackedVector2Array([Vector2(-hx, -hz), Vector2(hx, -hz), Vector2(hx, hz), Vector2(x, hz), Vector2(x, z), Vector2(-x, z), Vector2(-x, hz), Vector2(-hx, hz)])
			var floor_ := [] if g > 0.0 else [{"poly": _flip(_rect(-x, z, x, hz), fx, fz), "y0": 0.0, "y1": 0.12, "roof": "terrace", "blind": true}]
			return base + floor_ + [{"poly": _flip(poly, fx, fz), "y0": g, "y1": h, "roof": "flat"}]
		"cross":
			var x := hx * 0.52
			var z := hz * 0.52
			return base + [{"poly": PackedVector2Array([Vector2(-x, -hz), Vector2(x, -hz), Vector2(x, -z), Vector2(hx, -z), Vector2(hx, z), Vector2(x, z), Vector2(x, hz), Vector2(-x, hz), Vector2(-x, z), Vector2(-hx, z), Vector2(-hx, -z), Vector2(-x, -z)]), "y0": g, "y1": h, "roof": "flat"}]
		"steps":
			var out := base.duplicate()
			var levels := clampi(floors / (4 if h > 19.0 else 1), 2, 4) if floors > 1 else 1
			var y := g
			for i in levels:
				var k := float(i) / maxi(levels, 1)
				var top := h if i == levels - 1 else g + roundf(floors * (i + 1.0) / levels) * STEP
				if floors == 1:
					k = 0.35
				var deep := 1.05 * k if h < 19.0 else 0.62 * k
				out.append({"poly": _flip(_rect(-hx, -hz, hx * (1.0 - deep * 0.7), hz * (1.0 - deep)), fx, fz), "y0": y, "y1": top, "roof": "flat" if i == levels - 1 else "terrace"})
				y = top
			return out
		"round":
			var r := minf(hx, hz) * 0.75
			var corners := [[0, 1, 2, 3], [luck / 5 % 4], [1, 2], [0, 2]][luck / 11 % 4] as Array
			return [{"poly": _round(hx, hz, r, corners, clampi(int(r * 1.57 / 1.9), 2, 7)), "y0": 0.0, "y1": h, "roof": "flat"}]
		"chamfer":
			return [{"poly": _round(hx, hz, minf(hx, hz) * 0.55, [0, 1, 2, 3], 1), "y0": 0.0, "y1": h, "roof": "crown" if h > 19.0 else "flat"}]
		"drum":
			var n := clampi(int(minf(hx, hz) * TAU / 2.1), 12, 26)
			return base + [{"poly": _circle(hx * 0.97, hz * 0.97, n), "y0": g, "y1": h * 0.8, "roof": "terrace"}, {"poly": _circle(hx * 0.68, hz * 0.68, maxi(10, n - 6)), "y0": h * 0.8, "y1": h, "roof": "mast"}]
		"hex":
			return base + [{"poly": _circle(hx, hz, 6, PI / 6.0 if hx < hz else 0.0), "y0": g, "y1": h, "roof": "crown"}]
		"twin":
			var z := hz * 0.86
			var long := size.x >= size.z
			var a := _rect(-hx, -z, -hx * 0.14, z) if long else _rect(-hx * 0.86, -hz, hx * 0.86, -hz * 0.14)
			var b := _rect(hx * 0.14, -z, hx, z) if long else _rect(-hx * 0.86, hz * 0.14, hx * 0.86, hz)
			return [{"poly": all, "y0": 0.0, "y1": g + STEP, "roof": "terrace"}, {"poly": _flip(a, fx, fz), "y0": g + STEP, "y1": h, "roof": "mast"}, {"poly": _flip(b, fx, fz), "y0": g + STEP, "y1": g + STEP + floorf((h - g - STEP) * 0.66 / STEP) * STEP, "roof": "flat"},
				{"poly": _flip(_rect(-hx * 0.2, -hz * 0.3, hx * 0.2, hz * 0.3), fx, fz) if long else _flip(_rect(-hx * 0.3, -hz * 0.2, hx * 0.3, hz * 0.2), fx, fz), "y0": g + STEP * 4.0, "y1": g + STEP * 5.0, "roof": "none"}]
		"slant":
			return [{"poly": _round(hx, hz, minf(hx, hz) * 0.45, [0, 2], 4), "y0": 0.0, "y1": h, "roof": "slant"}]
		"crown":
			return base + [{"poly": _rect(-hx * 0.94, -hz * 0.94, hx * 0.94, hz * 0.94), "y0": g, "y1": h, "roof": "crown", "fins": true}]
		"bays":
			var out := base + [{"poly": all, "y0": g, "y1": h, "roof": "flat"}]
			for side in 4:
				var wide := size.x if side % 2 == 0 else size.z
				var deep := hz if side % 2 == 0 else hx
				var count := int(wide / 6.5)
				for i in count:
					var x := (i - (count - 1) / 2.0) * 6.2
					var bay := PackedVector2Array([Vector2(x - 1.5, deep - 0.3), Vector2(x - 1.1, deep + 0.85), Vector2(x + 1.1, deep + 0.85), Vector2(x + 1.5, deep - 0.3)])
					var turned := PackedVector2Array()
					for v in bay:
						turned.append(v.rotated(side * PI / 2.0))
					out.append({"poly": turned, "y0": maxf(g, 0.4) + 0.05, "y1": h - (STEP if luck % 2 == 0 and floors > 2 else 0.9), "roof": "cap"})
			return out
		"court":
			var x := hx * 0.36
			var z := hz * 0.36
			var low := maxf(g + STEP, h - STEP)
			return base + [{"poly": _rect(-hx, -hz, -x, hz), "y0": g, "y1": h, "roof": "flat"}, {"poly": _rect(x, -hz, hx, hz), "y0": g, "y1": h, "roof": "flat"}, {"poly": _rect(-x, -hz, x, -z), "y0": g, "y1": low, "roof": "terrace"}, {"poly": _rect(-x, z, x, hz), "y0": g, "y1": h if luck % 2 == 0 else low, "roof": "flat"}]
		"loggia":  # An open gallery round the top floor.
			var top := h - 3.0
			var out := [{"poly": all, "y0": 0.0, "y1": top, "roof": "none"}] if top > 0.4 else []
			out.append({"poly": _rect(-hx + 1.7, -hz + 1.7, hx - 1.7, hz - 1.7), "y0": maxf(top, 0.0), "y1": h - 0.25, "roof": "none"})
			out.append({"poly": all, "y0": h - 0.35, "y1": h, "roof": "flat", "blind": true, "columns": maxf(top, 0.0)})
			return out
		"plain":
			return [{"poly": all, "y0": 0.0, "y1": h, "roof": "none"}]
		"hip", "vault", "dome", "domes", "room":
			return [{"poly": all, "y0": 0.0, "y1": h, "roof": shape}]
	return [{"poly": all, "y0": 0.0, "y1": h, "roof": "flat"}]

# --- One part ----------------------------------------------------------------

static func _part(w: Node3D, c: Vector3, p: Dictionary, size: Vector3, color: Color, luck: int, near: bool, solid := true) -> void:
	var poly: PackedVector2Array = p["poly"]
	var y0: float = p["y0"]
	var y1: float = p["y1"]
	if y1 - y0 < 0.05:
		return
	if Geometry2D.is_polygon_clockwise(poly):
		poly.reverse()
	var walls := Kit.mat(color)
	var roof_mat := Kit.mat(Color("a9a49a").lerp(color, 0.2))
	# Close to the player the wall is put together from sections, with the windows set back in it.
	var inner := PackedVector2Array()
	if near and not p.has("blind") and p["roof"] != "cap" and y1 - y0 >= 2.6:
		var all := Geometry2D.offset_polygon(poly, -Facade.DEEP, Geometry2D.JOIN_MITER)
		if all.size() == 1:
			inner = all[0]
			if Geometry2D.is_polygon_clockwise(inner):
				inner.reverse()
	var painted := not near and not p.has("blind") and y1 - y0 > 6.0
	if painted:
		w.towers.append([c, poly, y0, y1, color, luck % 4])
		_lid(w, c, poly, y1, roof_mat)
	elif inner.is_empty():
		prism(w, c, poly, y0, y1, walls, near and solid, roof_mat)
	else:
		var skin := Kit.skin_for(color, 0.9, false, Vector3(9, 9, 9))
		prism(w, c, inner, y0, y1, walls, false)
		w.get_child(w.get_child_count() - 1).set_meta("skin", skin)
		_lid(w, c, poly, y1, roof_mat)
		if c.y + y0 > 0.0:
			_lid(w, c, poly, y0, roof_mat, Vector3.DOWN)
		if solid:
			_solid(w, c, poly, y0, y1)
		_sections(w, c, poly, y0, y1, color, skin, walls)
	var trim := Kit.mat(Facade.trim_of(color))
	if not p.has("blind") and inner.is_empty() and not painted:
		_windows(w, c, poly, y0, y1, color, near)
	if not near:
		if painted:  # A rim, and a house for the machines on the roof.
			ledge(w, c, poly, y1 + 0.25, 1.1, 0.12, trim)
			_lid(w, c, poly, y1 + 0.82, roof_mat)
			if p["roof"] == "flat":
				var box := Rect2(poly[0], Vector2.ZERO)
				for q in poly:
					box = box.expand(q)
				Kit.box(w, Vector3(box.size.x * 0.4, 2.6, box.size.y * 0.35), c + Vector3(box.get_center().x, y1 + 2.0, box.get_center().y), roof_mat)
		_roof(w, c, poly, y1 + (0.8 if painted else 0.0), p["roof"], color, luck, false)
		return
	if y1 - y0 > 2.4 and p["roof"] != "cap":
		moulding(w, c, poly, y1, CORNICE, trim)
		var step: float = _floors(y1 - y0)[1] if not inner.is_empty() else STEP
		var y := y0 + step + 0.12
		var every := 1 if luck % 3 != 0 else 100
		var i := 0
		while y < y1 - 2.0:
			if i == 0 or every == 1:
				moulding(w, c, poly, y, BAND if i == 0 else STRING, trim)
			y += step
			i += 1
		if poly.size() == 4 and luck % 2 == 1 and p["roof"] in ["flat", "none"] and size.x * size.z < _area(poly) * 1.05:
			Facade.pipes(w, c, Vector3(size.x, y1, size.z), color)
		if poly.size() == 4 and luck % 2 == 0:
			_corner_stones(w, c, poly, y0 if y0 > 0.0 else 0.8, y1 - 0.6, trim)
	if p.has("fins"):
		_along(poly, 2.6, 0.0, func(at: Vector2, out: Vector2) -> void:
			var fin := Kit.box(w, Vector3(0.14, y1 - y0 + 1.6, 0.5), c + Vector3(at.x + out.x * 0.2, (y0 + y1) / 2.0 + 0.8, at.y + out.y * 0.2), Kit.mat(Color("d9dbdb"), 0.5))
			fin.rotation.y = atan2(out.x, out.y))
	if p.has("columns"):
		_colonnade(w, c, poly, p["columns"], y0, trim)
	_roof(w, c, poly, y1, p["roof"], color, luck, true)

## How many floors of windows fit in a height, and how high each is.
static func _floors(h: float) -> Array:
	var rows := maxi(1, ceili((h - 2.61) / STEP))
	return [rows, minf(STEP, h / rows)]

static func _area(poly: PackedVector2Array) -> float:
	var sum := 0.0
	for i in poly.size():
		sum += poly[i].cross(poly[(i + 1) % poly.size()])
	return absf(sum) / 2.0

## A flat sheet over an outline.
static func _lid(w: Node3D, c: Vector3, poly: PackedVector2Array, y: float, m: Material, way := Vector3.UP) -> void:
	var v := PackedVector3Array()
	var idx := Geometry2D.triangulate_polygon(poly)
	for i in range(0, idx.size(), 3):
		var t := [poly[idx[i]], poly[idx[i + 1]], poly[idx[i + 2]]]
		if ((t[1] - t[0]).cross(t[2] - t[0]) < 0.0) == (way.y > 0.0):
			t.reverse()
		for k: Vector2 in t:
			v.append(Vector3(k.x, y, k.y))
	var n := PackedVector3Array()
	n.resize(v.size())
	n.fill(way)
	Kit.put(w, Kit.shaped(v, n), m, c).set_meta("skin", 2)

## What people and cars run into: the outline, a floor and a roof, without any of the small things.
static func _solid(w: Node3D, c: Vector3, poly: PackedVector2Array, y0: float, y1: float) -> void:
	var v := PackedVector3Array()
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		for p: Vector3 in [Vector3(a.x, y0, a.y), Vector3(b.x, y0, b.y), Vector3(b.x, y1, b.y), Vector3(a.x, y0, a.y), Vector3(b.x, y1, b.y), Vector3(a.x, y1, a.y)]:
			v.append(p)
	for k: int in Geometry2D.triangulate_polygon(poly):
		v.append(Vector3(poly[k].x, y1, poly[k].y))
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(v)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	var body := StaticBody3D.new()
	body.position = c
	body.add_child(cs)
	w.add_child(body)
	_hides(w, c, poly, y0, y1)

## What stands behind a closed building is not drawn: a plain body a hand's breadth inside its walls covers it.
static func _hides(w: Node3D, c: Vector3, poly: PackedVector2Array, y0: float, y1: float) -> void:
	if y1 - y0 < 2.8 or _area(poly) < 20.0:
		return
	for inner: PackedVector2Array in Geometry2D.offset_polygon(poly, -0.35):
		var v := PackedVector3Array()
		var at := PackedInt32Array()
		for p in inner:
			v.append(Vector3(p.x, y0, p.y))
			v.append(Vector3(p.x, y1 - 0.35, p.y))
		for i in inner.size():
			var a := i * 2
			var b := (i + 1) % inner.size() * 2
			at.append_array([a, b, b + 1, a, b + 1, a + 1])
		for k: int in Geometry2D.triangulate_polygon(inner):
			at.append(k * 2 + 1)
		var shape := ArrayOccluder3D.new()
		shape.set_arrays(v, at)
		var one := OccluderInstance3D.new()
		one.occluder = shape
		one.position = c
		w.add_child(one)

## Covers a wall with sections of one window and one floor each, as modelled in Blender. Only what is left at sharp corners and
## under the roof is plain wall.
static func _sections(w: Node3D, c: Vector3, poly: PackedVector2Array, y0: float, y1: float, tone: Color, skin: int, walls: Material) -> void:
	var house := absi(hash(Vector2i(roundi(c.x), roundi(c.z))))
	var style: String = Facade.STYLES[Facade.style_for(c)]
	var tall := y1 - y0 > 12.0
	if tall:
		style = ["glass", "glass", "office", style][house % 4]
	var floors := _floors(y1 - y0)
	var rows: int = floors[0]
	var step: float = floors[1]
	var many: int = [0, 2, 3, 4, 0, 3][absi(hash(Vector2i(roundi(c.x) + 5, roundi(c.z)))) % 6]
	var street := c.y + y0 < 0.1
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var count := poly.size()
	for i in count:
		var a := poly[i]
		var b := poly[(i + 1) % count]
		var long := a.distance_to(b)
		var d := (b - a) / long
		var out := Vector3(d.y, 0, -d.x)
		var before := (a - poly[(i - 1 + count) % count]).normalized()
		var after := (poly[(i + 2) % count] - b).normalized()
		var m0 := 0.5 if d.dot(before) < 0.8 else 0.0
		var m1 := 0.5 if d.dot(after) < 0.8 else 0.0
		var room := long - m0 - m1
		var many_x := maxi(1 if room > 1.35 else 0, roundi(room / 2.6))
		var wide := minf(room / maxi(many_x, 1), 3.1)
		if many_x > 0:  # What is too wide for the sections goes to the corners.
			var rest := (room - wide * many_x) / 2.0
			m0 += rest
			m1 += rest
		var plain := func(x0: float, x1: float, low: float, high: float) -> void:
			if x1 - x0 < 0.01 or high - low < 0.01:
				return
			var p := a + d * x0
			var q := a + d * x1
			var t := [Vector3(p.x, low, p.y), Vector3(q.x, low, q.y), Vector3(q.x, high, q.y), Vector3(p.x, high, p.y)]
			var order := [0, 1, 2, 0, 2, 3]
			if ((t[2] as Vector3) - t[0]).cross((t[1] as Vector3) - t[0]).dot(out) < 0.0:
				order.reverse()
			for k: int in order:
				v.append(t[k])
				n.append(out)
		if many_x == 0:
			plain.call(0.0, long, y0, y1)
			continue
		plain.call(0.0, m0, y0, y1)
		plain.call(long - m1, long, y0, y1)
		plain.call(m0, long - m1, y0 + step * rows, y1)
		var grid := Basis(Vector3.UP.cross(out), Vector3.UP, out).scaled_local(Vector3(wide / 2.6, step / STEP, 1.0))
		var luck := absi(hash(Vector3i(roundi(c.x), roundi(c.z), i)))
		for row in rows:
			var y := y0 + step * row + 1.7 * step / STEP
			for k in many_x:
				var p := a + d * (m0 + wide * (k + 0.5))
				var place := Transform3D(grid, c + Vector3(p.x, y, p.y) - out * (Facade.DEEP - 0.02))
				var own := absi(hash(Vector3i(luck % 1000, k, row)))
				var kind := style
				if street and row == 0:
					kind = ["low_window", "low_window", "shutter", "low_window", "blank"][own % 5]
				elif not tall and many > 0 and long > 4.0 and c.y + y > 3.6 and (k + luck) % many == 0:
					kind = style + "_door"
					w.porches.append(["lived" if own % 3 == 0 else "balcony", Transform3D(grid.orthonormalized(), place.origin + out * (Facade.DEEP - 0.02) - Vector3(0, 1.45 * step / STEP, 0)), Facade.trim_of(tone)])
				elif not tall and c.y + y > 3.0 and own % 9 == 0:
					w.porches.append(["cooler", Transform3D(grid.orthonormalized(), place.origin + out * (Facade.DEEP + 0.24) - Vector3(0, 1.22, 0)), Color.WHITE])
				elif not tall and c.y + y > 3.0 and own % 9 == 1:
					w.porches.append(["flowers", Transform3D(grid.orthonormalized(), place.origin + out * (Facade.DEEP + 0.13) - Vector3(0, 0.66, 0)), Color.WHITE])
				Facade.bay(w, kind, place, tone, skin)
	if v.size() > 0:
		Kit.put(w, Kit.shaped(v, n), walls, c).set_meta("skin", skin)

## Walls round an outline, with a lid. Where the outline bends only a little, the wall is smooth.
static func prism(w: Node3D, c: Vector3, poly: PackedVector2Array, y0: float, y1: float, m: Material, solid: bool, lid: Material = null) -> void:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var count := poly.size()
	var outs: Array[Vector2] = []
	for i in count:
		var d := (poly[(i + 1) % count] - poly[i]).normalized()
		outs.append(Vector2(d.y, -d.x))
	for i in count:
		var a := poly[i]
		var b := poly[(i + 1) % count]
		var o := outs[i]
		var before := outs[(i - 1 + count) % count]
		var after := outs[(i + 1) % count]
		var na := (o + before).normalized() if o.dot(before) > 0.82 else o
		var nb := (o + after).normalized() if o.dot(after) > 0.82 else o
		var p := [Vector3(a.x, y0, a.y), Vector3(b.x, y0, b.y), Vector3(b.x, y1, b.y), Vector3(a.x, y1, a.y)]
		var q := [Vector3(na.x, 0, na.y), Vector3(nb.x, 0, nb.y), Vector3(nb.x, 0, nb.y), Vector3(na.x, 0, na.y)]
		var order := [0, 1, 2, 0, 2, 3]
		if ((p[2] as Vector3) - p[0]).cross((p[1] as Vector3) - p[0]).dot(Vector3(o.x, 0, o.y)) < 0.0:
			order.reverse()
		for k: int in order:
			v.append(p[k])
			n.append(q[k])
	var tops := PackedVector3Array()
	var idx := Geometry2D.triangulate_polygon(poly)
	for i in range(0, idx.size(), 3):
		var t := [poly[idx[i]], poly[idx[i + 1]], poly[idx[i + 2]]]
		if (t[1] - t[0]).cross(t[2] - t[0]) < 0.0:
			t.reverse()
		for k: Vector2 in t:
			tops.append(Vector3(k.x, y1, k.y))
		if y0 > 0.0:
			for k: Vector2 in [t[2], t[1], t[0]]:
				v.append(Vector3(k.x, y0, k.y))
				n.append(Vector3.DOWN)
	if lid == null:
		v.append_array(tops)
		for i in tops.size():
			n.append(Vector3.UP)
	else:
		var ups := PackedVector3Array()
		ups.resize(tops.size())
		ups.fill(Vector3.UP)
		Kit.put(w, Kit.shaped(tops, ups), lid, c, solid).set_meta("skin", 2)
	Kit.put(w, Kit.shaped(v, n), m, c, solid)

static func ledge(w: Node3D, c: Vector3, poly: PackedVector2Array, y: float, high: float, out: float, m: Material) -> void:
	var wide := Geometry2D.offset_polygon(poly, out, Geometry2D.JOIN_MITER)
	if wide.size() == 0:
		return
	if Geometry2D.is_polygon_clockwise(wide[0]):
		wide[0].reverse()
	var first := w.get_child_count()
	prism(w, c, wide[0], y - high / 2.0, y + high / 2.0, m, false)
	w.get_child(first).set_meta("skin", 1)

## A profile drawn once round the outline, with clean corners.
static func moulding(w: Node3D, c: Vector3, poly: PackedVector2Array, y: float, profile: Array, m: Material) -> void:
	var count := poly.size()
	var push := PackedVector2Array()
	for i in count:
		var a := (poly[i] - poly[(i - 1 + count) % count]).normalized()
		var b := (poly[(i + 1) % count] - poly[i]).normalized()
		var na := Vector2(a.y, -a.x)
		var s := (na + Vector2(b.y, -b.x)).normalized()
		push.append(s / maxf(0.35, s.dot(na)))
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	for i in count:
		var k := (i + 1) % count
		var d := (poly[k] - poly[i]).normalized()
		var out := Vector2(d.y, -d.x)
		for j in profile.size() - 1:
			var p: Array = profile[j]
			var q: Array = profile[j + 1]
			var o0: float = p[0]
			var o1: float = q[0]
			var y0: float = y + float(p[1])
			var y1: float = y + float(q[1])
			var a0 := poly[i] + push[i] * o0
			var b0 := poly[k] + push[k] * o0
			var a1 := poly[i] + push[i] * o1
			var b1 := poly[k] + push[k] * o1
			var way := Vector3(out.x * (y0 - y1), o1 - o0, out.y * (y0 - y1)).normalized()
			var points := [Vector3(a0.x, y0, a0.y), Vector3(b0.x, y0, b0.y), Vector3(b1.x, y1, b1.y), Vector3(a1.x, y1, a1.y)]
			var order := [0, 1, 2, 0, 2, 3]
			if ((points[2] as Vector3) - points[0]).cross((points[1] as Vector3) - points[0]).dot(way) < 0.0:
				order = [0, 2, 1, 0, 3, 2]
			for e: int in order:
				v.append(points[e])
				n.append(way)
	Kit.put(w, Kit.shaped(v, n), m, c, false).set_meta("skin", 1)

## Calls `each` with places along the outline, `gap` apart, and the way the wall looks there.
static func _along(poly: PackedVector2Array, gap: float, inset: float, each: Callable) -> void:
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		var d := (b - a).normalized()
		var out := Vector2(d.y, -d.x)
		var long := a.distance_to(b)
		var count := maxi(1, int(long / gap))
		for k in count:
			each.call(a + d * long * (k + 0.5) / count - out * inset, out)

static func _windows(w: Node3D, c: Vector3, poly: PackedVector2Array, y0: float, y1: float, tone: Color, near: bool) -> void:
	var style := Facade.style_for(c)
	# Half of the towers have fronts of glass from floor to floor.
	var sheer := y1 - y0 > 12.0 and absi(hash(Vector2i(c.x, c.z))) % 2 == 0
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		var long := a.distance_to(b)
		var d := (b - a) / long
		var out := Vector3(d.y, 0, -d.x)
		var n := int((long - 0.6) / 2.6)
		if n == 0 and long > 1.75:
			n = 1
		var y := y0 + 1.7
		# Balconies stand above each other. Some houses have many, some have none.
		var luck := absi(hash(Vector3i(roundi(c.x), roundi(c.z), i)))
		var many: int = [0, 2, 3, 4, 0, 3][absi(hash(Vector2i(roundi(c.x) + 5, roundi(c.z)))) % 6]
		while y < y1 - 0.9:
			for k in n:
				var porch := ""
				if near and not sheer and many > 0 and long > 4.0 and c.y + y > 3.6 and (k + luck) % many == 0:
					porch = "lived" if absi(hash(Vector3i(luck % 1000, k, roundi(y)))) % 3 == 0 else "balcony"
				var p := (a + b) / 2.0 + d * (k - (n - 1) / 2.0) * 2.6
				var grid := Basis(Vector3.UP.cross(out), Vector3.UP, out)
				if sheer:
					grid = grid.scaled_local(Vector3(minf(2.56, long - 0.1) / Facade.W, 2.86 / Facade.H, 1.0))
				w.panes.append(Transform3D(grid, c + Vector3(p.x, y, p.y) + out * 0.02))
				w.pane_looks.append([style if long > 2.5 else Facade.MODERN, tone, near and not sheer, porch])
			y += STEP

static func _corner_stones(w: Node3D, c: Vector3, poly: PackedVector2Array, low: float, high: float, m: Material) -> void:
	var mid := (poly[0] + poly[2]) / 2.0
	for p in poly:
		var s := (p - mid).sign()
		var y := low
		var i := 0
		while y < high - 0.36:
			var long := 0.54 if i % 2 == 0 else 0.36
			var short := 0.90 - long
			Kit.box(w, Vector3(long, 0.36, short), c + Vector3(p.x - s.x * (long / 2.0 - 0.05), y + 0.18, p.y - s.y * (short / 2.0 - 0.05)), m).set_meta("skin", 1)
			y += 0.40
			i += 1

## Columns with arches between them under the edge of a roof, and a low rail.
static func _colonnade(w: Node3D, c: Vector3, poly: PackedVector2Array, low: float, high: float, m: Material) -> void:
	var rail := Kit.mat(Color("3b4046"), 0.5)
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		var d := (b - a).normalized()
		var out := Vector2(d.y, -d.x)
		a += d * 0.35 - out * 0.35
		b += -d * 0.35 - out * 0.35
		var long := a.distance_to(b)
		var count := maxi(1, roundi(long / 2.4))
		var gap := long / count
		var tall := high - low
		var bow := PackedVector2Array([Vector2(-gap / 2.0, tall), Vector2(-gap / 2.0, tall - 0.75)])
		for k in 11:
			var t := k / 10.0 * 2.0 - 1.0
			bow.append(Vector2(t * (gap / 2.0 - 0.17), tall - 0.75 + 0.55 * pow(1.0 - pow(absf(t), 1.9), 0.7)))
		bow.append_array([Vector2(gap / 2.0, tall - 0.75), Vector2(gap / 2.0, tall)])
		var arch := Kit.extrude(bow, 0.26)
		for k in count + 1:
			var p := a + d * gap * k
			Kit.put(w, Kit.lathe([Vector2(0.19, 0), Vector2(0.19, 0.12), Vector2(0.13, 0.2), Vector2(0.115, tall - 0.95), Vector2(0.18, tall - 0.8), Vector2(0.19, tall - 0.72), Vector2(0, tall - 0.72)], 12), m, c + Vector3(p.x, low, p.y))
			if k < count:
				var q := p + d * gap / 2.0
				var mi := Kit.put(w, arch, m, c + Vector3(q.x, low, q.y))
				mi.rotation.y = atan2(out.x, out.y)
				mi.set_meta("skin", 1)
		for y: float in [0.12, 0.95]:
			Kit.limb(w, c + Vector3(a.x, low + y, a.y), c + Vector3(b.x, low + y, b.y), 0.03, 0.03, rail, 6)
		var bars := int(long / 0.16)
		for k in bars:
			var p := a + d * long * (k + 0.5) / bars
			Kit.box(w, Vector3(0.018, 0.84, 0.018), c + Vector3(p.x, low + 0.53, p.y), rail)

# --- Roofs -------------------------------------------------------------------

## Places on a roof that are far enough from its edge, in an order of their own.
static func _spots(poly: PackedVector2Array, margin: float, luck: int) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var inner := Geometry2D.offset_polygon(poly, -margin)
	if inner.size() == 0:
		return out
	var box := Rect2(poly[0], Vector2.ZERO)
	for p in poly:
		box = box.expand(p)
	var x := box.position.x + margin + 0.3
	while x < box.end.x - margin:
		var z := box.position.y + margin + 0.3
		while z < box.end.y - margin:
			if inner.any(func(q: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(Vector2(x, z), q)):
				out.append(Vector2(x, z))
			z += 2.5
		x += 2.5
	var rng := RandomNumberGenerator.new()
	rng.seed = luck
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var t := out[i]
		out[i] = out[j]
		out[j] = t
	return out

static func _parapet(w: Node3D, c: Vector3, poly: PackedVector2Array, y: float, m: Material, high := 0.62) -> void:
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		var d := (b - a).normalized()
		var yaw := atan2(d.y, -d.x)
		var mid := (a + b) / 2.0 - Vector2(d.y, -d.x) * 0.1
		for s: Array in [[0.2, high, high / 2.0], [0.32, 0.09, high + 0.03]]:
			var mi := Kit.box(w, Vector3(a.distance_to(b) + 0.12, s[1], s[0]), c + Vector3(mid.x, y + s[2], mid.y), m)
			mi.rotation.y = yaw
			mi.set_meta("skin", 1)

static func _rail(w: Node3D, c: Vector3, poly: PackedVector2Array, y: float) -> void:
	var metal := Kit.mat(Color("3b4046"), 0.5)
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		for high: float in [0.45, 0.75, 1.02]:
			Kit.limb(w, c + Vector3(a.x, y + high, a.y), c + Vector3(b.x, y + high, b.y), 0.022, 0.022, metal, 6)
		var count := maxi(1, int(a.distance_to(b) / 1.5))
		for k in count:
			var p := a.lerp(b, float(k) / count)
			Kit.limb(w, c + Vector3(p.x, y, p.y), c + Vector3(p.x, y + 1.02, p.y), 0.028, 0.028, metal, 6)

static func _roof(w: Node3D, c: Vector3, poly: PackedVector2Array, y: float, kind: String, color: Color, luck: int, near: bool) -> void:
	var box := Rect2(poly[0], Vector2.ZERO)
	for p in poly:
		box = box.expand(p)
	var mid := c + Vector3(box.get_center().x, y, box.get_center().y)
	var hx := box.size.x / 2.0
	var hz := box.size.y / 2.0
	var wall := Kit.mat(color.darkened(0.08))
	var trim := Kit.mat(Facade.trim_of(color))
	match kind:
		"flat", "mast", "crown", "slant":
			if kind == "slant":
				var out := PackedVector2Array([Vector2(-hx * 0.86, 0), Vector2(hx * 0.86, 0), Vector2(hx * 0.86, minf(hx * 0.55, 4.5)), Vector2(hx * 0.66, minf(hx * 0.55, 4.5))])
				Kit.put(w, Kit.extrude(out, hz * 1.5), Kit.mat(Color("8fa3b0"), 0.5), mid).set_meta("skin", 7)
			elif kind == "crown":
				var ring := Geometry2D.offset_polygon(poly, -1.1)
				if ring.size() > 0:
					var inner: PackedVector2Array = ring[0]
					if Geometry2D.is_polygon_clockwise(inner):
						inner.reverse()
					prism(w, c, inner, y, y + 2.6, Kit.mat(Color("9aa0a3"), 0.6), false)
					ledge(w, c, inner, y + 2.7, 0.25, 0.7, trim)
			if kind == "mast" or (kind == "crown" and luck % 2 == 0):
				Kit.limb(w, mid, mid + Vector3(0, 9, 0), 0.16, 0.04, Kit.mat(Color("8d9499"), 0.5), 8)
			if not near:
				return
			_parapet(w, c, poly, y, wall)
			if kind != "flat":
				return
			var spots := _spots(poly, 1.5, luck)
			for i in mini(spots.size(), 7):
				var p := c + Vector3(spots[i].x, y, spots[i].y)
				match i:
					0:
						Facade.on_roof(w, "roof_hut", p, 0.0, color, Vector3(2.1, 2.4, 2.1))
					1:
						Facade.on_roof(w, "roof_tank", p, luck % 4 * 1.57, color, Vector3(1.4, 2.0, 1.4))
					2, 5:
						Facade.on_roof(w, "roof_cooler", p, luck % 2 * PI, color, Vector3(1.6, 1.1, 0.8))
					3:
						Facade.on_roof(w, "roof_vents", p, luck % 3, color)
					4:
						Facade.on_roof(w, "roof_solar", p, 0.0, color, Vector3(2.0, 1.2, 1.5))
					6:
						Facade.on_roof(w, "roof_dish", p, luck % 5 * 0.2, color)
						Facade.on_roof(w, "roof_aerial", p + Vector3(0.9, 0, 0.3), luck % 5, color)
		"terrace":
			if not near:
				return
			_rail(w, c, Geometry2D.offset_polygon(poly, -0.12)[0] if Geometry2D.offset_polygon(poly, -0.12).size() > 0 else poly, y)
			for p in poly:
				var at := c + Vector3(p.x - signf(p.x - box.get_center().x) * 0.55, y, p.y - signf(p.y - box.get_center().y) * 0.55)
				Kit.put(w, Kit.lathe([Vector2(0.2, 0), Vector2(0.27, 0.42), Vector2(0.24, 0.42), Vector2(0, 0.36)], 12), Kit.mat(Color("b5653f")), at)
				load("res://scripts/world/flora.gd").bush(w, at + Vector3(0, 0.75, 0), Vector3(0.36, 0.42, 0.36))
		"hip":
			var out := 0.55
			var tall := minf(hx, hz) * 0.62
			var along := hx >= hz
			var r := absf(hx - hz) + 0.01
			var e := [Vector3(-hx - out, 0, -hz - out), Vector3(hx + out, 0, -hz - out), Vector3(hx + out, 0, hz + out), Vector3(-hx - out, 0, hz + out)]
			var a := Vector3(-r if along else 0.0, tall, 0.0 if along else -r)
			var b := -a + Vector3(0, tall * 2.0, 0)
			var t := PackedVector3Array()
			var faces := [[e[0], e[1], b, a], [e[1], e[2], b, b], [e[2], e[3], a, b], [e[3], e[0], a, a]] if along else [[e[0], e[1], a, a], [e[1], e[2], b, a], [e[2], e[3], b, b], [e[3], e[0], a, b]]
			for f: Array in faces:
				t.append_array([f[0], f[1], f[2], f[0], f[2], f[3]])
			var clean := PackedVector3Array()
			for i in range(0, t.size(), 3):
				if (t[i + 1] - t[i]).cross(t[i + 2] - t[i]).length() > 0.02:
					if (t[i + 2] - t[i]).cross(t[i + 1] - t[i]).y < 0.0:
						clean.append_array([t[i + 2], t[i + 1], t[i]])
					else:
						clean.append_array([t[i], t[i + 1], t[i + 2]])
			Kit.put(w, Kit.faceted(clean), Kit.mat(Color(["9c4a36", "8a5a3c", "a5583c", "5d6b72"][luck % 4])), mid + Vector3(0, 0.1, 0), near).set_meta("skin", 6)
			Kit.box(w, Vector3((hx + out) * 2.0, 0.1, (hz + out) * 2.0), mid + Vector3(0, 0.05, 0), trim)
			if near:
				var q := mid + Vector3(hx * 0.45, tall * 0.55, hz * 0.3)
				Kit.box(w, Vector3(0.7, 1.7, 0.7), q, Kit.mat(Color("8f5a46")))
				Kit.box(w, Vector3(0.86, 0.14, 0.86), q + Vector3(0, 0.9, 0), trim)
				Kit.limb(w, a + mid + Vector3(0, 0.12, 0), b + mid + Vector3(0, 0.12, 0), 0.1, 0.1, Kit.mat(Color("7a4030")), 8)
				for s: float in [-1.0, 1.0]:  # Gutters.
					Kit.limb(w, mid + Vector3(-hx - out, 0.03, s * (hz + out)), mid + Vector3(hx + out, 0.03, s * (hz + out)), 0.07, 0.07, Kit.mat(Color("8d9499"), 0.5), 8)
		"vault":
			var along := hx >= hz
			var r := minf(hx, hz) - 0.35
			var long := maxf(hx, hz) * 2.0 - 0.5
			var arc := PackedVector2Array()
			for i in 17:
				var a := PI * i / 16.0
				arc.append(Vector2(cos(a) * r, sin(a) * r * 0.62))
			var mi := Kit.put(w, Kit.extrude(arc, long), Kit.mat(color.lightened(0.12)), mid, near)
			mi.rotation.y = PI / 2.0 if along else 0.0
			mi.set_meta("skin", 1)
			for k in 3:
				var rib := PackedVector2Array()
				for i in 17:
					var a := PI * i / 16.0
					rib.append(Vector2(cos(a) * (r + 0.1), sin(a) * (r * 0.62 + 0.1)))
				var q := (k - 1) * (long / 2.0 - 0.2)
				var ring := Kit.put(w, Kit.extrude(rib, 0.4), trim, mid + (Vector3(q, 0, 0) if along else Vector3(0, 0, q)))
				ring.rotation.y = mi.rotation.y
				ring.set_meta("skin", 1)
		"dome", "domes":
			var many := kind == "domes"
			var r := minf(hx, hz) * (0.42 if many else 0.62)
			var tone := Kit.mat(Color(["e6dcc4", "4f8f88", "c9a27a", "dfe3e0"][luck / 3 % 4]), 0.7)
			var at := []
			if many:
				for s: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
					at.append(mid + Vector3(s.x * hx, 0, s.y * hz))
			else:
				at.append(mid)
			for q: Vector3 in at:
				var outline := [Vector2(r * 1.02, 0), Vector2(r * 1.02, r * 0.28), Vector2(r * 1.1, r * 0.3), Vector2(r * 1.1, r * 0.38)]
				for i in 11:
					var a := PI / 2.0 * i / 10.0
					outline.append(Vector2(cos(a) * r, r * 0.38 + sin(a) * r * 0.95))
				Kit.put(w, Kit.lathe(outline, 28), tone, q, near)
				Kit.put(w, Kit.lathe([Vector2(0.09, 0), Vector2(0.13, 0.12), Vector2(0.04, 0.24), Vector2(0.09, 0.36), Vector2(0.03, 0.46), Vector2(0, 0.8)], 10), Kit.mat(Color("c9a03c"), 0.3), q + Vector3(0, r * 1.32, 0))
				for i in 8:
					var a := TAU * i / 8.0
					var slit := Kit.box(w, Vector3(0.28, r * 0.2, 0.06), q + Vector3(cos(a) * r * 1.02, r * 0.14, sin(a) * r * 1.02), Kit.mat(Color("49606e"), 0.3))
					slit.rotation.y = PI / 2.0 - a
			_parapet(w, c, poly, y, wall, 0.4)
		"room":  # A room on the roof beside a shaded terrace.
			var s := 1.0 if luck % 2 == 0 else -1.0
			var part := _rect(-hx * 0.9, -hz * 0.9, hx * 0.05, hz * 0.9)
			part = _flip(part, s, 1.0)
			if Geometry2D.is_polygon_clockwise(part):
				part.reverse()
			var base := Vector3(mid.x, c.y, mid.z)
			prism(w, base, part, y, y + 2.7, Kit.mat(color.lightened(0.06)), near, trim)
			_windows(w, base, part, y, y + 2.8, color, near)
			ledge(w, base, part, y + 2.65, 0.14, 0.15, trim)
			_parapet(w, c, poly, y, wall)
			var wood := Kit.mat(Color("7a5638"))
			var x0 := s * hx * 0.12
			var x1 := s * hx * 0.86
			for x: float in [x0, x1]:
				for z: float in [-hz * 0.7, hz * 0.7]:
					Kit.box(w, Vector3(0.14, 2.3, 0.14), mid + Vector3(x, 1.15, z), wood)
				Kit.box(w, Vector3(0.14, 0.16, hz * 1.55), mid + Vector3(x, 2.36, 0), wood)
			var beams := int(hz * 1.4 / 0.45)
			for i in beams + 1:
				Kit.box(w, Vector3(absf(x1 - x0) + 0.5, 0.1, 0.07), mid + Vector3((x0 + x1) / 2.0, 2.48, -hz * 0.7 + i * hz * 1.4 / beams), wood)
		"cap":
			ledge(w, c, poly, y + 0.05, 0.14, 0.12, trim)
