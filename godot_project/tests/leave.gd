extends SceneTree
## Leaves the city at the moment a tile is being built: three times to the menu and back, then the game closes in the same way.
## Needs a window. godot --path godot_project --resolution 640x360 -s tests/leave.gd   It must end by itself; a freeze is a fault.
func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_leave.json"
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	for round_ in 3:
		change_scene_to_file("res://scenes/courtyard.tscn")
		await create_timer(3.0).timeout
		var g := current_scene
		var tries := 0
		while g.world.island.work < 0 and tries < 4000:
			g.player.global_position = [Vector3(-90, 0.1, -300), Vector3(1, 0.1, 150)][(tries / 200) % 2]
			tries += 1
			await process_frame
		print("LEAVE round %d while building: %s at %.1f s" % [round_, g.world.island.work >= 0, Time.get_ticks_msec() / 1000.0])
		if round_ == 2:
			quit()
			return
		var t := Time.get_ticks_msec()
		change_scene_to_file("res://scenes/main_menu.tscn" if ResourceLoader.exists("res://scenes/main_menu.tscn") else "res://scenes/courtyard.tscn")
		await create_timer(1.0).timeout
		print("PASS  away after %d ms" % (Time.get_ticks_msec() - t))
