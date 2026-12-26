extends SceneTree
## Pictures of things that fall into the river, a swimmer and a boat with its wake.
## godot --path godot_project --resolution 1280x720 --fixed-fps 30 -s tests/water.gd    Env: SHOT_DIR

func snap(id: String) -> void:
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png("%s/water_%s.png" % [OS.get_environment("SHOT_DIR"), id])

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_water_shots.json"
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(3.0).timeout
	var g := current_scene
	g.city.director.gap = 1e9
	root.get_node("PrayerClock").hour = 10.0
	var p: CharacterBody3D = g.player
	var eye := Camera3D.new()
	g.add_child(eye)
	eye.make_current()
	var x := -46.0
	p.global_position = Vector3(-40, 0.1, 97)
	for id: String in ["the crate", "the ball", "the barrel"]:
		var b: RigidBody3D = g.world.loose.filter(func(o: RigidBody3D) -> bool: return g.city.lift.name_of(o) == id)[0]
		b.global_transform = Transform3D(Basis.IDENTITY, Vector3(x, 1.4, 108))
		b.linear_velocity = Vector3.ZERO
		b.sleeping = false
		x += 1.8
	eye.global_position = Vector3(-44, 1.2, 102.5)
	eye.look_at(Vector3(-44, -0.6, 108))
	await create_timer(0.78).timeout
	await snap("splash")
	await create_timer(4.0).timeout
	await snap("float")
	p.global_position = Vector3(-44, -1.6, 112)
	p.yaw = PI / 2.0
	Input.action_press("move_forward")
	await create_timer(3.0).timeout
	eye.global_position = p.global_position + Vector3(2.0, 3.0, -4.5)
	eye.look_at(p.global_position + Vector3(0, 0.8, 0))
	await snap("swim")
	Input.action_release("move_forward")
	var boats: Node = g.city.boats
	boats._board(boats.boats[0])
	await create_timer(0.3).timeout
	var n: CharacterBody3D = boats.boats[0]["node"]
	n.global_position = Vector3(-60, n.global_position.y, 122)
	n.rotation.y = PI / 2.0
	Input.action_press("move_forward")
	await create_timer(5.0).timeout
	eye.global_position = n.global_position + Vector3(-9.0, 3.2, -5.0)
	eye.look_at(n.global_position + Vector3(-1, 0, 0))
	await snap("boat")
	quit()
