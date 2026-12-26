extends SceneTree
## Rain must stay outside. Finds how much of the picture changes from frame to frame inside rooms during a storm.
## godot --path godot_project --resolution 1280x720 -s tests/rain.gd    Env: SHOT_DIR for pictures

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_rain.json"
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(4.0).timeout
	var g := current_scene
	g.city.director.gap = 1e9
	g.hud.visible = false
	g.player.model.visible = false
	root.get_node("PrayerClock").running = false
	root.get_node("PrayerClock").hour = 11.0
	var cam := Camera3D.new()
	g.add_child(cam)
	cam.fov = 75
	g.weather.set_to("storm")
	var spots := {"home": [Vector3(-13.0, 0, -11), Vector3(-20, 1.6, -13)], "masjid": [Vector3(15, 0, -13), Vector3(21, 1.8, -21)], "outside": [Vector3(0, 0, 3), Vector3(-20, 2, 3)]}
	for id: String in ["hospital", "iron_gym", "library", "police", "butcher"]:
		var v: Dictionary = g.world.venues[id]
		var way: Vector3 = (v["at"] - v["door"]).normalized()
		spots[id] = [v["door"] + way * 3.0, v["at"] + way + Vector3(0, 1.8, 0)]
	for id: String in ["tower", "stair", "office"]:
		var h: Dictionary = g.world.halls[id]
		spots[id] = [h["in"], h["in"] + Vector3(sin(h["yaw"]), 0.3, cos(h["yaw"])) * 6.0]
	var bad := 0
	for id: String in spots:
		var at: Vector3 = spots[id][0]
		# Walk there from 8 metres away, as a player does.
		for i in 60:
			g.player.global_position = Vector3(at.x + 8.0 * (1.0 - i / 59.0), 0.1, at.z)
			cam.global_position = g.player.global_position + Vector3(0, 1.6, 0)
			cam.look_at(spots[id][1])
			cam.make_current()
			await process_frame
		g.nature.rain = 1.0
		await create_timer(2.5).timeout
		g.crowd.visible = false
		var with_ := root.get_texture().get_image()
		if OS.has_environment("SHOT_DIR"):
			with_.save_png("%s/rain_%s.png" % [OS.get_environment("SHOT_DIR"), id])
		g.nature.drops.visible = false
		await process_frame
		await process_frame
		await process_frame
		var bare := root.get_texture().get_image()
		g.nature.drops.visible = true
		var n := 0
		for y in range(0, with_.get_height(), 3):
			for x in range(0, with_.get_width(), 2):
				var a := with_.get_pixel(x, y)
				var b := bare.get_pixel(x, y)
				if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > 0.05:
					n += 1
		print("RAIN  %-9s %d points differ" % [id, n])
	quit()
