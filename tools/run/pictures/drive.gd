extends SceneTree
## An ordinary drive through the camera of the player: full throttle, a bend, the brakes, over a kerb. Env: OUT (folder/name.jpg), RIDE.
## Prints how long it takes to 50 and 100 km/h, the top speed, and the way to stop.
const W := 320
const H := 180
var g: Node
var cells := []

func shot() -> void:
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	im.resize(W, H, Image.INTERPOLATE_LANCZOS)
	cells.append(im)

func press(action: String, how: bool) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = how
	Input.parse_input_event(e)

func run(frames: int, every: int, look: Callable) -> void:
	for i in frames:
		await physics_frame
		look.call(i)
		if i % every == every - 1:
			await shot()

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_drive_%d.json" % OS.get_process_id()
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(4.0).timeout
	g = current_scene
	g.city.director.gap = 1e9
	root.get_node("PrayerClock").running = false
	root.get_node("PrayerClock").hour = 10.0
	for o: Dictionary in g.world.traffic.cars.duplicate():
		g.world.traffic.remove_car(o)
	var kind := OS.get_environment("RIDE") if OS.has_environment("RIDE") else "family"
	var c: CharacterBody3D = g.rides.new_car(g.city.garage.new_state(kind, "4f7a8c", true))
	c.global_position = Vector3(1.75, 0.02, 82)
	c.rotation.y = PI
	g.rides.car = c
	g.player.global_position = c.global_position + Vector3(-1.6, 0.1, 0)
	await create_timer(0.5).timeout
	await g.rides.get_in()
	await create_timer(0.8).timeout
	var t := {}
	press("move_forward", true)
	await run(330, 40, func(i: int) -> void:
		for v: float in [50.0, 100.0]:
			if not t.has(v) and c.speed * 3.6 >= v:
				t[v] = i / 60.0)
	print("PACE %s to 50: %s s, to 100: %s s, after 5.5 s %.0f km/h at %.0v" % [kind, t.get(50.0, "-"), t.get(100.0, "-"), c.speed * 3.6, c.global_position])
	press("move_forward", false)
	press("move_back", true)
	var at := c.global_position
	var v: float = c.speed
	await run(150, 25, func(_i: int) -> void:
		if c.speed < 0.2:
			press("move_back", false))
	press("move_back", false)
	print("STOPS from %.0f km/h in %.1f m" % [v * 3.6, at.distance_to(c.global_position)])
	press("move_forward", true)
	await run(60, 30, func(_i: int) -> void: pass)
	press("move_right", true)
	await run(100, 25, func(_i: int) -> void: pass)
	press("move_right", false)
	await run(60, 30, func(_i: int) -> void: pass)
	press("move_forward", false)
	var all := Image.create(W * 6, H * ceili(cells.size() / 6.0), false, Image.FORMAT_RGB8)
	for i in cells.size():
		all.blit_rect(cells[i], Rect2i(0, 0, W, H), Vector2i(i % 6 * W, i / 6 * H))
	all.save_jpg(OS.get_environment("OUT"), 0.88)
	quit()
