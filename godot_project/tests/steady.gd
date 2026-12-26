extends SceneTree
## How steady vehicles look: moves each one at 144 frames per second and measures how much it jumps in front of the camera.
## godot --headless --fixed-fps 144 --path godot_project -s tests/steady.gd

var g: Node

func measure(label: String, n: Node3D, frames: int, act: Callable) -> void:
	var was := []
	var worst := 0.0
	var sum := 0.0
	var turn := 0.0
	var cam := root.get_camera_3d()
	var rot := []
	for i in frames:
		act.call(i)
		await process_frame
		var c := cam.get_global_transform_interpolated()
		var q := c.affine_inverse() * n.get_global_transform_interpolated()
		was.append(q.origin)
		if OS.has_environment("RAW") and i > 100 and i < 112:
			print(label, " plane ", n.get_global_transform_interpolated().origin.snapped(Vector3.ONE * 0.01), " player ", g.player.get_global_transform_interpolated().origin.snapped(Vector3.ONE * 0.01), " cam ", c.origin.snapped(Vector3.ONE * 0.01), " raw ", n.global_position.snapped(Vector3.ONE * 0.01))
		rot.append(c.basis.z)
		if was.size() > 3 and i > 30:
			var a: Vector3 = was[-1] - was[-2]
			var b: Vector3 = was[-2] - was[-3]
			var jump := (a - b).length()
			sum += jump
			worst = maxf(worst, jump)
			turn = maxf(turn, ((rot[-1] - rot[-2]) - (rot[-2] - rot[-3])).length())
	print("STEADY %-22s mean jump %.4f m   worst %.4f m   view turn jump %.5f   arm %.2f" % [label, sum / frames, worst, turn, g.player.spring_arm.get_hit_length()])

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_steady.json"
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(3.0).timeout
	g = current_scene
	g.city.director.gap = 1e9
	var w: Node = g.city.pilot
	for kind: String in ["small", "jet", "heli"]:
		for c: Dictionary in w.crafts:
			if c["kind"] != kind:
				continue
			w.take_off(c)
			Input.action_press("move_forward")
			await measure(kind + " on the ground", c["node"], 400, func(_i: int) -> void: pass)
			Input.action_release("move_forward")
			c["node"].position = Vector3(-100, 120, 100)
			c["node"].reset_physics_interpolation()
			c["aloft"] = true
			c["speed"] = 45.0
			if kind == "heli":
				Input.action_press("move_forward")
			c["spin"] = 1.0
			await create_timer(1.0).timeout
			await measure(kind + " level", c["node"], 500, func(_i: int) -> void: pass)
			Input.action_press("move_right")
			await measure(kind + " in a turn", c["node"], 500, func(_i: int) -> void: pass)
			Input.action_release("move_right")
			Input.action_release("move_forward")
			w.let_go()
			g.player.set_frozen(false)
			c["node"].visible = false
			c["aloft"] = false
			break
	quit()
