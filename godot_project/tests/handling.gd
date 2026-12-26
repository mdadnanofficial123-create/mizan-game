extends SceneTree
## Pictures of a vehicle at work: braking, in a bend, on a field, on a wet road, after a blow.
## godot --path godot_project --resolution 1280x720 --fixed-fps 30 -s tests/handling.gd    Env: SHOT_DIR

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_handling_shots.json"
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(3.0).timeout
	var g := current_scene
	g.city.director.gap = 1e9
	root.get_node("PrayerClock").hour = 10.0
	g.hud.visible = false
	for c: Dictionary in g.world.traffic.cars.duplicate():
		g.world.traffic.remove_car(c)
	g.rides._drive()
	var car: CharacterBody3D = g.rides.car
	var eye := Camera3D.new()
	eye.fov = 45.0
	g.add_child(eye)
	eye.make_current()
	# Name, place, way (degrees), speed, keys, seconds, wet.
	for s: Array in [["brake", Vector3(1.75, 0.02, 80), 180.0, 14.0, [KEY_S], 0.45, 0.0], ["bend", Vector3(1.75, 0.02, 80), 180.0, 11.0, [KEY_A], 0.4, 0.0], ["field", Vector3(150, 0.02, 232), 0.0, 10.0, [KEY_W], 0.9, 0.0],
		["wet", Vector3(1.75, 0.02, 80), 180.0, 14.0, [KEY_W], 1.0, 0.6], ["hill", Vector3(0, 6, 262), 0.0, 6.0, [KEY_W], 0.8, 0.0], ["slope", Vector3(-24, 6, 276), 0.0, 6.0, [KEY_W], 0.7, 0.0]]:
		car.global_position = s[1]
		if s[1].z > 230.0:
			car.global_position.y = g.world.Outskirts.height(s[1].x, s[1].z) + 0.1
		car.rotation.y = deg_to_rad(s[2])
		car.slip = 0.0
		car.speed = 0.0
		car.reset_physics_interpolation()
		await create_timer(0.4).timeout
		car.speed = s[3]
		var keys := func(down: bool) -> void:
			for k: int in s[4]:
				var e := InputEventKey.new()
				e.physical_keycode = k as Key
				e.keycode = k as Key
				e.pressed = down
				Input.parse_input_event(e)
		keys.call(true)
		for i in int(s[5] * 60.0):
			await physics_frame
			g.nature.wet = s[6]
			var at := car.global_position
			eye.global_position = at + car.basis.x * 5.6 - car.basis.z * 1.8 + Vector3(0, 0.9, 0)
			eye.look_at(at + Vector3(0, 0.6, 0) - car.basis.z * 0.6)
		await process_frame
		await process_frame
		root.get_texture().get_image().save_png("%s/handling_%s.png" % [OS.get_environment("SHOT_DIR"), s[0]])
		keys.call(false)
	quit()
