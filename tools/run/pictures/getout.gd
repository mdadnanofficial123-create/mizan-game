extends SceneTree
## Out of a car, eight pictures a row: at leisure, off at a run, the jump from a rolling car. OUT=<file.png>.
const W := 300
const H := 340
var g: Node
var out: Image
var cam: Camera3D

func wait(s: float) -> void:
	await create_timer(s).timeout

func key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)

func snap(x: int, y: int, at: Vector3, eye: Vector3) -> void:
	cam.global_position = at + eye
	cam.look_at(at + Vector3(0, 0.8, 0))
	cam.make_current()
	await process_frame
	await process_frame
	var im := root.get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	im = im.get_region(Rect2i(im.get_width() / 2 - im.get_height() * W / H / 2, 0, im.get_height() * W / H, im.get_height()))
	im.resize(W, H, Image.INTERPOLATE_LANCZOS)
	out.blit_rect(im, Rect2i(0, 0, W, H), Vector2i(x * W, y * H))

func _initialize() -> void:
	await process_frame
	out = Image.create(8 * W, 4 * H, false, Image.FORMAT_RGB8)
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_getout_%d.json" % OS.get_process_id()
	gs.new_life({"gender": "man"})
	gs.start_exploring("man")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await wait(4.0)
	g = current_scene
	g.city.director.gap = 1e9
	g.get_node("UI").visible = false
	root.get_node("PrayerClock").running = false
	root.get_node("PrayerClock").hour = 10.5
	cam = Camera3D.new()
	cam.fov = 38
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	g.add_child(cam)
	for x: Dictionary in g.world.traffic.cars.duplicate():
		g.world.traffic.remove_car(x)
	var p: CharacterBody3D = g.player
	var c: CharacterBody3D = g.rides.car
	for row in 4:
		c.global_position = Vector3(1.75, 0.02, 34)
		c.rotation.y = PI
		c.speed = 0.0
		p.global_position = c.global_position + Vector3(-2.2, 0.1, 0)
		await wait(0.4)
		g.rides._drive()
		await wait(1.0)
		var step := 0.5
		if row >= 2:
			c.speed = 8.0 if row == 2 else 4.0
			c.velocity = c.basis.z * c.speed
			await physics_frame
			g.rides.jump_out()
			step = 0.16
		else:
			g.rides.get_out()
			await wait(0.5)
			if row == 1:
				key(KEY_S, true)
		for i in 8:
			var at: Vector3 = p.global_position if row >= 2 else Vector3(0.35, 0, 34)
			await snap(i, row, at, (c.basis.x * 4.6 + c.basis.z * 2.4 + Vector3(0, 1.9, 0)))
			await wait(step)
		key(KEY_S, false)
		await wait(4.5)
	out.save_jpg(OS.get_environment("OUT"), 0.9)
	print("DONE")
	quit()
