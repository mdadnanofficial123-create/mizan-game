extends SceneTree
## Pictures of the whole houses from Blender inside the game, by day and at night, on the meadow by the lake.
func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://probe_%d.json" % OS.get_process_id()
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(4.0).timeout
	var g := current_scene
	root.get_node("PrayerClock").hour = 10.0
	g.hud.visible = false
	var W := load("res://scripts/world/whole_house.gd")
	var x := -196.0
	for id: String in ["workshop", "terrace_shop", "medina_court", "small_house", "flats", "half_built"]:
		var wide: float = W.facts()[id]["size"][0]
		W.put(g, id, Vector3(x + wide / 2, 0, 236), 0.0, int(x))
		x += wide + 2.0
	g.player.global_position = Vector3(-160, 0.2, 247)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	await create_timer(4.0).timeout
	var n := 0
	for v: Array in [[Vector3(-176, 1.7, 251), Vector3(-184, 3.4, 238), 10.0], [Vector3(-150, 1.7, 256), Vector3(-154, 5, 236), 10.0], [Vector3(-185, 13, 256), Vector3(-168, 3, 236), 10.0], [Vector3(-165, 2.2, 254), Vector3(-160, 5, 236), 21.0]]:
		root.get_node("PrayerClock").hour = v[2]
		cam.global_position = v[0]
		cam.look_at(v[1])
		await create_timer(1.5).timeout
		await RenderingServer.frame_post_draw
		var i := root.get_texture().get_image()
		i.resize(960, 540)
		i.save_png("C:/MyVibeGame/.claude/worktrees/mechanics-fixes/.run/st/wh%d.png" % n)
		n += 1
	print("SAY done, ", Performance.get_monitor(Performance.TIME_FPS), " fps")
	quit()
