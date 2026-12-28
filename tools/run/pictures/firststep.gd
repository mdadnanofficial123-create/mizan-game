extends SceneTree
## Numbers of a start from a stand, without a window: how far the hips are ahead of the middle of both feet, how far the trunk tips,
## and how far the feet are held back by the ground (alive.gd). PACES like gaits.gd. LINES=1 prints every third picture.
func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_first_%d.json" % OS.get_process_id()
	gs.new_life({"gender": "man"})
	gs.start_exploring("man")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(1.5).timeout
	var g := current_scene
	g.city.director.gap = 1e9
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	cs.shape.size = Vector3(12, 1, 60)
	body.add_child(cs)
	body.position = Vector3(0, 59.5, 0)
	g.add_child(body)
	var p: Node3D = g.player
	for pace: String in OS.get_environment("PACES").split(","):
		p.global_position = Vector3(0, 60.05, -18)
		p.velocity = Vector3.ZERO
		p.yaw = PI
		p.model.rotation.y = 0.0
		p.walk_speed = float(pace)
		await create_timer(1.2).timeout
		Input.action_press("move_forward")
		var a: Node = p.alive
		var most := 0.0
		var tip := 0.0
		for n in 75:
			await process_frame
			p.yaw = PI
			var sk: Skeleton3D = a.sk
			var at := func(b: String) -> Vector3: return sk.get_bone_global_pose(sk.find_bone(b)).origin
			var hips: Vector3 = (at.call("thigh.L") + at.call("thigh.R")) / 2.0
			var feet: Vector3 = (at.call("foot.L") + at.call("foot.R")) / 2.0
			var neck: Vector3 = at.call("neck")
			var ahead := hips.z - feet.z
			var near := hips.z - maxf(at.call("foot.L").z, at.call("foot.R").z)
			most = maxf(most, near)
			tip = maxf(tip, rad_to_deg(atan2(neck.z - hips.z, neck.y - hips.y)))
			if OS.has_environment("LINES") and n % 3 == 0:
				print("P %s t %.2f v %.2f %-6s at %.2f x%.2f | hips ahead of feet %.0f cm, of the front foot %.0f, hips high %.0f | trunk %.0f deg | feet off L %.0f R %.0f cm" % [pace, n / 60.0, p.velocity.length(), p.anim.current_animation, p.anim.current_animation_position, p.anim.speed_scale, ahead * 100, near * 100, hips.y * 100, rad_to_deg(atan2(neck.z - hips.z, neck.y - hips.y)), a._foot[".L"].get("off", Vector3.ZERO).z * 100, a._foot[".R"].get("off", Vector3.ZERO).z * 100])
		print("SUM pace %s: hips at most %.0f cm ahead of the front foot, trunk at most %.0f degrees" % [pace, most * 100, tip])
		Input.action_release("move_forward")
		await create_timer(0.6).timeout
	quit()
