extends SceneTree
## Pictures of whole buildings and streets, always from the same places, to compare versions.
## godot --path godot_project --resolution 1280x720 -s tests/blocks.gd    Env: SHOT_DIR, TAG, ONLY (numbers)

const VIEWS := [[Vector3(35, 1.7, 40), Vector3(66, 7, 24)], [Vector3(44, 1.7, -36), Vector3(24, 6, -62)], [Vector3(42, 1.7, 0), Vector3(66, 9, 24)], [Vector3(84, 1.7, 40), Vector3(108, 7, 64)],
	[Vector3(-84, 1.7, -78), Vector3(-104, 4, -100)], [Vector3(-3, 1.7, 40), Vector3(-30, 5, 20)], [Vector3(124, 1.7, 8), Vector3(108, 7, 24)], [Vector3(126, 1.7, 0), Vector3(150, 16, -24)], [Vector3(0, 32, 40), Vector3(60, 4, 90)],
	[Vector3(0, 26, -60), Vector3(20, 30, -200)], [Vector3(200, 1.7, -40), Vector3(240, 20, -90)], [Vector3(-60, 14, 0), Vector3(-200, 26, -30)],
	[Vector3(146, 1.7, -40), Vector3(132, 5, -63)], [Vector3(118, 1.7, 0), Vector3(106, 5, -20)]]

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_blocks.json"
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
	for i in VIEWS.size():
		if OS.has_environment("ONLY") and not str(i) in OS.get_environment("ONLY").split(","):
			continue
		var from: Vector3 = VIEWS[i][0]
		g.player.global_position = Vector3(from.x, 0.1, from.z)
		cam.global_position = from
		cam.look_at(VIEWS[i][1])
		cam.make_current()
		await create_timer(0.8).timeout
		cam.make_current()
		await process_frame
		await process_frame
		root.get_texture().get_image().save_png("%s/bl_%d%s.png" % [OS.get_environment("SHOT_DIR"), i, OS.get_environment("TAG")])
	quit()
