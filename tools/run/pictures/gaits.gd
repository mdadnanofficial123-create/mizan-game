extends SceneTree
## Film of one body that walks, jogs and runs at set speeds, once from the side and once from the front. For comparing recordings:
## MOTION_DIR takes the clips from elsewhere. Env: PACES "1.5,3.2,5.6", WHO man or woman, BODY elder or child. VIEW 0 side or 1 front only.
var g: Node
var cam: Camera3D
var view := 0

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	var who := OS.get_environment("WHO") if OS.has_environment("WHO") else "man"
	gs.save_path = "user://test_gaits_%d.json" % OS.get_process_id()
	gs.new_life({"gender": who})
	gs.start_exploring(who)
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(3.0).timeout
	g = current_scene
	g.city.director.gap = 1e9
	g.get_node("UI").visible = false
	root.get_node("PrayerClock").running = false
	root.get_node("PrayerClock").hour = 10.5
	for n: Node3D in g.crowd.strangers:
		n.process_mode = Node.PROCESS_MODE_DISABLED
		n.visible = false
	cam = Camera3D.new()
	g.add_child(cam)
	cam.fov = 34
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var p: Node3D = g.player
	p.yaw = PI
	if OS.has_environment("BODY"):  # Somebody else from the street: elder, child.
		p.model.queue_free()
		p._use_model(load("res://scripts/world/character_look.gd").person(OS.get_environment("BODY"), {"female": who == "girl"}), PI)
	cam.current = true
	_track()
	print("FILM begins %d" % Engine.get_process_frames())
	for v in 2:
		if OS.has_environment("VIEW") and OS.get_environment("VIEW") != str(v):
			continue
		view = v
		var k := 0
		for pace: String in OS.get_environment("PACES").split(","):
			p.global_position = Vector3(0, 60.05, -18)
			p.velocity = Vector3.ZERO
			p.yaw = PI
			p.model.rotation.y = 0.0
			p.walk_speed = float(pace)
			if OS.has_environment("CROUCH"):
				Input.action_press("crouch")
			await create_timer(0.9).timeout
			Input.action_press("move_forward")
			var left: float = [5.0, 3.0, 3.0][k]
			print("PART view %d pace %s frame %d" % [v, pace, Engine.get_process_frames()])
			while left > 0.0:
				await process_frame
				left -= 1.0 / 60.0
				p.yaw = PI  # The real mouse moves over the window too.
				_aim()
				if absf(left - 1.0) < 0.009 and OS.has_environment("JUMP"):
					print("JUMP frame %d" % Engine.get_process_frames())
					Input.action_press("jump")
					Input.action_release.call_deferred("jump")
				if absf(left - 1.0) < 0.009:
					print("AT pace %s: %s x%.2f, %.2f m/s, z %.1f" % [pace, p.anim.current_animation, p.anim.speed_scale, Vector2(p.velocity.x, p.velocity.z).length(), p.global_position.z])
			Input.action_release("move_forward")
			print("STOP frame %d" % Engine.get_process_frames())
			for n in 60:
				await process_frame
				p.yaw = PI
				_aim()
			k += 1
	print("FILM ends %d" % Engine.get_process_frames())
	quit()

## A track in the air with a line at every metre: a foot that slides shows at once.
func _track() -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(12, 1, 60)
	cs.shape = box
	body.add_child(cs)
	body.position = Vector3(0, 59.5, 0)
	g.add_child(body)
	var add := func(size: Vector3, at: Vector3, c: Color) -> void:
		var mi := MeshInstance3D.new()
		var m := BoxMesh.new()
		m.size = size
		mi.mesh = m
		var look := StandardMaterial3D.new()
		look.albedo_color = c
		look.roughness = 0.9
		mi.material_override = look
		mi.position = at
		g.add_child(mi)
	add.call(Vector3(12, 1, 60), Vector3(0, 59.5, 0), Color("9b958a"))
	add.call(Vector3(0.2, 5, 60), Vector3(-5.5, 62.0, 0), Color("c9c2b4"))
	for i in 60:
		add.call(Vector3(12, 0.01, 0.03), Vector3(0, 60.0, -30 + i), Color("5f5a52"))

func _aim() -> void:
	var p: Node3D = g.player
	var at: Vector3 = p.get_global_transform_interpolated().origin + Vector3(0, 0.95, 0)
	cam.global_position = at + (Vector3(3.7, 0.1, 0) if view == 0 else Vector3(1.7, 0.3, 3.3) * signf(cos(p.yaw + PI)))
	cam.look_at(at)
