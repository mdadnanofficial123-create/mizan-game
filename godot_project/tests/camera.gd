extends SceneTree
## Does the camera ever look through something that can be seen? Stands in every room and round every vehicle, looks all ways, and
## asks the visible meshes themselves (not their collision) whether one lies between the head and the camera.
## godot --headless --path godot_project -s tests/camera.gd        Env: PART and PARTS (of the rooms), ONLY (rooms, vehicles)

var pieces := []
var bad := {}  # What: [how often, where]
var tried := 0
var g: Node
var faces := {}

func _initialize() -> void:
	await process_frame
	await process_frame
	var gs := root.get_node("GameState")
	var part := int(OS.get_environment("PART"))
	var parts := maxi(1, int(OS.get_environment("PARTS")))
	gs.save_path = "user://test_camera%d.json" % part
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(3.0).timeout
	g = current_scene
	var only := OS.get_environment("ONLY")
	var space: PhysicsDirectSpaceState3D = g.world.get_world_3d().direct_space_state
	if only != "vehicles":
		_collect(g.world, false)
		for i in g.world.rooms.size():
			if i % parts != part:
				continue
			var r: Rect2 = g.world.rooms[i]
			var near := pieces.filter(func(p: Array) -> bool: return (p[0] as AABB).intersects(AABB(Vector3(r.position.x - 4, -1, r.position.y - 4), Vector3(r.size.x + 8, 6, r.size.y + 8))))
			var step := maxf(0.8, sqrt(r.get_area() / 16.0))
			var x := r.position.x + 0.45
			while x < r.end.x - 0.4:
				var z := r.position.y + 0.45
				while z < r.end.y - 0.4:
					if _free(space, Vector3(x, 0.1, z)):
						_look(near, Vector3(x, 0.05, z), 2.4, "room %d" % i)
					z += step
				x += step
	if only != "rooms" and part == 0:
		pieces.clear()
		var seen := {}
		var all: Array = g.rides.fleet.duplicate()
		for c in g.world.traffic.cars if "cars" in g.world.traffic else []:
			all.append(c["node"] if c is Dictionary else c)
		for c: Node3D in all:
			var kind := str(c.spec["model"]) if "spec" in c else "traffic " + str(c.name).rstrip("0123456789@")
			if seen.has(kind) or not c.is_visible_in_tree():
				continue
			seen[kind] = 1
			pieces.clear()
			_collect(c, true)
			var box := AABB()
			for p: Array in pieces:
				box = p[0] if box.size == Vector3.ZERO else box.merge(p[0])
			var mid := box.get_center()
			for a in 20:
				var way := Vector3(sin(a * TAU / 20), 0, cos(a * TAU / 20))
				for far: float in [0.45, 1.2, 2.2]:
					var out := minf(box.size.x / 2 / maxf(0.01, absf(way.x)), box.size.z / 2 / maxf(0.01, absf(way.z)))
					var at := mid + way * (out + far)
					at.y = box.position.y + 0.02
					if _free(space, at + Vector3(0, 0.05, 0)):
						_look(pieces, at, 3.5, kind)
	var list := bad.keys()
	list.sort_custom(func(a: String, b: String) -> bool: return bad[a][0] > bad[b][0])
	for k: String in list.slice(0, 40):
		print("THROUGH %4d x %s   first at %s" % [bad[k][0], k, bad[k][1]])
	print("CAMERA part %d: %d views, %d kinds of things looked through" % [part, tried, bad.size()])
	quit(1 if bad.size() > 0 else 0)

func _collect(top: Node, moving: bool) -> void:
	var todo: Array = [top]
	while todo.size() > 0:
		var n: Node = todo.pop_back()
		if not moving and (n is CharacterBody3D or n is RigidBody3D or n == g.world.traffic) or n is Node3D and not (n as Node3D).visible:
			continue
		todo.append_array(n.get_children())
		if n is MeshInstance3D and n.mesh and n.visibility_range_begin == 0.0 and not n.get_aabb().size.is_zero_approx():
			pieces.append([(n.global_transform * n.get_aabb()).grow(0.01), n.global_transform.affine_inverse(), n.mesh, n])

func _free(space: PhysicsDirectSpaceState3D, at: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var body := CapsuleShape3D.new()
	body.radius = 0.28
	body.height = 1.6
	q.shape = body
	q.transform.origin = at + Vector3(0, 0.95, 0)
	q.exclude = [g.player.get_rid()]
	return space.intersect_shape(q, 1).is_empty()

func _look(near: Array, at: Vector3, far: float, label: String) -> void:
	g.player.indoors = label.begins_with("room")  # In a room nothing counts as thin.
	var from: Vector3 = at + Vector3(0, float(OS.get_environment("EYE")) if OS.has_environment("EYE") else 0.87 * g.player.tall, 0)
	for a in 16:
		for pitch: float in [-0.45, -0.1]:
			var way := (Basis(Vector3.UP, a * TAU / 16) * Basis(Vector3.RIGHT, pitch)).z
			var to: Vector3 = from + way * (g.player.spring_arm.reach(from, way, far) + 0.03)
			tried += 1
			for p: Array in near:
				if not (p[0] as AABB).intersects_segment(from, to):
					continue
				if not faces.has(p[2]):
					faces[p[2]] = (p[2] as Mesh).generate_triangle_mesh()
				var tri: TriangleMesh = faces[p[2]]
				var hit: Dictionary = tri.intersect_segment((p[1] as Transform3D) * from, (p[1] as Transform3D) * to) if tri else {}
				if not hit.is_empty():
					var n: Node = p[3]
					var what := "%s: %s/%s" % [label, n.get_parent().name, n.name]
					if not bad.has(what):
						bad[what] = [0, "%s hit %s of %.2f %s, towards %.0f, %.0f deg" % [at.snappedf(0.01), ((p[1] as Transform3D).affine_inverse() * (hit["position"] as Vector3) - from).snappedf(0.01), from.distance_to(to), (p[2] as Mesh).get_aabb().size.snappedf(0.1), a * 22.5, rad_to_deg(pitch)]]
					bad[what][0] += 1
