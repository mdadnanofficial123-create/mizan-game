extends SceneTree
## Where the triangles are: adds them up by kind for a place, as far as each piece is drawn there.
## godot --headless --path godot_project -s tests/census.gd      Env: COST_AT "x,z"

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_census.json"
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(3.0).timeout
	var parts := (OS.get_environment("COST_AT") if OS.has_environment("COST_AT") else "40,40").split(",")
	var at := Vector3(float(parts[0]), 1.7, float(parts[1]))
	var sum := {}
	var todo: Array = [current_scene]
	while todo.size() > 0:
		var n: Node = todo.pop_back()
		todo.append_array(n.get_children())
		if n is Node3D and not (n as Node3D).is_visible_in_tree():
			continue
		var count := 0
		var name_ := ""
		if n is MultiMeshInstance3D and n.multimesh and n.multimesh.mesh:
			count = n.multimesh.mesh.get_faces().size() / 3 * n.multimesh.instance_count
			name_ = "many: " + ("grass" if n.multimesh.instance_count > 700 else "windows")
		elif n is MeshInstance3D and n.mesh:
			count = n.mesh.get_faces().size() / 3
			name_ = n.get_parent().get_script().resource_path.get_file() if n.get_parent().get_script() else n.get_parent().get_class()
		if count == 0:
			continue
		var g := n as GeometryInstance3D
		var d := (g.global_transform * g.get_aabb().get_center()).distance_to(at)
		if (g.visibility_range_end > 0.0 and d > g.visibility_range_end) or d < g.visibility_range_begin:
			continue
		name_ += "  end %d%s" % [int(g.visibility_range_end), "" if g.cast_shadow else "  no shadow"]
		var c: Array = sum.get_or_add(name_, [0, 0])
		c[0] += count
		c[1] += 1
	var rows := sum.keys()
	rows.sort_custom(func(a: String, b: String) -> bool: return sum[a][0] > sum[b][0])
	for k: String in rows.slice(0, 22):
		print("TRI %8dk in %5d  %s" % [sum[k][0] / 1000, sum[k][1], k])
	quit()
