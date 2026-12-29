extends SceneTree
## Looks for things that stand in front of the writing on a sign, or cut through its board.
## godot --headless --path godot_project -s tests/signs.gd

const FAR := 1.6  # How far in front of the board must be free, in metres.

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_signs.json"
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(3.0).timeout
	var world: Node3D = current_scene.world
	var pieces := []
	var todo: Array = [world]
	while todo.size() > 0:
		var n: Node = todo.pop_back()
		todo.append_array(n.get_children())
		if n.name.begins_with("beam"):  # The light of a car, no thing.
			continue
		if n is MeshInstance3D and n.mesh and n.visibility_range_begin == 0.0:
			pieces.append([n.global_transform * n.get_aabb(), n.global_transform, n.mesh, n])
		elif n is MultiMeshInstance3D and n.multimesh and n.multimesh.mesh and n.visibility_range_begin == 0.0 and n.multimesh.instance_count < 700:
			var box: AABB = n.multimesh.mesh.get_aabb()
			for i in n.multimesh.instance_count:
				var t: Transform3D = n.global_transform * n.multimesh.get_instance_transform(i)
				pieces.append([t * box, t, n.multimesh.mesh, n])
	var bad := 0
	for mi: MeshInstance3D in current_scene.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh and mi.mesh.get_surface_count() == 0:  # Built, but never sent to the graphics card.
			bad += 1
			print("INVISIBLE  %s under %s" % [mi.name, mi.get_parent().get_path()])
	var faces := {}
	for s: Dictionary in world.signs:
		for back in (2 if s["both"] else 1):
			var at := Transform3D(Basis(Vector3.UP, float(s["yaw"]) + back * PI), s["pos"])
			var size: Vector2 = s["size"]
			var clear := AABB(Vector3(-size.x * 0.47, -size.y * 0.38, 0.05), Vector3(size.x * 0.94, size.y * 0.76, FAR))
			var round_it := at * clear
			var hits := 0
			var by := {}  # What covers it.
			var low := Vector3.ONE * 99.0
			var high := -low
			for p: Array in pieces:
				if not (p[0] as AABB).intersects(round_it):
					continue
				var before := hits
				if not faces.has(p[2]):
					faces[p[2]] = (p[2] as Mesh).get_faces()
				var v: PackedVector3Array = (at.affine_inverse() * (p[1] as Transform3D)) * (faces[p[2]] as PackedVector3Array)
				for i in range(0, v.size(), 3):
					var a := v[i]
					var b := v[i + 1]
					var c := v[i + 2]
					var tri := AABB(a, Vector3.ZERO).expand(b).expand(c)
					if tri.grow(0.0005).intersects(clear) and _cuts(a, b, c, clear):
						hits += 1
						low = low.min(tri.position.max(clear.position))
						high = high.max(tri.end.min(clear.end))
				if hits > before:
					by[p[3]] = 1
			if hits > 0:
				bad += 1
				print("COVERED  %-24s at %s  %d triangles, x %.2f to %.2f, y %.2f to %.2f, z %.2f to %.2f  %s" % [s["text"], s["pos"].snapped(Vector3.ONE * 0.1), hits, low.x, high.x, low.y, high.y, low.z, high.z, by.keys().map(func(n: Node3D) -> String: return "%s of %s, %s, middle %s size %s" % [n.name, n.get_parent().name, n.get_groups(), (n.global_transform * n.get_aabb()).get_center().snapped(Vector3.ONE * 0.1), n.get_aabb().size.snapped(Vector3.ONE * 0.01)])])
	print("SIGNS %d, covered %d" % [world.signs.size(), bad])
	quit(1 if bad > 0 else 0)

## Whether a triangle really passes through a box, by the separating axis test.
func _cuts(a: Vector3, b: Vector3, c: Vector3, box: AABB) -> bool:
	var mid := box.get_center()
	var h := box.size / 2.0
	var v := [a - mid, b - mid, c - mid]
	var e := [b - a, c - b, a - c]
	var axes := [(e[0] as Vector3).cross(e[1])]
	for i: Vector3 in e:
		axes.append_array([Vector3(0, -i.z, i.y), Vector3(i.z, 0, -i.x), Vector3(-i.y, i.x, 0)])
	for x: Vector3 in axes:
		if x.length_squared() < 1e-9:
			continue
		var p0: float = x.dot(v[0])
		var p1: float = x.dot(v[1])
		var p2: float = x.dot(v[2])
		var r := h.x * absf(x.x) + h.y * absf(x.y) + h.z * absf(x.z)
		if minf(p0, minf(p1, p2)) > r or maxf(p0, maxf(p1, p2)) < -r:
			return false
	return true
