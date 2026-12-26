extends SceneTree
## Pictures of house fronts from the street, always from the same places, to compare versions.
## godot --path godot_project --resolution 1280x720 -s tests/street.gd    Env: SHOT_DIR, TAG, ONLY (start of a section name: nine places with it)

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_street.json"
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(4.0).timeout
	var g := current_scene
	g.city.director.gap = 1e9
	g.hud.visible = false
	g.player.model.visible = false
	root.get_node("PrayerClock").hour = 9.5
	var cam := Camera3D.new()
	g.add_child(cam)
	cam.far = 1500
	var spots := []
	for b: Array in g.world.bays:
		var t: Transform3D = b[1]
		if OS.get_environment("ONLY") != "" and not String(b[0]).begins_with(OS.get_environment("ONLY")):
			continue
		if OS.get_environment("ONLY") == "" and t.origin.y > 6.5 and not b[0] in ["glass", "office"] or t.origin.length() > 260.0:
			continue
		if not spots.any(func(s: Array) -> bool: return (s[1] == b[0] and OS.get_environment("ONLY") == "") or s[0].origin.distance_to(t.origin) < 6.0):
			var from := t.origin + t.basis.z.normalized() * 13.0
			from.y = 1.7
			var ray := PhysicsRayQueryParameters3D.create(from, t.origin + t.basis.z.normalized() * 1.6)
			if OS.get_environment("ONLY").begins_with("roof") or OS.get_environment("ONLY").begins_with("front") or g.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
				spots.append([t, b[0]])
	var only := OS.get_environment("ONLY")
	if only != "":
		spots = range(9).map(func(i: int) -> Array: return [spots[i * spots.size() / 9][0], "%s%d" % [only, i]])
	for k in spots.size():
		var t: Transform3D = spots[k][0]
		var z := t.basis.z.normalized()
		var x := t.basis.x.normalized()
		for v: Array in [["a", z * 13.0 + x * 7.0, 1.7], ["b", z * 5.0 + x * 2.6, t.origin.y + (1.8 if only.begins_with("front") else 0.4)]]:
			var from: Vector3 = t.origin + v[1]
			from.y = t.origin.y + 5.0 if only.begins_with("roof") else v[2]
			g.player.global_position = Vector3(from.x, 0.1, from.z)
			cam.make_current()
			cam.global_position = from
			cam.look_at(t.origin + Vector3(0, 2.0 if only.begins_with("front") else 0.0, 0) + Vector3(0, 0.6 if v[0] == "a" else -0.2, 0))
			await create_timer(0.7).timeout
			cam.make_current()
			await process_frame
			await process_frame
			root.get_texture().get_image().save_png("%s/st_%s%s_%s.png" % [OS.get_environment("SHOT_DIR"), spots[k][1], v[0], OS.get_environment("TAG")])
	quit()
