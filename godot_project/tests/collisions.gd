extends SceneTree
## Does every thing in the world stop you exactly where it can be seen? Compares each kind of collision shape with the visible
## meshes, both ways round. AIR: something stops you, or bears you, where nothing can be seen. OPEN: something can be seen, and
## you walk through it. Of things that are alike (same size, same meshes) two are looked at.
## godot --headless --path godot_project -s tests/collisions.gd        Env: PART and PARTS, ONLY (air, open), MOST (lines, default 80)

const CELL := 6.0
const NEAR := 0.13  # So far may a shape stand out from what is seen.

var g: Node
var space: PhysicsDirectSpaceState3D
var cells := {}
var big := []
var meshes := {}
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
		for t: Array in things:
			_open(t)
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for f: Array in found.slice(0, int(OS.get_environment("MOST")) if OS.has_environment("MOST") else 80):
		print(f[1])
	print("COLLISIONS part %d: %d kinds of shapes, %d kinds of things, %d do not match" % [part, looked[0], looked[1], found.size()])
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
				var ask := PhysicsRayQueryParameters3D.create(at + out * 0.35, at - out * 0.6)
				var hit := space.intersect_ray(ask)
				if hit.is_empty() or hit["rid"] != body:  # Something else stands before it: nobody gets there.
					continue
				tried += 1
				if not _sees(at + out * 0.36, hit["position"] - out * NEAR):
					air += 1
		if tried > 5 and air >= tried * 0.88:
			bad.append("%s %d of %d" % [{Vector3.UP: "top", Vector3.LEFT: "-x", Vector3.RIGHT: "+x", Vector3.FORWARD: "-z", Vector3.BACK: "+z"}[side], air, tried])
			worst += (box.size[u] * box.size[v]) * (3.0 if side == Vector3.UP else 1.0)
	if bad.size() > 0:
		found.append([worst, "AIR   %-52s %s at %s, %.2f high: %s" % [_name(cs.get_parent().get_parent()), box.size.snappedf(0.01), t.origin.snappedf(0.1), (t * box).end.y, ", ".join(bad)]])

## Points on what can be seen, from the knee to the head: is there something solid close by?
func _open(p: Array) -> void:
	var box: AABB = p[0]
	if box.size.y < 0.3 or maxf(box.size.x, box.size.z) < 0.12 or not _mine("%s %s" % [(p[2] as Mesh).get_aabb().size.snappedf(0.05), str((p[3] as Node).name).rstrip("0123456789@")]):
		return
	var f: PackedVector3Array = (p[2] as Mesh).get_faces()
	if f.is_empty():
		return
	looked[1] += 1
	var luck := RandomNumberGenerator.new()
	luck.seed = 5
	var tried := 0
	var open := 0
	var where := Vector3.ZERO
	var ball := SphereShape3D.new()
	ball.radius = 0.16
	for i in 160:
		if tried >= 30:
			break
		var k := luck.randi() % (f.size() / 3) * 3
		var a := luck.randf()
		var b := luck.randf() * (1.0 - a)
		var q: Vector3 = (p[1] as Transform3D) * (f[k] + (f[k + 1] - f[k]) * a + (f[k + 2] - f[k]) * b)
		var ray := space.intersect_ray(PhysicsRayQueryParameters3D.create(q + Vector3(0, 0.02, 0), q + Vector3(0, -2.2, 0)))
		if ray.is_empty() or q.y - ray["position"].y < 0.3 or q.y - ray["position"].y > 1.8:
			continue
		tried += 1
		var ask := PhysicsShapeQueryParameters3D.new()
		ask.shape = ball
		ask.transform.origin = q
		if space.intersect_shape(ask, 1).is_empty():
			open += 1
			where = q
	if tried >= 6 and open > tried * 0.6:
		found.append([box.size.x * box.size.y + box.size.z * box.size.y, "OPEN  %-52s %s at %s: %d of %d" % [_name(p[3]), box.size.snappedf(0.01), where.snappedf(0.1), open, tried]])
