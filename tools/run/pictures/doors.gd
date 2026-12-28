extends SceneTree
## Film strips for doors left open and the jump out of a moving car. OUT=<file.png>: row 1 change of mind, row 2 the jump, eight pictures each.
const W := 480
const H := 400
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
	out = Image.create(4 * W, 4 * H, false, Image.FORMAT_RGB8)
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_doors_%d.json" % OS.get_process_id()
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await wait(4.0)
	g = current_scene
	g.city.director.gap = 1e9
	root.get_node("PrayerClock").hour = 10.0
	cam = Camera3D.new()
	cam.physics_interpolation_mode = 2
	g.add_child(cam)
	var c: CharacterBody3D = g.rides.car
	var p: CharacterBody3D = g.player
	for x: Dictionary in g.world.traffic.cars.duplicate():
		g.world.traffic.remove_car(x)
	c.global_position = Vector3(1.75, 0.02, 34)
	c.rotation.y = PI
	p.global_position = c.to_global(Vector3(2.0, 0.1, 0))
	await wait(0.5)
	g.rides.get_in()
	for i in 8:
		await wait(0.27)
		if i == 5:
			key(KEY_S, true)
			key(KEY_S, false)
		await snap(i % 4, i / 4, c.to_global(Vector3(1.2, 0, 0)), Vector3(-3.4, 1.7, -2.2))
	await wait(0.5)
	p.global_position = c.to_global(Vector3(2.0, 0.1, -0.2))
	await g.rides.get_in()
	c.global_position = Vector3(1.75, 0.02, 40)
	c.rotation.y = PI
	c.speed = 11.0
	key(KEY_E, true)
	await wait(0.5)
	key(KEY_E, false)
	for i in 8:
		await snap(i % 4, 2 + i / 4, p.global_position, Vector3(-4.6, 1.9, -2.6))
		await wait(0.14 if i < 5 else 0.7)
	out.save_png(OS.get_environment("OUT"))
	print("DONE")
	quit()
