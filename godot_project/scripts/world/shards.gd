extends RefCounted
## Cuts a mesh along planes into real pieces with closed cut faces. Where the planes lie depends on where and how a thing was hit,
## so nothing breaks the same way twice. See `_wreckage` in systems/breakage.gd.

static var _kept := {}  # Mesh: its surfaces as arrays. Reading them back from the graphics card is slow, so it is done once.

## The surfaces of a mesh as [points, normals, uvs or empty, colours or empty, indices, material].
static func read(mesh: Mesh) -> Array:
	if not _kept.has(mesh):
		keep(mesh, fetch(mesh))
	return _kept[mesh]

static func keep(mesh: Mesh, sheets: Array) -> void:
	if _kept.size() > 400:
		_kept.clear()
	_kept[mesh] = sheets

## Touches nothing shared: it may run on any thread.
## `known`: the arrays of its surfaces, where somebody has them already. Reading them back makes the graphics card wait.
static func fetch(mesh: Mesh, known := []) -> Array:
	var out := []
	for i in mesh.get_surface_count():
		var a: Array = known[i] if known else mesh.surface_get_arrays(i)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ids := PackedInt32Array()
		if a[Mesh.ARRAY_INDEX] != null:
			ids = a[Mesh.ARRAY_INDEX]
		if ids.is_empty():
			ids = PackedInt32Array(range(v.size()))
		out.append([v, a[Mesh.ARRAY_NORMAL] if a[Mesh.ARRAY_NORMAL] != null else PackedVector3Array(), a[Mesh.ARRAY_TEX_UV] if a[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array(),
			a[Mesh.ARRAY_COLOR] if a[Mesh.ARRAY_COLOR] != null else PackedColorArray(), ids, mesh.surface_get_material(i)])
	return out

static var _ways := PackedVector3Array()

static func _prepare() -> void:
	if _ways.is_empty():
		var all := PackedVector3Array()
		for x in [-1.0, 0.0, 1.0]:
			for y in [-1.0, 0.0, 1.0]:
				for z in [-1.0, 0.0, 1.0]:
					if x != 0.0 or y != 0.0 or z != 0.0:
						all.append(Vector3(x, y, z).normalized())
		_ways = all

## The outermost points of many, one for each of 26 directions: a solid shape that is nearly as exact and much quicker.
static func corners(points: PackedVector3Array) -> PackedVector3Array:
	_prepare()
	if points.size() <= 26:
		return points
	var box := AABB(points[0], Vector3.ZERO)
	for p in points:
		box = box.expand(p)
	var mid := box.get_center()
	var even := Vector3.ONE / box.size.max(Vector3.ONE * 0.001)  # A long board has eight corners in these directions as well.
	var out := PackedVector3Array()
	for w in _ways:
		var best := -INF
		var far := Vector3.ZERO
		var way := w * even
		for p in points:
			var d := way.dot(p - mid)
			if d > best:
				best = d
				far = p
		if not far in out:
			out.append(far)
	return out

## The same for one piece that cut() gives.
static func corners_of(list: Array) -> PackedVector3Array:
	var all := PackedVector3Array()
	for l: Array in list:
		all.append_array(l[0][0])
	return corners(all)

## Planes for a box that is hit at `at` from the direction `way`. The first goes through the place of the blow, the others near it.
## They stand across the longest side, each askew in its own way.
static func cracks(box: AABB, at: Vector3, way: Vector3, many: int) -> Array[Plane]:
	var out: Array[Plane] = []
	var axis := Vector3.ZERO
	axis[box.size.max_axis_index()] = 1.0
	var long: float = box.size[box.size.max_axis_index()]
	var spot := at.clamp(box.position + box.size * 0.14, box.end - box.size * 0.14)
	for i in many:
		var off := 0.0 if i == 0 else (1.0 if i % 2 == 1 else -1.0) * long * randf_range(0.12, 0.34)
		var p := spot + axis * (off + randf_range(-0.04, 0.04) * long)
		p = p.clamp(box.position + box.size * 0.08, box.end - box.size * 0.08)
		var lean := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * (0.42 if i < 2 else 0.75) + way * randf_range(-0.25, 0.25)
		var n := (axis + lean).normalized()
		if i == 2:  # One runs along it, so that it splits as well.
			var other := Vector3.ZERO
			other[box.size.min_axis_index()] = 0.4
			n = (Vector3.ONE - axis - other + lean * 0.5).normalized()
		out.append(Plane(n, p))
	return out

## Gives {which side of each plane, as bits: what build() makes a mesh of}. `surfaces` comes from read(). The planes are in the
## space of the mesh. Touches nothing but its own numbers, so that it can run beside the game.
static func cut(surfaces: Array, planes: Array[Plane], inside: Material) -> Dictionary:
	var out := {}
	for s: Array in surfaces:
		var v: PackedVector3Array = s[0]
		var nn: PackedVector3Array = s[1]
		var uv: PackedVector2Array = s[2]
		var col: PackedColorArray = s[3]
		var ids: PackedInt32Array = s[4]
		# Corners as separate lists: points, normals, uvs, colours. One pile for every side.
		var bare := PackedVector3Array()
		var piles := {0: [bare, PackedVector3Array(), PackedVector2Array(), PackedColorArray()]}
		var p0: Array = piles[0]
		for i in ids:
			p0[0].append(v[i])
			p0[1].append(nn[i] if nn.size() > 0 else Vector3.UP)
			p0[2].append(uv[i] if uv.size() > 0 else Vector2.ZERO)
			p0[3].append(col[i] if col.size() > 0 else Color.WHITE)
		var caps := {}
		for k in planes.size():
			var next := {}
			var next_caps := {}
			for side: int in piles:
				var parts := _split(piles[side], planes[k])
				for h in 2:
					if parts[h][0].size() > 0:
						next[side | (h << k)] = parts[h]
				# Faces that were made by an earlier cut are cut again.
				var old: Array = _split(caps[side], planes[k]) if caps.has(side) else [_pile(), _pile()]
				var lid := _lid(parts[2] + (old[2] if caps.has(side) else []), planes[k])
				for h in 2:
					var c: Array = old[h]
					for t in range(0, lid.size(), 3):
						for q in 3:
							c[0].append(lid[t + (q if h == 0 else 2 - q)])
							c[1].append(planes[k].normal * (1.0 if h == 0 else -1.0))
							c[2].append(Vector2.ZERO)
							c[3].append(Color.WHITE)
					if c[0].size() > 0:
						next_caps[side | (h << k)] = c
			piles = next
			caps = next_caps
		for side: int in piles:
			var list: Array = out.get_or_add(side, [])
			list.append([piles[side], s[5], col.size() > 0])
			if caps.has(side) and inside:  # Without a material for it the thing is hollow.
				list.append([caps[side], inside, false])
	return out

## The mesh of one piece.
static func build(list: Array) -> ArrayMesh:
	var m := ArrayMesh.new()
	for l: Array in list:
		_add(m, l[0], l[1], l[2])
	return m

static func _pile() -> Array:
	return [PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedColorArray()]

static func _add(m: ArrayMesh, p: Array, mat: Material, colours: bool) -> void:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = p[0]
	a[Mesh.ARRAY_NORMAL] = p[1]
	a[Mesh.ARRAY_TEX_UV] = p[2]
	if colours:
		a[Mesh.ARRAY_COLOR] = p[3]
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	if mat:
		m.surface_set_material(m.get_surface_count() - 1, mat)

## [below the plane, above it, the edges of the cut as pairs].
static func _split(p: Array, plane: Plane) -> Array:
	var v: PackedVector3Array = p[0]
	var low := _pile()
	var high := _pile()
	var edges := []
	var far := PackedFloat32Array()
	far.resize(v.size())
	for i in v.size():
		far[i] = plane.distance_to(v[i])
	for t in range(0, v.size(), 3):
		var a := far[t] > 0.0
		var b := far[t + 1] > 0.0
		var c := far[t + 2] > 0.0
		if a == b and b == c:
			var to: Array = high if a else low
			for q in 3:
				to[0].append(v[t + q])
				to[1].append(p[1][t + q])
				to[2].append(p[2][t + q])
				to[3].append(p[3][t + q])
			continue
		# One corner stands alone. It keeps a small triangle, the other side gets two.
		var one := 0 if b == c else (1 if a == c else 2)
		var i0 := t + one
		var i1 := t + (one + 1) % 3
		var i2 := t + (one + 2) % 3
		var k1 := far[i0] / (far[i0] - far[i1])
		var k2 := far[i0] / (far[i0] - far[i2])
		var m1 := _between(p, i0, i1, k1)
		var m2 := _between(p, i0, i2, k2)
		var c0 := _at(p, i0)
		var c1 := _at(p, i1)
		var c2 := _at(p, i2)
		var own: Array = high if far[i0] > 0.0 else low
		var rest: Array = low if far[i0] > 0.0 else high
		for x: Array in [c0, m1, m2]:
			_push(own, x)
		for x: Array in [m1, c1, c2, m1, c2, m2]:
			_push(rest, x)
		edges.append([m1[0], m2[0]] if far[i0] > 0.0 else [m2[0], m1[0]])
	return [low, high, edges]

static func _at(p: Array, i: int) -> Array:
	return [p[0][i], p[1][i], p[2][i], p[3][i]]

static func _between(p: Array, i: int, j: int, k: float) -> Array:
	return [(p[0][i] as Vector3).lerp(p[0][j], k), (p[1][i] as Vector3).lerp(p[1][j], k), (p[2][i] as Vector2).lerp(p[2][j], k), (p[3][i] as Color).lerp(p[3][j], k)]

static func _push(to: Array, x: Array) -> void:
	for q in 4:
		to[q].append(x[q])

## Closes the cut: every ring of edges gets a face of its own, so that nothing is spanned between two boards.
static func _lid(edges: Array, plane: Plane) -> PackedVector3Array:
	var out := PackedVector3Array()
	var next := {}
	for e: Array in edges:
		var key := (e[0] as Vector3).snapped(Vector3.ONE * 0.0005)
		(next.get_or_add(key, []) as Array).append(e)
	while not next.is_empty():
		var key: Vector3 = next.keys()[0]
		var ring := []
		while next.has(key):
			var list: Array = next[key]
			var e: Array = list.pop_back()
			if list.is_empty():
				next.erase(key)
			ring.append(e)
			key = (e[1] as Vector3).snapped(Vector3.ONE * 0.0005)
		if ring.size() < 3:
			continue
		var mid := Vector3.ZERO
		for e: Array in ring:
			mid += e[0] / ring.size()
		# Seen from above the plane it has to run clockwise.
		var turn := 0.0
		for e: Array in ring:
			turn += (e[0] - mid).cross(e[1] - mid).dot(plane.normal)
		for e: Array in ring:
			out.append_array([mid, e[1], e[0]] if turn > 0.0 else [mid, e[0], e[1]])
	return out
