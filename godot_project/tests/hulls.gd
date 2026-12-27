extends SceneTree
## Works out what of each vehicle is solid, straight from its Blender model: the model is cut into slices along its length (and
## into a left, a middle and a right piece where it is open on top, like the bed of a pickup), and each piece gets a hull that
## lies on its surface. Writes assets/ready/vehicles/hulls.json. Run it again after a vehicle model has changed:
## godot --headless --path godot_project -s tests/hulls.gd      It also says how far the hulls stand off the model.

const Car := preload("res://scripts/world/car.gd")

func _initialize() -> void:
	var out := {}
	for kind: String in Car.SIZE:
		var all := Car.parts(kind)
		var soup := PackedVector3Array()  # Three points for each triangle.
		for id: String in all:
			if id != "driver":
				soup.append_array((all[id][1] as Transform3D) * (all[id][0] as Mesh).get_faces())
		# The mirrors stand out to the sides: they get a piece of their own, or the whole slice would be as wide as they are.
		var list := []
		var wide: float = (Car.SIZE[kind] as Vector3).x / 2.0 + 0.03
		if kind in ["car", "sport", "pickup", "van", "bus", "truck", "tuktuk"]:
			for side: float in [1.0, -1.0]:
				var out_ := _cut(soup, 0, wide * side, side)
				var far := _corners(out_) if out_.size() > 0 else []
				if far.size() >= 4 and AABB(far[0], Vector3.ZERO).expand(far[far.size() / 2]).size.length() < 1.2:
					list.append(far.map(_short))
				soup = _cut(soup, 0, wide * side, -side)
		var box := AABB(soup[0], Vector3.ZERO)
		for p in soup:
			box = box.expand(p)
		var n := clampi(ceili(box.size.z / 0.42), 6, 22)
		for i in n:
			var a := box.position.z + box.size.z * i / n
			var b := box.position.z + box.size.z * (i + 1) / n
			var slice := _cut(_cut(soup, 2, a, 1.0), 2, b, -1.0)
			var x0 := box.position.x
			var x1 := box.end.x
			var bands := [[x0, x1]]
			var side := (x1 - x0) * 0.16
			if _top(slice, x0, x0 + side * 1.6) - _top(slice, x0 + side * 1.8, x1 - side * 1.8) > 0.12:
				bands = [[x0, x0 + side], [x0 + side, x1 - side], [x1 - side, x1]]
			for band: Array in bands:
				var piece := slice if bands.size() == 1 else _cut(_cut(slice, 0, band[0], 1.0), 0, band[1], -1.0)
				var corners := _corners(piece)
				if corners.size() >= 4:
					list.append(corners.map(_short))
		out[kind] = list
		print("HULLS %s: %d pieces, %d corners" % [kind, list.size(), list.reduce(func(s: int, l: Array) -> int: return s + l.size(), 0)])
	var f := FileAccess.open("res://assets/ready/vehicles/hulls.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	quit()

func _short(p: Vector3) -> Array:
	return [snappedf(p.x, 0.001), snappedf(p.y, 0.001), snappedf(p.z, 0.001)]

## What of these triangles lies on one side of a plane across an axis.
func _cut(soup: PackedVector3Array, axis: int, at: float, side: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for t in range(0, soup.size(), 3):
		var inside := 0
		for k in 3:
			inside += 1 if (soup[t + k][axis] - at) * side >= 0.0 else 0
		if inside == 3:
			out.append_array(soup.slice(t, t + 3))
		elif inside > 0:
			var poly := []
			for k in 3:
				var p := soup[t + k]
				var q := soup[t + (k + 1) % 3]
				var dp := (p[axis] - at) * side
				var dq := (q[axis] - at) * side
				if dp >= 0.0:
					poly.append(p)
				if (dp >= 0.0) != (dq >= 0.0):
					poly.append(p.lerp(q, dp / (dp - dq)))
			for k in range(1, poly.size() - 1):
				out.append_array([poly[0], poly[k], poly[k + 1]])
	return out

func _top(soup: PackedVector3Array, from: float, to: float) -> float:
	var high := 0.0
	for p in soup:
		if p.x >= from and p.x <= to:
			high = maxf(high, p.y)
	return high

## The outermost points in many directions: the hull through them lies on the surface.
func _corners(soup: PackedVector3Array) -> Array:
	var seen := {}
	for i in 90:
		var y := 1.0 - 2.0 * (i + 0.5) / 90.0
		var r := sqrt(1.0 - y * y)
		var way := Vector3(cos(i * 2.399963) * r, y, sin(i * 2.399963) * r * 0.6).normalized()
		var best := -INF
		var at := Vector3.ZERO
		for p in soup:
			var d := p.dot(way)
			if d > best:
				best = d
				at = p
		if best > -INF:
			seen[at.snappedf(0.004)] = at
	return seen.values()
