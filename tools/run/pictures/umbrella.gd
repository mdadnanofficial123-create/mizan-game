extends SceneTree
## The umbrella from the side and from the front: hanging, being opened, over the head, walking, running, shut again, struck with.
## <godot> --path godot_project --resolution 1280x720 -s ../tools/run/pictures/umbrella.gd      Env: OUT folder, WHO man/woman/boy, NPC=1 a passer-by
var g: Node
var cam: Camera3D
var who: Node3D
var side := false
var out := OS.get_environment("OUT")
var n := 0

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	var kind := OS.get_environment("WHO") if OS.has_environment("WHO") else "man"
	gs.save_path = "user://test_umbrella_%d.json" % OS.get_process_id()
	gs.new_life({"gender": kind})
	gs.start_exploring(kind)
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(3.0).timeout
	g = current_scene
	g.city.director.gap = 1e9
	g.get_node("UI").visible = false
	root.get_node("PrayerClock").running = false
	root.get_node("PrayerClock").hour = 10.5
	for one: Node3D in g.crowd.strangers:
		one.visible = false
	cam = Camera3D.new()
	g.add_child(cam)
	cam.fov = 34
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam.current = true
	var p: Node3D = g.player
	who = p
	process_frame.connect(_aim)
	g.city.bag.add("umbrella")
	for v in 2:
		side = v == 0
		p.global_position = Vector3(-60, 0.1, 74)
		p.velocity = Vector3.ZERO
		p.yaw = PI
		p.model.rotation.y = 0.0
		await create_timer(0.6).timeout
		g.city.arms.take_up("umbrella")
		await create_timer(0.7).timeout
		await _shot("hangs")
		Input.action_press("move_forward")
		await create_timer(0.8).timeout
		await _shot("walks shut")
		Input.action_release("move_forward")
		p.global_position = Vector3(-60, 0.1, 74)
		await create_timer(0.7).timeout
		g.city.arms.handle()
		for k in 6:
			await create_timer(0.15).timeout
			await _shot("opening %.2f" % p.brolly.go)
		await create_timer(0.5).timeout
		await _shot("open")
		for pace: String in ["move_forward", "run"]:
			Input.action_press(pace)
			for k in 3:
				await create_timer(0.7 if k == 0 else 0.2).timeout
				await _shot("walks" if pace == "move_forward" else "runs")
		Input.action_release("move_forward")
		Input.action_release("run")
		await create_timer(0.8).timeout
		g.city.arms.handle()
		for k in 3:
			await create_timer(0.22).timeout
			await _shot("closing %.2f" % p.brolly.go)
		g.city.arms.put_away()
		await create_timer(0.9).timeout
	print("SHOTS ", n)
	quit()

func _aim() -> void:
	var at := who.global_position + Vector3(0, 1.15, 0)
	cam.look_at_from_position(at + (Vector3(5.2, 0.1, 0.0) if side else Vector3(-0.8, 0.1, 5.2)), at)

func _shot(what: String) -> void:
	await RenderingServer.frame_post_draw
	var i := root.get_texture().get_image()
	var w := i.get_width()
	var h := i.get_height()
	i.crop(w, h)
	i = i.get_region(Rect2i(w / 2 - h * 3 / 8, 0, h * 3 / 4, h))
	i.resize(300, 400, Image.INTERPOLATE_LANCZOS)
	i.save_png("%s/%02d %s.png" % [out, n, what])
	n += 1
