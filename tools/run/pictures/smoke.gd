extends SceneTree
# Exhaust and damage smoke, standing and driving. 6 pictures.
func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState"); gs.save_path = "user://smoke.json"; gs.new_life({"gender": "boy"}); gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(4.0).timeout
	var g := current_scene; g.city.director.gap = 1e9; g.hud.visible = false
	root.get_node("PrayerClock").hour = 8.0
	for o: Dictionary in g.world.traffic.cars.duplicate(): g.world.traffic.remove_car(o)
	var c: CharacterBody3D = g.rides.car
	var cam := Camera3D.new(); g.add_child(cam); cam.fov = 50; cam.physics_interpolation_mode = 2
	var out := Image.create(1920, 1080, false, Image.FORMAT_RGB8); var n := 0
	g.rides._drive()
	for row: Array in [["engine", 20.0, 0.0], ["engine", 20.0, 0.0], ["dents", 60.0, 0.0], ["dents", 60.0, 16.0], ["dents", 85.0, 0.0], ["dents", 85.0, 16.0]]:
		c.state.merge({"dents": 0.0, "engine": 100.0, "fuel": 30.0}, true); c.state[row[0]] = row[1]
		if row[0] == "engine": c.state["dents"] = 0.0
		var v: float = 14.0 if n == 1 else row[2]
		c.global_position = Vector3(1.75, 0.02, 200); c.rotation.y = PI; c.slip = 0.0; c.reset_physics_interpolation()
		for i in 150:
			await physics_frame
			c.speed = v; c.last_speed = v
			if v == 0.0: c.global_position = Vector3(1.75, 0.02, 200)
			cam.current = true
			var back: float = 1.0 if n < 2 else -0.4
			cam.global_position = c.global_position + Vector3(4.6, 1.7, 5.0 * back + (2.0 if v > 0.0 else 0.0)); cam.look_at(c.global_position + Vector3(0, 0.9, (2.4 if n < 2 else 0.2) + (2.5 if v > 0.0 and n > 1 else 0.0)))
		await process_frame
		var im := root.get_viewport().get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.resize(640, 360)
		out.blit_rect(im, Rect2i(0, 0, 640, 360), Vector2i(n % 3 * 640, n / 3 * 360)); n += 1
	out.crop(1920, 720); out.save_png("C:/Users/minis/AppData/Local/Temp/claude/s/037170259108/scratchpad/smoke.png"); print("DONE"); quit()
