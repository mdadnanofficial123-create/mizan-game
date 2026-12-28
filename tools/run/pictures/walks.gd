extends SceneTree
## A walk with real keys, seen from the side: standing, setting off, walking, stopping; row 2 with an open umbrella, running. Prints what
## the camera of the player does meanwhile: how far away it is, how far it was lifted over the head.
var g: Node
var cam: Camera3D
var out: Image
var log_ := []

func key(id: String, on: bool) -> void:
	if on:
		Input.action_press(id)
	else:
		Input.action_release(id)

func shoot(col: int, row: int) -> void:
	var p: Node3D = g.player
	var mid: Vector3 = p.model.global_position + Vector3(0, 0.95, 0)
	var side: Vector3 = p.model.global_basis.orthonormalized().x
	cam.global_position = mid + side * 3.4
	cam.look_at(mid)
	await process_frame
	await process_frame
	var im := root.get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	var w := im.get_height() * 240 / 440
	im = im.get_region(Rect2i((im.get_width() - w) / 2, 0, w, im.get_height()))
	im.resize(240, 440, Image.INTERPOLATE_LANCZOS)
	out.blit_rect(im, Rect2i(0, 0, 240, 440), Vector2i(col * 240, row * 440))

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_walks_%d.json" % OS.get_process_id()
	gs.new_life({"gender": "man"})
	gs.start_exploring("man")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(4.0).timeout
	g = current_scene
	g.city.director.gap = 1e9
	g.hud.visible = false
	root.get_node("PrayerClock").running = false
	root.get_node("PrayerClock").hour = 10.5
	cam = Camera3D.new()
	g.add_child(cam)
	cam.fov = 38
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	out = Image.create(9 * 240, 2 * 440, false, Image.FORMAT_RGB8)
	var p: Node3D = g.player
	p.global_position = Vector3(58, 0.1, 22)
	await create_timer(1.5).timeout
	cam.current = true
	for row in 2:
		if row == 1:
			g.city.arms.chosen["umbrella"] = true
			p.shelter(true)
			await create_timer(0.8).timeout
			key("run", true)
		await shoot(0, row)
		key("move_forward", true)
		for i in 6:
			await create_timer(0.16 if i < 4 else 0.45).timeout
			await shoot(i + 1, row)
			print("WALK %d.%d clip=%s x%.2f speed=%.2f" % [row, i, p.anim.current_animation, p.anim.speed_scale, Vector2(p.velocity.x, p.velocity.z).length()])
		key("move_forward", false)
		key("run", false)
		await create_timer(0.25).timeout
		await shoot(7, row)
		await create_timer(0.8).timeout
		await shoot(8, row)
	out.save_png(OS.get_environment("OUT"))
	# The camera, along streets, from three usual heights of view.
	var starts := [Vector3(58, 0.1, 22), Vector3(20, 0.1, 22), Vector3(0, 0.1, 12)]
	for s: Vector3 in starts:
		for pitch: float in [-0.3, 0.0, 0.26]:
			p.global_position = s
			p.pitch = pitch
			await create_timer(0.8).timeout
			key("move_forward", true)
			var lifted := 0
			var near := 0
			var most := 0.0
			var n := 0
			for i in 240:
				await physics_frame
				p.yaw += 0.012 * sin(i * 0.03)
				n += 1
				var b: Node = p.spring_arm
				lifted += int(b.raised > 0.05)
				near += int(b.shown < b.spring_length - 0.3)
				most = maxf(most, b.raised)
			key("move_forward", false)
			print("CAM from %s pitch %.2f: pulled in %d%%, lifted %d%%, most %.2f" % [s, pitch, near * 100 / n, lifted * 100 / n, most])
	print("PIC done")
	quit()
