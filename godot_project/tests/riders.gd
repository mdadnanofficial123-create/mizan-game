extends SceneTree
## Pictures of the player on everything that is ridden in the open. Env: SHOT_DIR
## godot --path godot_project --resolution 1280x720 -s tests/riders.gd

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_riders.json"
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(3.0).timeout
	var g := current_scene
	g.city.director.gap = 1e9
	g.hud.visible = false
	root.get_node("PrayerClock").hour = 9.5
	var cam := Camera3D.new()
	g.add_child(cam)
	cam.fov = 40
	var car: CharacterBody3D = g.rides.car
	for kind: String in ["bicycle", "motorbike", "scooter", "quad"]:
		if kind == "bicycle":
			g.rides.bike.global_position = Vector3(0, 0.05, 14)
			g.rides.bike.rotation = Vector3.ZERO
			g.rides.bike_spot.global_position = Vector3(0, 0.1, 14)
			g.player.global_position = Vector3(0.6, 0.1, 14)
			await g.rides.ride_bike()
		else:
			for id: String in g.city.garage.kinds:
				if g.city.garage.kinds[id]["model"] == kind:
					car.spec = g.city.garage.kinds[id]
			car.dress(Color("7fa8a0"))
			car.global_position = Vector3(0, 0.02, 14)
			car.rotation = Vector3.ZERO
			g.rides._drive()
		await create_timer(0.8).timeout
		var at: Vector3 = g.player.global_position if kind == "bicycle" else car.global_position
		var turn: float = g.player.model.global_rotation.y
		for i in 2:
			cam.global_position = at + (Vector3(2.4, 1.3, 2.6) if i == 0 else Vector3(3.6, 0.9, -0.1)).rotated(Vector3.UP, turn)
			cam.look_at(at + Vector3(0, 0.8, 0))
			cam.make_current()
			await process_frame
			await process_frame
			root.get_texture().get_image().save_png("%s/rider_%s_%d.png" % [OS.get_environment("SHOT_DIR"), kind, i])
		if kind == "bicycle":
			g.rides.leave_bike()
		else:
			car.driving = false
			g.rides.mode = ""
			g.player.set_frozen(false)
			g.player.anim.stop()
	quit()
