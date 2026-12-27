extends SceneTree
## Jumps in and out of the island for a while, so that tiles are built and let go all the time. A crash or an error is a fault.
## With a window tiles are built on a second thread, as in play:  godot --path godot_project --resolution 640x360 -s tests/island_stress.gd

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_island_stress_%d.json" % OS.get_process_id()
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(5.0).timeout
	var g := current_scene
	g.city.director.gap = 1e9
	var p: CharacterBody3D = g.player
	var from := Time.get_ticks_msec()
	var jumps := 0
	var most := 0
	while Time.get_ticks_msec() - from < 45000:
		p.global_position = [Vector3(1, 0.1, 6), Vector3(-90, 0.1, -300), Vector3(90, 0.1, -520), Vector3(0, 0.1, -700), Vector3(120, 0.1, 150), Vector3(-150, 0.1, -600)][jumps % 6]
		jumps += 1
		await create_timer(randf_range(0.2, 2.2)).timeout
		most = maxi(most, g.world.island.going.size())
	print("PASS  %d jumps, %d tiles built, at most %d waiting to go, on %s" % [jumps, g.world.island.log_.size(), most, "one thread" if DisplayServer.get_name() == "headless" else "a second thread"])
	print("STRESS 0 failed")
	quit()
