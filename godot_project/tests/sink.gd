extends SceneTree
## Pictures of a car going down, from the surface to the bottom, and of the end screen.
## godot --path godot_project --resolution 1280x720 --fixed-fps 30 -s tests/sink.gd    Env: SHOT_DIR

func snap(id: String) -> void:
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png("%s/sink_%s.png" % [OS.get_environment("SHOT_DIR"), id])

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_sink.json"
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(3.0).timeout
	var g := current_scene
	g.city.director.gap = 1e9
	root.get_node("PrayerClock").hour = 10.0
	g.rides._drive()
	var car: CharacterBody3D = g.rides.car
	car.global_position = Vector3(20, 0.1, 108)
	car.rotation.y = 0.0
	car.speed = 8.0
	g.player.yaw = PI + 0.7
	if g.sheet.visible:
		print("A sheet was open")
		g.sheet.choose(-1)
	for i in 6:
		await create_timer(1.7).timeout
		await snap(str(i))
	g.city.peril.air = 0.1
	await create_timer(9.0).timeout
	await snap("end")
	quit()
