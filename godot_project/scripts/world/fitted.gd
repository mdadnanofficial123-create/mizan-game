extends RefCounted
## Solid shapes that follow what can be seen.
## What stays where it is gets the very mesh that is seen (`exact`): hollow where it is hollow, and new by itself when the model is.
## What moves is cut into small cubes, and those with something in them are put together into boxes. The finished lists are in
## assets/ready/solids.json (made by tests/solids.gd). What is not in there is worked out when it is needed.

const Kit := preload("res://scripts/world/kit.gd")
const FILE := "res://assets/ready/solids.json"
const CELL := 0.05
const MOST := 24  # Boxes for one thing.

static var _list := {}
static var _read := false
static var fresh := {}  # Worked out in this run, for tests/solids.gd.

const MODELS := ["res://assets/ready/building/indoor.bin", "res://assets/ready/gear/market.json"]
const MADE_FROM := "res://assets/ready/solids_from.txt"

## A mark of the models that furniture is made of, so that tests/fit.gd sees when one changed after the solids were worked out.
static func models() -> String:
	return " ".join(MODELS.map(func(f: String) -> String: return FileAccess.get_file_as_string(f).replace("\r", "").md5_text() if f.ends_with(".json") else FileAccess.get_md5(f)))

static func made_from() -> String:
	return FileAccess.get_file_as_string(MADE_FROM).strip_edges() if FileAccess.file_exists(MADE_FROM) else ""

## The thing without its colours, which do not change its shape.
static func name_of(key: String) -> String:
	return key.get_slice(" {", 0).get_slice(" (0.", 0).get_slice(" (1.", 0)

## [AABB, ...] for the meshes [[mesh, where], ...] of a thing.
static func boxes(key: String, meshes: Array) -> Array:
	if not _read:
		_read = true
		if FileAccess.file_exists(FILE):
			_list = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	var whole := _around(meshes)
	var id := "%s %s" % [name_of(key), whole.size.snappedf(0.01)]
	if not _list.has(id):
		id = _nearly(id, name_of(key), whole.size)
	if not _list.has(id):
		var made := []
		for b: AABB in work_out(meshes, whole):
			made.append([b.position.x, b.position.y, b.position.z, b.size.x, b.size.y, b.size.z].map(func(v: float) -> float: return snappedf(v, 0.001)))
		_list[id] = made
		fresh[id] = made
		if _list.size() > fresh.size():  # Not while tests/solids.gd works all of them out.
			print("FITTED only now: ", id)
	return (_list[id] as Array).map(func(b: Array) -> AABB: return AABB(Vector3(b[0], b[1], b[2]), Vector3(b[3], b[4], b[5])))

## A size that lies between two hundredths can be rounded either way.
static func _nearly(id: String, called: String, size: Vector3) -> String:
	for x: float in [-0.005, 0.005]:
		for y: float in [-0.005, 0.005]:
			for z: float in [-0.005, 0.005]:
				var other := "%s %s" % [called, (size + Vector3(x, y, z)).snappedf(0.01)]
				if _list.has(other):
					return other
	return id

static func _around(meshes: Array) -> AABB:
	var out := AABB()
	for i in meshes.size():
		var b: AABB = (meshes[i][1] as Transform3D) * (Kit.bounds(meshes[i][0]) as AABB)
		out = b if i == 0 else out.merge(b)
	return out

## Small cubes: those a surface runs through are solid, and those no air can reach from outside. They are joined into as few boxes
## as cover them; a thing that would need too many is looked at in bigger cubes.
static func work_out(meshes: Array, whole: AABB) -> Array:
	var cell := maxf(CELL, maxf(whole.size.x, whole.size.z) / 80.0)
	var out := []
	for again in 5:
		out = _cubes(meshes, whole, cell)
		if out.size() <= MOST:
			return out
		cell *= 1.35
	return out.slice(0, MOST)

static func _cubes(meshes: Array, whole: AABB, cell: float) -> Array:
	var n := Vector3i((whole.size / cell - Vector3.ONE * 0.01).ceil()).max(Vector3i.ONE)
	var s := whole.size / Vector3(n)
	s = s.max(Vector3.ONE * 0.001)
	var row := n.x * n.z
	var low := []  # The lowest and the highest point of the surface in each cube, along x, y and z.
	var high := []
	for k in 3:
		var a := PackedFloat32Array()
		a.resize(row * n.y)
		a.fill(1e9)
		low.append(a)
		var b := PackedFloat32Array()
		b.resize(row * n.y)
		b.fill(-1e9)
		high.append(b)
	var lx: PackedFloat32Array = low[0]
	var ly: PackedFloat32Array = low[1]
	var lz: PackedFloat32Array = low[2]
	var hx: PackedFloat32Array = high[0]
	var hy: PackedFloat32Array = high[1]
	var hz: PackedFloat32Array = high[2]
	var fine := minf(s.x, minf(s.y, s.z)) if n.y > 1 else minf(s.x, s.z)
	for m: Array in meshes:
		var v: PackedVector3Array = (m[1] as Transform3D) * firm(m[0])
		for t in range(0, v.size() - 2, 3):
			var a := v[t] - whole.position
			var ab := v[t + 1] - v[t]
			var ac := v[t + 2] - v[t]
			# A little inwards, so that a face between two cubes belongs to the thing and not to the air beside it.
			var turn := ac.cross(ab)
			if turn.length_squared() < 1e-14:
				continue
			a -= turn.normalized() * 0.003
			var steps := maxi(1, ceili(maxf(ab.length(), maxf(ac.length(), (ab - ac).length())) / (fine * 0.7)))
			for i in steps + 1:
				for j in steps + 1 - i:
					var p := a + ab * (float(i) / steps) + ac * (float(j) / steps)
					var c := clampi(int(p.x / s.x), 0, n.x - 1) + n.x * clampi(int(p.z / s.z), 0, n.z - 1) + row * clampi(int(p.y / s.y), 0, n.y - 1)
					lx[c] = minf(lx[c], p.x)
					ly[c] = minf(ly[c], p.y)
					lz[c] = minf(lz[c], p.z)
					hx[c] = maxf(hx[c], p.x)
					hy[c] = maxf(hy[c], p.y)
					hz[c] = maxf(hz[c], p.z)
	low = [lx, ly, lz]
	high = [hx, hy, hz]
	# The air comes in from all sides, except from below through the ground.
	var air := PackedByteArray()
	air.resize(row * n.y)
	var todo := PackedInt32Array()
	for y in n.y:
		for z in n.z:
			for x in n.x:
				if x == 0 or z == 0 or x == n.x - 1 or z == n.z - 1 or y == n.y - 1:
					var c := x + n.x * z + row * y
					if ly[c] > 1e8:
						air[c] = 1
						todo.append(c)
	while todo.size() > 0:
		var c := todo[todo.size() - 1]
		todo.resize(todo.size() - 1)
		var y := c / row
		var z := (c % row) / n.x
		var x := c % n.x
		for d: Array in [[x > 0, -1], [x < n.x - 1, 1], [z > 0, -n.x], [z < n.z - 1, n.x], [y > 0, -row], [y < n.y - 1, row]]:
			if d[0]:
				var k: int = c + d[1]
				if not air[k] and ly[k] > 1e8:
					air[k] = 1
					todo.append(k)
	# Whatever hangs a hand's breadth above the ground stands on it.
	for z in n.z:
		for x in n.x:
			for y in n.y:
				var c := x + n.x * z + row * y
				if not air[c]:
					if whole.position.y < 0.05 and y * s.y < 0.16:
						for k in y:
							air[x + n.x * z + row * k] = 0
					break
	var left := []
	var free := PackedByteArray()
	free.resize(row * n.y)
	for c in row * n.y:
		if not air[c]:
			free[c] = 1
			left.append(c)
	var out := []
	while left.size() > 0 and out.size() <= MOST:
		var best := AABB()
		var most := 0
		for i in range(0, left.size(), maxi(1, left.size() / 40)):
			var b := _swell(air, n, row, left[i])
			var gain := 0
			for y in range(b.position.y, b.end.y):
				for z in range(b.position.z, b.end.z):
					for x in range(b.position.x, b.end.x):
						gain += free[x + n.x * z + row * y]
			if gain > most:
				most = gain
				best = b
		var a := Vector3i(best.position)
		var b := Vector3i(best.end)
		for y in range(a.y, b.y):
			for z in range(a.z, b.z):
				for x in range(a.x, b.x):
					free[x + n.x * z + row * y] = 0
		left = left.filter(func(c: int) -> bool: return free[c] == 1)
		if most <= 2 and best.size.y * s.y <= 0.2:  # Less is no more than a speck.
			continue
		# Each side is drawn back to where the surface lies on average in the outermost cubes.
		var from := best.position * s
		var to := best.end * s
		for k in 3:
			from[k] = _side(low[k], n, row, a, b, k, a[k], from[k])
			to[k] = _side(high[k], n, row, a, b, k, b[k] - 1, to[k])
		if a.y == 0:
			from.y = 0.0
		for k in 3:
			if to[k] - from[k] < 0.03:
				from[k] = (from[k] + to[k]) / 2.0 - 0.015
				to[k] = from[k] + 0.03
		out.append(AABB(whole.position + from, to - from))
	return out

static func _side(at: PackedFloat32Array, n: Vector3i, row: int, a: Vector3i, b: Vector3i, k: int, layer: int, plain: float) -> float:
	var from := a
	var to := b
	from[k] = layer
	to[k] = layer + 1
	var sum := 0.0
	var many := 0
	for y in range(from.y, to.y):
		for z in range(from.z, to.z):
			for x in range(from.x, to.x):
				var v := at[x + n.x * z + row * y]
				if absf(v) < 1e8:
					sum += v
					many += 1
	return sum / many if many > 0 else plain

## The biggest box around a cube with nothing but solid cubes in it, growing to all six sides in turn.
static func _swell(air: PackedByteArray, n: Vector3i, row: int, c: int) -> AABB:
	var a := Vector3i(c % n.x, c / row, (c % row) / n.x)
	var b := a + Vector3i.ONE
	var open := [true, true, true, true, true, true]
	while open.has(true):
		for d in 6:
			if not open[d]:
				continue
			var k := d / 2
			var from := a
			var to := b
			if d % 2 == 0:
				from[k] = b[k]
				to[k] = b[k] + 1
			else:
				from[k] = a[k] - 1
				to[k] = a[k]
			open[d] = from[k] >= 0 and to[k] <= n[k] and _full(air, n, row, from, to)
			if open[d]:
				if d % 2 == 0:
					b[k] += 1
				else:
					a[k] -= 1
	return AABB(a, b - a)

static func _full(air: PackedByteArray, n: Vector3i, row: int, from: Vector3i, to: Vector3i) -> bool:
	for y in range(from.y, to.y):
		for z in range(from.z, to.z):
			for x in range(from.x, to.x):
				if air[x + n.x * z + row * y]:
					return false
	return true

static var _exact := {}  # The sum of all corners: the shape, which all things of this form share.

## One solid body with the surface of these meshes [[mesh, where], ...]. `carried`: for what is moved about, but not by physics: a train, an aeroplane.
static func exact(parent: Node, meshes: Array, carried := false) -> StaticBody3D:
	var at := PackedVector3Array()
	for m: Array in meshes:
		at.append_array((m[1] as Transform3D) * firm(m[0]))
	var cs := CollisionShape3D.new()
	cs.shape = surface(at)
	var body: StaticBody3D = AnimatableBody3D.new() if carried else StaticBody3D.new()
	if carried:
		(body as AnimatableBody3D).sync_to_physics = false
	body.add_child(cs)
	parent.add_child(body)
	return body

## One model in many places, as a MultiMesh draws it: one body with the same surface at each place.
static func many(parent: Node, mesh: Mesh, places: Array) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := surface(firm(mesh))
	for t: Transform3D in places:
		var cs := CollisionShape3D.new()
		cs.shape = shape
		cs.transform = t
		body.add_child(cs)
	parent.add_child(body)
	return body

## Trunk, boughs and thick branches of a plant, as Flora.stand or Flora.tree puts it up. Twigs and leaves give way, and so does
## what grows over the heads. All plants of one form share the shape.
static func trunk(plant: Node3D) -> StaticBody3D:
	var near := plant.get_child(0) as MeshInstance3D
	var cs := CollisionShape3D.new()
	cs.shape = surface(wood(near.mesh))
	cs.transform = near.transform
	var body := StaticBody3D.new()
	body.add_child(cs)
	plant.add_child(body)
	return body

const REACH := 3.5  # Of a plant in its own size.
const TWIG := 0.012  # The narrowest side of a face on what is too thin to stop anybody.
static var _wood := {}

static func wood(mesh: Mesh) -> PackedVector3Array:
	Kit.take()
	if not _wood.has(mesh):
		var all := firm(mesh)
		var out := PackedVector3Array()
		for i in range(0, all.size(), 3):
			var a := all[i]
			var b := all[i + 1]
			var c := all[i + 2]
			if minf(a.y, minf(b.y, c.y)) < REACH and minf(a.distance_to(b), minf(b.distance_to(c), c.distance_to(a))) > TWIG:
				out.append_array([a, b, c])
		_wood[mesh] = out
	var it: PackedVector3Array = _wood[mesh]
	Kit.lock.unlock()
	return it

## All that can be seen of a thing, solid as it is.
static func skin(n: Node3D, carried := false) -> StaticBody3D:
	return exact(n, seen(n), carried)

## The meshes of a thing that can stop somebody: [[mesh, where], ...].
static func seen(n: Node3D, from := 0, under := 99.0) -> Array:
	var meshes := []
	for i in range(from, n.get_child_count()):
		_gather(n.get_child(i), Transform3D.IDENTITY, meshes, under)
	return meshes

## The solid surface through these corners, three for each triangle.
static func surface(at: PackedVector3Array) -> ConcavePolygonShape3D:
	var key := hash(at)
	Kit.take()
	if not _exact.has(key):
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(at)
		shape.backface_collision = true
		_exact[key] = shape
	var it: ConcavePolygonShape3D = _exact[key]
	Kit.lock.unlock()
	return it

## One solid body for a thing: its surface, or boxes when it moves.
static func put(parent: Node, key: String, meshes: Array, moving := false) -> PhysicsBody3D:
	if not moving:
		return exact(parent, meshes)
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false  # It goes where its parent goes. Otherwise it would stay behind, and a door would be solid where it hung when shut.
	for b: AABB in boxes(key, meshes):
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = b.size
		cs.shape = shape
		cs.position = b.get_center()
		body.add_child(cs)
	parent.add_child(body)
	return body

## The same for a thing that is put together from loose pieces: everything visible below this node, from this child on. Cloth and
## roofs higher than `under` are left out, and whatever sways in the wind.
static func around(n: Node3D, key: String, from := 0, under := 99.0, moving := false) -> PhysicsBody3D:
	var meshes := seen(n, from, under)
	if not moving:
		return exact(n, meshes)
	Kit.take()
	var body := put(n, key, meshes, moving)
	Kit.lock.unlock()
	return body

static func _gather(n: Node, at: Transform3D, out: Array, under: float) -> void:
	if not n is Node3D or not (n as Node3D).visible or n is PhysicsBody3D:
		return
	at = at * (n as Node3D).transform
	var mi := n as MeshInstance3D
	if mi and mi.mesh and mi.visibility_range_begin == 0.0 and mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and (at * (Kit.bounds(mi.mesh) as AABB)).position.y < under and not sways(mi):
		out.append([mi.mesh, at])
	for c in n.get_children():
		_gather(c, at, out, under)

const SOFT := ["foliage", "leaves", "blades", "grass_wind", "far", "water"]  # The shaders of what gives way.

static var _firm := {}

## The corners of a mesh, three for each triangle, without its leaves.
static func firm(mesh: Mesh) -> PackedVector3Array:
	var gives := false
	for s in mesh.get_surface_count():
		gives = gives or soft(mesh.surface_get_material(s))
	if not gives:
		return Kit.corners(mesh)
	Kit.take()
	var out: PackedVector3Array = _firm.get(mesh, PackedVector3Array())
	if out.is_empty():
		for s in mesh.get_surface_count():
			if soft(mesh.surface_get_material(s)):
				continue
			var a := mesh.surface_get_arrays(s)
			var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			if a[Mesh.ARRAY_INDEX] == null:
				out.append_array(at)
			else:
				for i: int in a[Mesh.ARRAY_INDEX]:
					out.append(at[i])
		_firm[mesh] = out
	Kit.lock.unlock()
	return out

## Cloth and leaves that hang in the wind stop nobody.
static func sways(mi: GeometryInstance3D) -> bool:
	return soft(mi.material_override)

static func soft(m: Material) -> bool:
	return m is ShaderMaterial and (m as ShaderMaterial).shader != null and (m as ShaderMaterial).shader.resource_path.get_file().get_basename() in SOFT
