extends SceneTree
## Finds furniture that can be seen but walked through, in every room of the city.
## godot --headless --path godot_project -s tests/solid.gd        Env: SMALLEST (cells of 0.2 m, default 5)

const CELL := 0.2

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_solid.json"
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(3.0).timeout
	var world: Node3D = current_scene.world
	var smallest := int(OS.get_environment("SMALLEST")) if OS.has_environment("SMALLEST") else 5
	var pieces := []
	var todo: Array = [world]
	while todo.size() > 0:
		var n: Node = todo.pop_back()
		if n is CharacterBody3D or n is RigidBody3D or n == world.traffic:
			continue
		todo.append_array(n.get_children())
		if n is MeshInstance3D and n.mesh and n.visible and n.visibility_range_begin == 0.0:
			pieces.append([n.global_transform * n.get_aabb(), n.global_transform, n.mesh])
	var names := []
	for k: String in world.venues:
		names.append([k, world.venues[k]["at"]])
	for k: String in world.homes:
		names.append(["home " + k, world.homes[k]["host"]])
	var space := world.get_world_3d().direct_space_state
	var faces := {}
	var bad := 0
	for r: Rect2 in world.rooms:
		var at := Vector3(r.get_center().x, 0, r.get_center().y)
		var label := "room"
		for n: Array in names:
			if r.has_point(Vector2(n[1].x, n[1].z)):
				label = n[0]
		var room := AABB(Vector3(r.position.x + 0.25, 0.25, r.position.y + 0.25), Vector3(r.size.x - 0.5, 0.75, r.size.y - 0.5))
		var seen := {}
		for p: Array in pieces:
			if not (p[0] as AABB).intersects(room):
				continue
			if not faces.has(p[2]):
				faces[p[2]] = (p[2] as Mesh).get_faces()
			var v: PackedVector3Array = (p[1] as Transform3D) * (faces[p[2]] as PackedVector3Array)
			for i in range(0, v.size(), 3):
				var box := AABB(v[i], Vector3.ZERO).expand(v[i + 1]).expand(v[i + 2])
				if not box.grow(0.001).intersects(room) or box.size.x * box.size.z > 9.0:
					continue
				var steps := clampi(int(box.size.length() / 0.12), 1, 24)
				for a in steps + 1:
					for b in steps + 1 - a:
						var q := v[i] + (v[i + 1] - v[i]) * a / steps + (v[i + 2] - v[i]) * b / steps
						if room.has_point(q):
							seen[Vector2i(floori(q.x / CELL), floori(q.z / CELL))] = maxf(q.y, seen.get(Vector2i(floori(q.x / CELL), floori(q.z / CELL)), 0.0))
		var open := {}
		for c: Vector2i in seen:
			var ball := SphereShape3D.new()
			ball.radius = 0.13
			var ask := PhysicsShapeQueryParameters3D.new()
			ask.shape = ball
			ask.transform.origin = Vector3((c.x + 0.5) * CELL, 0.3, (c.y + 0.5) * CELL)
			if not space.intersect_shape(ask, 4).any(func(h: Dictionary) -> bool: return h["collider"] is StaticBody3D or h["collider"] is AnimatableBody3D):
				open[c] = seen[c]
		while open.size() > 0:
			var group: Array = [open.keys()[0]]
			var top: float = open[group[0]]
			open.erase(group[0])
			var k := 0
			var low := Vector2(group[0])
			var high := low
			while k < group.size():
				for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)]:
					var c: Vector2i = group[k] + d
					if open.has(c):
						top = maxf(top, open[c])
						open.erase(c)
						group.append(c)
						low = low.min(Vector2(c))
						high = high.max(Vector2(c))
				k += 1
			var leaves := (low + high + Vector2.ONE) / 2.0 * CELL  # Leaves of a tree may be walked through; its trunk may not.
			if group.size() >= smallest and not world.trees.any(func(t: Vector3) -> bool: return Vector2(t.x, t.z).distance_to(leaves) < 2.2):
				bad += 1
				var mid := (low + high + Vector2.ONE) / 2.0 * CELL
				var here := Vector2(mid.x - at.x, mid.y - at.z)
				print("OPEN  %-16s %s from the middle, at %s, %.1f x %.1f m, %.2f high or more, %d cells" % [label, here.snapped(Vector2.ONE * 0.1), mid.snapped(Vector2.ONE * 0.1), (high.x - low.x + 1.0) * CELL, (high.y - low.y + 1.0) * CELL, top, group.size()])
	print("SOLID rooms %d, open pieces %d" % [world.rooms.size(), bad])
	quit(1 if bad > 0 else 0)
