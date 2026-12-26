extends SceneTree
## Pictures of every vehicle on a street of the game, by day and at night, and of one after crashes.
## godot --path godot_project --resolution 1280x720 -s tests/cars.gd    Env: SHOT_DIR, ONLY

const Car := preload("res://scripts/world/car.gd")

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_cars.json"
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(3.0).timeout
	var g := current_scene
	g.city.director.gap = 1e9
	g.hud.visible = false
	g.player.model.visible = false
	g.player.global_position = Vector3(-8, 0.1, 9)
	var clock := root.get_node("PrayerClock")
	var cam := Camera3D.new()
	g.add_child(cam)
	cam.fov = 45
	var kinds := ["car", "sport", "pickup", "van", "bus", "truck", "tuktuk", "motorbike", "scooter", "quad", "bicycle"]
	var paints := ["33506e", "c23b2e", "6f7a5c", "e9e6de", "2f7d6b", "33506e", "c98a2e", "23272c", "7fa8a0", "7a2f34", "2f5f8c"]
	var made := Node3D.new()
	g.add_child(made)
	var at := Vector3(0, 0.02, 14)
	var shot := func(id: String, k: float) -> void:
		cam.make_current()
		cam.global_position = at + (Vector3(3.0 * k, 1.35 * k, 4.6 * k) if k < 1.6 else Vector3(3.6, 2.2, 11.0))
		cam.look_at(at + Vector3(0, 0.62 * k, 0))
		await create_timer(0.35).timeout
		cam.make_current()
		await process_frame
		await process_frame
		root.get_texture().get_image().save_png("%s/car_%s.png" % [OS.get_environment("SHOT_DIR"), id])
	for i in kinds.size():
		if OS.has_environment("ONLY") and not kinds[i] in OS.get_environment("ONLY").split(","):
			continue
		var c := Car.build(kinds[i], Color(paints[i]), true)
		made.add_child(c)
		c.position = at
		var k: float = maxf(0.42, Car.parts(kinds[i])["body"][0].get_aabb().size.z / 4.4)
		clock.hour = 9.5
		await shot.call(kinds[i], k)
		if kinds[i] in ["car", "bus"]:
			clock.hour = 21.0
			await create_timer(0.5).timeout
			await shot.call(kinds[i] + "_night", k)
		c.free()
	# The car of the player, before and after three blows.
	clock.hour = 9.5
	var mine: CharacterBody3D = g.rides.car
	mine.global_position = at
	mine.rotation = Vector3.ZERO
	for p: Vector3 in [Vector3(0.5, 0.6, 2.1), Vector3(0.85, 0.7, 0.4), Vector3(-0.4, 0.7, 2.0)]:
		var t := Time.get_ticks_usec()
		g.city.wreck.crumple(mine, p, 0.26)
		print("CRUMPLE ", (Time.get_ticks_usec() - t) / 1000.0, " ms")
	await shot.call("crash", 1.0)
	quit()
