extends SceneTree
## The lamps of vehicles by day and by night: headlights by hand, indicators, hazard lights and brakes.
## Env: OUT (png), KINDS (kinds of data/vehicles.json, one row each), HOUR. Columns: front with the left indicator, back with brakes and right indicator, by the
## camera of the player with headlights the other way round, traffic at a junction with a car that turns left.

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_lamps_%d.json" % OS.get_process_id()
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(4.0).timeout
	var g := current_scene
	g.city.director.gap = 1e9
	root.get_node("PrayerClock").running = false
	root.get_node("PrayerClock").hour = float(OS.get_environment("HOUR")) if OS.has_environment("HOUR") else 10.0
	var used := 0
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		if n.material_override is ShaderMaterial and n.material_override.shader and n.material_override.shader.resource_path.ends_with("vehicle.gdshader"):
			used += 1
	print("PARTS with the paint of vehicles: ", used)
	var cam := Camera3D.new()
	cam.fov = 40
	root.add_child(cam)
	var kinds := OS.get_environment("KINDS").split(",")
	var out := Image.create(640 * 3, 360 * kinds.size(), false, Image.FORMAT_RGB8)
	g.get_node("UI").visible = false
	for o: Dictionary in g.world.traffic.cars.duplicate():
		g.world.traffic.remove_car(o)
	for i in kinds.size():
		var c: CharacterBody3D = g.rides.new_car(g.city.garage.new_state(kinds[i], "4f7a8c"))
		c.global_position = Vector3(1.75, 0.02, 60)
		c.rotation.y = PI
		g.rides.car = c
		g.rides._drive()
		await create_timer(1.0).timeout
		for k in 3:
			c.blink = [1, -1, 0][k]
			c.hazard = k == 2
			c._begin_flash()
			c.brakes = k == 1
			if k == 2:
				c.switch_lights()
			c.set_physics_process(false)
			c.lit = true
			c.show_lamps()
			var far: float = float(c.spec["half"])
			cam.global_position = c.to_global([Vector3(1.6 + far * 0.4, 1.3, far + 2.8), Vector3(-1.4 - far * 0.4, 1.4, -far - 2.8), Vector3(0.0, 2.6, -far - 5.0)][k])
			cam.look_at(c.to_global(Vector3(0, 0.8, [0.0, 0.0, 6.0][k])))
			cam.make_current()
			for f in 30:
				await process_frame
			await RenderingServer.frame_post_draw
			var im := root.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			im.resize(640, 360)
			out.blit_rect(im, Rect2i(0, 0, 640, 360), Vector2i(640 * k, 360 * i))
		g.rides.let_go()
		g.rides.fleet.erase(c)
		g.rides.car = g.rides.fleet[0]
		c.queue_free()
		await process_frame
	out.save_png(OS.get_environment("OUT"))
	quit()
