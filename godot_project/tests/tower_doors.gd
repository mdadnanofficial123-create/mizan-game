extends SceneTree
## Every tower must have its front door in the outer wall, not behind the glass of the lobby.
## godot --headless --path godot_project -s tests/tower_doors.gd      Env: SHOT_DIR (with a window)
func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_tower_doors.json"
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(3.0).timeout
	var g := current_scene
	root.get_node("PrayerClock").hour = 9.5
	var seen := 0
	var bad := 0
	var shots := 0
	var cam := Camera3D.new()
	g.add_child(cam)
	for f: Dictionary in g.world.fronts:
		if f["kind"] != "tower" or f["at"].x < 95.0:
			continue
		seen += 1
		var out := Vector3(sin(f["yaw"]), 0, cos(f["yaw"]))
		var door := 1e9
		var front := -1e9
		for b: Array in g.world.bays:
			var way: Vector3 = b[1].origin - f["at"]
			if b[1].origin.y > 3.0 or absf(way.dot(Vector3(out.z, 0, -out.x))) > 4.0 or absf(way.dot(out)) > 2.0 or b[1].basis.z.normalized().dot(out) < 0.9:
				continue
			front = maxf(front, way.dot(out))
			if b[0].begins_with("entry") and absf(way.dot(Vector3(out.z, 0, -out.x))) < 0.1:
				door = way.dot(out)
		if absf(door - front) > 0.05:
			bad += 1
			print("FAIL door at ", f["at"], " door ", door, " wall ", front)
		if OS.has_environment("SHOT_DIR") and shots < 4 and seen % 3 == 2:
			g.player.global_position = f["at"] + out * 9 + Vector3(0, 0.1, 0)
			await create_timer(1.0).timeout
			cam.make_current()
			cam.look_at_from_position(f["at"] + out * 6.5 + Vector3(out.z, 0, -out.x) * 2.5 + Vector3(0, 1.8, 0), f["at"] + Vector3(0, 1.7, 0))
			await create_timer(0.4).timeout
			root.get_texture().get_image().save_png(OS.get_environment("SHOT_DIR") + "/zd_%d.png" % shots)
			shots += 1
	print("TOWER DOORS %s: %d towers, %d wrong" % ["PASS" if bad == 0 and seen > 0 else "FAIL", seen, bad])
	quit()
