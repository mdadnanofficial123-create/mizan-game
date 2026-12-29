extends SceneTree
## Onto a car, eight pictures a row: bonnet, boot, side, and the bonnet at a run. OUT=<file.png>.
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
	c.global_position = Vector3(-60, 0.05, 74)
	c.rotation.y = 0.0
	for row in 4:
		var way: Vector3 = [Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, 0, 1)][row]
		var edge: float = float(c.spec["wide"]) if row == 2 else float(c.spec["half"])
		p.global_position = c.global_position + way * (edge + (4.5 if row == 3 else 0.55)) + Vector3(0, 0.05, 0)
		p.yaw = atan2(way.x, way.z)
		p.model.rotation.y = atan2(-way.x, -way.z)
		await wait(0.6)
		if row == 3:
			key(KEY_W, true)
			key(KEY_SHIFT, true)
			for i in 200:
				await physics_frame
				if p.global_position.z - c.global_position.z - edge < 1.1:
					break
		key(KEY_SPACE, true)
		await wait(0.05)
		key(KEY_SPACE, false)
		for i in 8:
			if i == 1:
				key(KEY_W, false)
				key(KEY_SHIFT, false)
			await snap(i, row, c.global_position + way * edge * 0.9 + Vector3(0, 0.2, 0), Vector3(4.4, 1.6, 1.2) if row != 2 else Vector3(1.2, 1.6, 5.0))
			await wait(0.27)
		await wait(2.0)
	out.save_jpg(OS.get_environment("OUT"), 0.9)
	print("DONE")
	quit()
