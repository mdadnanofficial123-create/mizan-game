extends SceneTree
## Pictures of the sky through a day, and a check that sun, moon and brightness never jump.
## godot --path godot_project --resolution 1280x720 -s tests/sky.gd    Env: SHOT_DIR

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_sky.json"
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(3.0).timeout
	var g := current_scene
	g.hud.visible = false
	var clock := root.get_node("PrayerClock")
	clock.running = false
	var sun: DirectionalLight3D = g.get_node("DirectionalLight3D")
	var day: Node = sun.get_meta("day")
	var worst := [0.0, 0.0, 0.0, 0.0]
	var before := []
	var h := 0.0
	while h < 24.0:
		clock.hour = h
		day._process(0.016)
		var now := [-sun.global_basis.z, sun.light_energy, day.env.ambient_light_energy]
		if not before.is_empty():
			var turn: float = rad_to_deg((now[0] as Vector3).angle_to(before[0]))
			if turn > worst[0] and maxf(now[1], before[1]) > 0.02:
				worst[0] = turn
				worst[1] = h
			worst[2] = maxf(worst[2], absf(now[1] - before[1]))
			worst[3] = maxf(worst[3], absf(now[2] - before[2]))
		before = now
		h += 0.01
	print("%s  the light turns at most %.2f degrees in 0.01 hour (at %.2f), brightness changes by %.3f, sky light by %.3f" % (["PASS" if worst[0] < 0.6 and worst[2] < 0.05 and worst[3] < 0.02 else "FAIL", worst[0], worst[1], worst[2], worst[3]]))
	var cam := Camera3D.new()
	g.add_child(cam)
	cam.far = 1500
	var n := 0
	for v: Array in [[5.6, Vector3(1, 0.3, 0.2)], [6.5, Vector3(1, 0.3, 0.2)], [9.0, Vector3(0.6, 0.45, -1)], [12.5, Vector3(-0.4, 0.5, 1)], [15.5, Vector3(-1, 0.45, -0.4)], [17.6, Vector3(-1, 0.3, 0.3)], [18.3, Vector3(-1, 0.25, 0.4)], [19.0, Vector3(-1, 0.3, 0.2)], [22.0, Vector3(0.5, 0.6, 1)]]:
		clock.hour = v[0]
		cam.global_position = Vector3(0, 13, 40)
		cam.look_at(cam.global_position + v[1])
		cam.fov = 80
		cam.make_current()
		await create_timer(0.5).timeout
		cam.make_current()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/sky_%d.png" % [OS.get_environment("SHOT_DIR"), n])
		n += 1
	quit()
