extends RefCounted
## Finds the way on foot. Every junction has four corners. Corners are joined along the pavements and
## over the crossings. A route is a list of [point, junction to cross at or null].

const Roads := preload("res://scripts/world/roads.gd")
const KEEP_RIGHT := 0.4

var map := AStar3D.new()
var ids := {}
var corners: Array = []  # [node, side x, side z]

func _init() -> void:
	for n in Roads.city().nodes:
		for sx: int in [-1, 1]:
			for sz: int in [-1, 1]:
				ids[[n, sx, sz]] = corners.size()
				map.add_point(corners.size(), Roads.at(n) + Vector3(sx, 0, sz) * Roads.WALK)
				corners.append([n, sx, sz])
	for c: Array in corners:
		var n: Vector2i = c[0]
		for d: Vector2i in [Vector2i(c[1], 0), Vector2i(0, c[2])]:
			if Roads.has_road(n, n + d):
				map.connect_points(ids[c], ids[[n + d, -c[1] if d.x else c[1], -c[2] if d.y else c[2]]])
		if c[1] == -1 and _can_cross(n, Vector2i(0, c[2])):
			map.connect_points(ids[c], ids[[n, 1, c[2]]])
		if c[2] == -1 and _can_cross(n, Vector2i(c[1], 0)):
			map.connect_points(ids[c], ids[[n, c[1], 1]])

func _can_cross(n: Vector2i, arm: Vector2i) -> bool:
	return not Roads.has_road(n, n + arm) or Roads.neighbours(n).size() >= 3

## The junction whose lights guard the way between two corners, or null.
func _guard(a: Array, b: Array) -> Variant:
	if a[0] != b[0]:
		return null
	var arm := Vector2i(0, a[2]) if a[1] != b[1] else Vector2i(a[1], 0)
	return a[0] if Roads.open(a[0], a[0] + arm) else null

func corner(i: int) -> Vector3:
	return map.get_point_position(i)

func nearest(p: Vector3) -> int:
	return map.get_closest_point(p)

## Both points must lie on a pavement line.
func route(from: Vector3, to: Vector3) -> Array:
	var a := map.get_available_point_id()
	map.add_point(a, Vector3(from.x, 0, from.z))
	for i: int in _beside(from):
		map.connect_points(a, i, false)
	var b := map.get_available_point_id()
	map.add_point(b, Vector3(to.x, 0, to.z))
	for i: int in _beside(to):
		map.connect_points(i, b, false)
	if (absf(from.x - to.x) < 1.0 or absf(from.z - to.z) < 1.0) and _beside(from) == _beside(to):
		map.connect_points(a, b, false)
	var found := map.get_id_path(a, b)
	map.remove_point(a)
	map.remove_point(b)
	var out := []
	for k in range(1, found.size()):
		var p := to if found[k] == b else corner(found[k])
		var last := from if k == 1 else corner(found[k - 1])
		var shift := Roads.right_of((p - last).normalized()) * KEEP_RIGHT
		var cross: Variant = null
		if found[k] < corners.size() and found[k - 1] < corners.size():
			cross = _guard(corners[found[k - 1]], corners[found[k]])
		out.append([p if found[k] == b else p + shift, cross])
	return out

## The nearest corner in each direction along the pavement that a point lies on.
func _beside(p: Vector3) -> Array:
	var best := {}
	for i in corners.size():
		var to := corner(i) - Vector3(p.x, 0, p.z)
		var way := Vector2i.ZERO
		if absf(to.z) < 0.6:
			way = Vector2i(1 if to.x > 0.0 else -1, 0)
		elif absf(to.x) < 0.6:
			way = Vector2i(0, 1 if to.z > 0.0 else -1)
		if way != Vector2i.ZERO and to.length() < 70.0 and (not best.has(way) or to.length() < best[way][1]):
			best[way] = [i, to.length()]
	return best.values().map(func(v: Array) -> int: return v[0])
