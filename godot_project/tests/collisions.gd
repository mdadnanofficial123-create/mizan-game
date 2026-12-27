extends SceneTree
## Does every thing in the world stop you exactly where it can be seen? Compares each kind of collision shape with the visible
## meshes, both ways round. AIR: something stops you, or bears you, where nothing can be seen. OPEN: something can be seen, and
## you walk through it. Of things that are alike (same size, same meshes) two are looked at.
## Needs a window: without one the places of repeated things cannot be read.
## godot --path godot_project -s tests/collisions.gd        Env: PART and PARTS, ONLY (air, open), MOST (lines, default 80)

const CELL := 6.0
const NEAR := 0.13  # So far may a shape stand out from what is seen.

var g: Node
var space: PhysicsDirectSpaceState3D
var cells := {}
var big := []
var meshes := {}
var faces := {}
var part := 0
var parts := 1
var seen := {}
var found := []
var looked := [0, 0]

func _initialize() -> void:
	await process_frame
	await process_frame
	part = int(OS.get_environment("PART"))
	parts = maxi(1, int(OS.get_environment("PARTS")))
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_collisions%d.json" % part
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(3.0).timeout
	g = current_scene
	space = g.world.get_world_3d().direct_space_state
	var shapes := []
	var things := []
	var todo: Array = [g.world]
	while todo.size() > 0:
		var n: Node = todo.pop_back()
		if n is CharacterBody3D or n is RigidBody3D or n == g.world.traffic or n is Node3D and not (n as Node3D).visible:
			continue
		todo.append_array(n.get_children())
		if n is CollisionShape3D and not n.disabled and n.get_parent() is StaticBody3D and n.shape and not n.shape is ConcavePolygonShape3D:
			shapes.append(n)
		elif n is MeshInstance3D and n.mesh and n.visibility_range_begin == 0.0:
			_add(things, n, n.mesh, n.global_transform)
		elif n is MultiMeshInstance3D and n.multimesh and n.multimesh.mesh and n.visibility_range_begin == 0.0:
			for i in (n.multimesh.instance_count if n.multimesh.visible_instance_count < 0 else n.multimesh.visible_instance_count):
				_add(things, n, n.multimesh.mesh, n.global_transform * n.multimesh.get_instance_transform(i))
	var only := OS.get_environment("ONLY")
	if only != "open":
		for cs: CollisionShape3D in shapes:
			_air(cs)
	if only != "air":
		_open_all(things)
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for f: Array in found.slice(0, int(OS.get_environment("MOST")) if OS.has_environment("MOST") else 80):
		print(f[1])
	print("COLLISIONS part %d: %d kinds of shapes, %d squares, %d do not match" % [part, looked[0], looked[1], found.size()])
	quit(1 if found.size() > 0 else 0)

func _add(things: Array, n: Node3D, mesh: Mesh, at: Transform3D) -> void:
	var box := at * mesh.get_aabb()
	if box.size.length() < 0.02:
		return
	var p := [box.grow(0.01), at, mesh, n]
	things.append(p)
	if box.size.x > 40.0 or box.size.z > 40.0:
		big.append(p)
		return
	for x in range(floori(box.position.x / CELL), floori(box.end.x / CELL) + 1):
		for z in range(floori(box.position.z / CELL), floori(box.end.z / CELL) + 1):
			var c := Vector2i(x, z)
			if not cells.has(c):
				cells[c] = []
			cells[c].append(p)

func _mine(key: String) -> bool:
	if absi(key.hash()) % parts != part or seen.get(key, 0) >= 2:
		return false
	seen[key] = seen.get(key, 0) + 1
	return true

func _tri(mesh: Mesh) -> TriangleMesh:
	if not meshes.has(mesh):
		meshes[mesh] = mesh.generate_triangle_mesh()
	return meshes[mesh]

func _sees(from: Vector3, to: Vector3) -> bool:
	for list: Array in [cells.get(Vector2i(floori(from.x / CELL), floori(from.z / CELL)), []), cells.get(Vector2i(floori(to.x / CELL), floori(to.z / CELL)), []), big]:
		for p: Array in list:
			if (p[0] as AABB).intersects_segment(from, to):
				var tri := _tri(p[2])
				var back: Transform3D = (p[1] as Transform3D).affine_inverse()
				if tri and not tri.intersect_segment(back * from, back * to).is_empty():
					return true
	return false

func _name(n: Node) -> String:
	var s := []
	while n and n != g.world and s.size() < 4:
		s.push_front(str(n.name).left(24))
		n = n.get_parent()
	return "/".join(s)

## Every side and the top of a shape, in a grid. The gaps between rails are fine, a whole side without anything to see is not.
func _air(cs: CollisionShape3D) -> void:
	var box: AABB = cs.shape.get_debug_mesh().get_aabb()
	var near := []
	for m in cs.get_parent().get_parent().get_children():
		if m is MeshInstance3D and m.mesh and near.size() < 6:
			near.append((m.mesh as Mesh).get_aabb().size.snappedf(0.1))
	if not _mine("%s %s" % [box.size.snappedf(0.05), near]):
		return
	looked[0] += 1
	var t := cs.global_transform
	var body: RID = (cs.get_parent() as StaticBody3D).get_rid()
	var low := (t * box).position.y
	var bad := []
	var worst := 0.0
	for side: Vector3 in [Vector3.UP, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var a := side.abs().max_axis_index()
		var u := (a + 1) % 3
		var v := (a + 2) % 3
		var out := (t.basis * side).normalized()
		var tried := 0
		var air := 0
		for i in 9:
			for j in 9:
				var q := box.get_center()
				q[a] += side[a] * box.size[a] / 2.0
				q[u] = box.position[u] + box.size[u] * (0.04 + 0.115 * i)
				q[v] = box.position[v] + box.size[v] * (0.04 + 0.115 * j)
				var at := t * q
				if at.y - low > 3.6 or at.y - low < 0.12:
					continue
				var spot := PhysicsPointQueryParameters3D.new()
				spot.position = at + out * 0.02
				if not space.intersect_point(spot, 1).is_empty():  # Inside another shape: nobody touches it there.
					continue
				var ask := PhysicsRayQueryParameters3D.create(at + out * 0.35, at - out * 0.6)
				var hit := space.intersect_ray(ask)
				if hit.is_empty() or hit["rid"] != body:  # Something else stands before it: nobody gets there.
					continue
				tried += 1
				if not _sees(at + out * 0.36, hit["position"] - out * NEAR):
					air += 1
		if tried > 14 and air >= tried * 0.88:
			bad.append("%s %d of %d" % [{Vector3.UP: "top", Vector3.LEFT: "-x", Vector3.RIGHT: "+x", Vector3.FORWARD: "-z", Vector3.BACK: "+z"}[side], air, tried])
			worst += (box.size[u] * box.size[v]) * (3.0 if side == Vector3.UP else 1.0)
	if bad.size() > 0:
		found.append([worst, "AIR   %-52s %s at %s, %.2f high: %s" % [_name(cs.get_parent().get_parent()), box.size.snappedf(0.01), t.origin.snappedf(0.1), (t * box).end.y, ", ".join(bad)]])

## All that can be seen between the knee and the chest, in squares of 20 cm. Squares next to each other in which nothing stops
## anybody are one piece.
func _open_all(things: Array) -> void:
	const SQUARE := 0.2
	var soft := _soft()
	var marks := {}
	for n in things.size():
		var p: Array = things[n]
		var box: AABB = p[0]
		if box.end.y < 0.35 or box.position.y > 1.25 or box.size.x * box.size.z > 40000.0 or soft.has((p[3] as Node).get_instance_id()):
			continue
		if not faces.has(p[2]):
			faces[p[2]] = (p[2] as Mesh).get_faces()
		var v: PackedVector3Array = (p[1] as Transform3D) * (faces[p[2]] as PackedVector3Array)
		for i in range(0, v.size(), 3):
			var a := v[i]
			if absi(floori(a.x / 24.0)) % parts != part:
				continue
			var b := v[i + 1]
			var c := v[i + 2]
			var low := minf(a.y, minf(b.y, c.y))
			var high := maxf(a.y, maxf(b.y, c.y))
			if high < 0.35 or low > 1.25:
				continue
			var long := maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a)))
			var steps := clampi(int(long / 0.15), 1, 60)
			for j in steps + 1:
				for k in steps + 1 - j:
					var q := a + (b - a) * j / steps + (c - a) * k / steps
					if q.y > 0.35 and q.y < 1.25:
						var cell := Vector2i(floori(q.x / SQUARE), floori(q.z / SQUARE))
						if not marks.has(cell):
							marks[cell] = [q.y, n]
	var ball := SphereShape3D.new()
	ball.radius = 0.15
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = ball
	var open := {}
	for cell: Vector2i in marks:
		looked[1] += 1
		var clear := true
		for y: float in [marks[cell][0], 0.45, 0.9]:
			ask.transform.origin = Vector3((cell.x + 0.5) * SQUARE, y, (cell.y + 0.5) * SQUARE)
			if not space.intersect_shape(ask, 1).is_empty():
				clear = false
				break
		if clear:
			open[cell] = marks[cell]
	while open.size() > 0:
		var group: Array = [open.keys()[0]]
		var by := {}
		by[open[group[0]][1]] = 1
		open.erase(group[0])
		var low := Vector2(group[0])
		var high := low
		var k := 0
		while k < group.size():
			for x in range(-1, 2):
				for z in range(-1, 2):
					var c: Vector2i = group[k] + Vector2i(x, z)
					if open.has(c):
						by[open[c][1]] = by.get(open[c][1], 0) + 1
						open.erase(c)
						group.append(c)
						low = low.min(Vector2(c))
						high = high.max(Vector2(c))
			k += 1
		if group.size() < 2:
			continue
		var most: int = by.keys().reduce(func(a: int, b: int) -> int: return a if by[a] > by[b] else b)
		var mid := (low + high + Vector2.ONE) / 2.0 * SQUARE
		found.append([group.size(), "OPEN  %4d squares, %.1f x %.1f at (%.1f, %.1f), %s: %s %s" % [group.size(), (high.x - low.x + 1.0) * SQUARE, (high.y - low.y + 1.0) * SQUARE, mid.x, mid.y,
			"indoors" if g.world.is_indoors(Vector3(mid.x, 0, mid.y)) else "outside", (things[most][2] as Mesh).get_aabb().size.snappedf(0.1), _look_of(things[most][3], things[most][2])]])

func _look_of(n: GeometryInstance3D, mesh: Mesh) -> String:
	var m: Material = n.material_override if n.material_override else mesh.surface_get_material(0)
	if m == null:
		return _name(n)
	if m is StandardMaterial3D:
		return "%s %s %s" % [_name(n), m.albedo_color.to_html(false), m.albedo_texture.resource_path.get_file() if m.albedo_texture else ""]
	return "%s %s" % [_name(n), (m as ShaderMaterial).shader.resource_path.get_file() if m is ShaderMaterial and (m as ShaderMaterial).shader else ""]

## Leaves, grass and flowers may be walked through.
func _soft() -> Dictionary:
	var out := {}
	for n: Node in g.world.find_children("*", "GeometryInstance3D", true, false):
		var m: Material = n.material_override
		if m == null and n is MeshInstance3D and n.mesh and n.mesh.get_surface_count() > 0:
			m = n.mesh.surface_get_material(0)
		if m == null and n is MultiMeshInstance3D and n.multimesh and n.multimesh.mesh and n.multimesh.mesh.get_surface_count() > 0:
			m = n.multimesh.mesh.surface_get_material(0)
		if m is ShaderMaterial and m.shader and (m.shader.code.contains("sway") or m.shader.code.contains("wind")):
			out[n.get_instance_id()] = 1
	return out
