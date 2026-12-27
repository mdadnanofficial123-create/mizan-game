extends SceneTree
## Pictures of the things that stand outside, of a tower of crates and of dragging a heavy one.
## godot --path godot_project --resolution 1280x720 --fixed-fps 30 -s tests/heft.gd    Env: SHOT_DIR

func snap(id: String) -> void:
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png("%s/heft_%s.png" % [OS.get_environment("SHOT_DIR"), id])

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_heft_shots.json"
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(3.0).timeout
	var g := current_scene
	g.city.director.gap = 1e9
	root.get_node("PrayerClock").hour = 10.0
	var l: Node = g.city.lift
	var p: CharacterBody3D = g.player
	var eye := Camera3D.new()
	g.add_child(eye)
	eye.make_current()
	var named := func(id: String) -> Array: return g.world.loose.filter(func(b: RigidBody3D) -> bool: return l.name_of(b) == id)
	for id: String in ["the tyre", "the barrel", "the big crate"]:
		var b: RigidBody3D = named.call(id)[0]
		var out := Vector3.ZERO  # The street side: where one can see it from.
		for turn in 8:
			var way := Vector3.BACK.rotated(Vector3.UP, turn * PI / 4.0)
			if g.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(b.global_position + Vector3(0, 1, 0), b.global_position + Vector3(0, 1.4, 0) + way * 6.0)).is_empty():
				out = way
				break
		p.global_position = b.global_position + out * 9.0
		eye.global_position = b.global_position + out * 4.0 + Vector3(0, 1.5, 0)
		eye.look_at(b.global_position)
		await create_timer(0.7).timeout
		await snap(id.replace(" ", "_"))
	var lawn := Vector3(-60, 0.02, 57)
	var crates: Array = named.call("the crate")
	for k in 3:
		crates[k].global_transform = Transform3D(Basis.IDENTITY, lawn + Vector3(-1.6, 0.35 + k * 0.6, -1.0))
		crates[k].sleeping = false
	var box: RigidBody3D = named.call("the big crate")[0]
	box.global_transform = Transform3D(Basis.IDENTITY, lawn + Vector3(0, 0.5, 0))
	box.sleeping = false
	p.global_position = lawn + Vector3(0, 0.1, 1.0)
	p.yaw = 0.0
	eye.global_position = lawn + Vector3(4.2, 1.6, 1.4)
	eye.look_at(lawn + Vector3(0, 0.7, 0.5))
	await create_timer(0.8).timeout
	g.city.heft.take(box)
	Input.action_press("move_forward")
	await create_timer(0.9).timeout
	await snap("push")
	Input.action_release("move_forward")
	Input.action_press("move_back")
	await create_timer(1.0).timeout
	await snap("pull")
	quit()
