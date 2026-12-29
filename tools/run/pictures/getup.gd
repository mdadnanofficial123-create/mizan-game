extends SceneTree
## Numbers of falling and getting up, without a window: the longest way the hips and the feet go from one picture to the next.
func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_getup_%d.json" % OS.get_process_id()
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(2.0).timeout
	var g := current_scene
	g.city.director.gap = 1e9
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	cs.shape.size = Vector3(40, 1, 40)
	body.add_child(cs)
	body.position = Vector3(0, 59.5, 0)
	g.add_child(body)
	var p: Node3D = g.player
	var some: Node3D = g.crowd.strangers.filter(func(n: Node3D) -> bool: return n.visible)[0]
	some.process_mode = Node.PROCESS_MODE_ALWAYS
	for who: Node3D in [p, some]:
		for push: Vector3 in [Vector3(0, 2, 5), Vector3(0, 2, -5), Vector3(4, 2, 0)]:
			who.global_position = Vector3(0, 60.05, 0)
			if who == p:
				p.velocity = Vector3.ZERO
			else:
				p.global_position = Vector3(3, 60.05, 0)
				some.busy = true
			await create_timer(0.8).timeout
			var sk: Skeleton3D = who.model.get_meta("skeleton")
			var t: Node = load("res://scripts/world/tumble.gd").fling(who, push, 1.0)
			if who == p:  # As fight.gd does it.
				p.down = true
				p.set_frozen(true)
			var done := [false]
			t.up.connect(func() -> void: done[0] = true)
			# The finished pose, with the loose body and everything put right, is there only while the skeleton tells of it.
			var real := {}
			var read := func() -> void:
				for b: String in ["hips", "head", "foot.L", "hand.R"]:
					real[b] = sk.get_global_transform_interpolated() * sk.get_bone_global_pose(sk.find_bone(b)).origin
			sk.skeleton_updated.connect(read)
			var was := {}
			var root_was: Vector3 = who.global_position
			var top := {"hips": [0.0, 0.0], "head": [0.0, 0.0], "foot.L": [0.0, 0.0], "hand.R": [0.0, 0.0], "root": [0.0, 0.0]}
			var rose := -1.0
			var begun := Vector3.ZERO
			var clip := ""
			var time := 0.0
			var after := 0
			while after < 40 and time < 14.0:
				await process_frame
				time += 1.0 / 60.0
				after += int(done[0])
				if is_instance_valid(t) and t.rising >= 0.0 and rose < 0.0:
					rose = time
					clip = who.model.get_node("AnimationPlayer").current_animation
				for b: String in ["hips", "head", "foot.L", "hand.R"]:
					if not real.has(b):
						continue
					var at: Vector3 = real[b]
					if b == "hips" and rose == time:
						begun = at
					if rose >= 0.0 and was.has(b) and at.distance_to(was[b]) > top[b][0]:
						top[b] = [at.distance_to(was[b]), time - rose]
					was[b] = at
				if rose >= 0.0 and who.global_position.distance_to(root_was) > top["root"][0]:
					top["root"] = [who.global_position.distance_to(root_was), time - rose]
				root_was = who.global_position
			sk.skeleton_updated.disconnect(read)
			if who == p:
				p.down = false
				p.set_frozen(false)
			var line := ""
			for b: String in top:
				line += "%s %.0f cm at %.2f s   " % [b, top[b][0] * 100, top[b][1]]
			print("UP %s push %s %s: most in one picture: %s| hips went %.2f m in all" % ["player" if who == p else "stranger", push, clip, line, (was["hips"] - begun).slide(Vector3.UP).length()])
	quit()
