extends SceneTree
## Breaks a shop window, a bus shelter and the windows of the car, and takes pictures.
## godot --path godot_project --resolution 1280x720 --fixed-fps 30 -s tests/glass.gd    Env: SHOT_DIR

func snap(id: String) -> void:
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png("%s/glass_%s.png" % [OS.get_environment("SHOT_DIR"), id])

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_glass_shots.json"
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(3.0).timeout
	var g := current_scene
	g.city.director.gap = 1e9
	root.get_node("PrayerClock").hour = 10.0
	var b: Node = g.city.breakage
	var eye := Camera3D.new()
	g.add_child(eye)
	eye.make_current()
	for s: Array in [["shop", Vector3(9.9, 1.6, 7.5)], ["venue", Vector3(75, 1.6, 24)], ["shelter", Vector3(4, 1.2, 40)]]:
		var best := -1
		for i in g.world.frails.size():
			var f: Dictionary = g.world.frails[i]
			if f["kind"] == "pane" and f["size"].x > 1.5 and (s[0] == "shelter") == (f["owner"] == "") and (best < 0 or f["node"].global_position.distance_to(s[1]) < g.world.frails[best]["node"].global_position.distance_to(s[1])):
				best = i
		var pane: Dictionary = g.world.frails[best]
		var at: Transform3D = pane["node"].global_transform
		var out := at.basis.z if s[0] != "shop" else -at.basis.z
		g.player.global_position = at.origin * Vector3(1, 0, 1) + out * 6.0 + at.basis.x * 4.0
		eye.global_position = at.origin + out * 3.2 + at.basis.x * 1.5 + Vector3(0, 0.3, 0)
		eye.look_at(at.origin + Vector3(0, -0.3, 0))
		await create_timer(0.6).timeout
		await snap(s[0] + "_0")
		b.hurt[best] = {"broken": false, "taken": 0.0, "at": b.time, "pieces": [], "stand": null}
		b._break(best, pane, b.hurt[best], -out, 5.0, at.origin)
		await create_timer(0.12).timeout
		await snap(s[0] + "_1")
		await create_timer(2.0).timeout
		await snap(s[0] + "_2")
	g.rides._drive()
	var car: CharacterBody3D = g.rides.car
	car.global_position = Vector3(1.75, 0.02, 60)
	car.rotation.y = 0.0
	car.reset_physics_interpolation()
	eye.global_position = car.global_position + Vector3(3.2, 1.8, 4.2)
	eye.look_at(car.global_position + Vector3(0, 0.9, 0))
	await create_timer(0.8).timeout
	await snap("car_0")
	car.take(13.0, Vector3(0, 0.6, 2.0))
	await create_timer(0.1).timeout
	await snap("car_1")
	await create_timer(1.5).timeout
	await snap("car_2")
	quit()
