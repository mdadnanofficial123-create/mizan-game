extends SceneTree
## Film strips and measures of getting on and off everything that is sat on astride, and of one turn of the crank.
## Env: OUT (a picture; the strips lie beside it as <kind>_<body>_side.jpg and _front.jpg), KINDS (bicycle, motorbike, scooter, quad), BODY (boy or girl),
## AS (any body, such as child_f or elder_m), VIEW (side or front, only that one), EVERY (steps between two pictures), RIDE (1: also rides and stops).
## Prints what tests/saddle_watch.gd measures: JERK, SNAP and DEEP; and PLACE, how far feet and hands are from where they belong.

const Look := preload("res://scripts/world/character_look.gd")
const Watch := preload("res://tests/saddle_watch.gd")
const W := 200
const H := 240
var g: Node
var cam: Camera3D
var cells := {"side": [], "front": []}
var watch: Watch
var who := "boy"

func shot(on: Node3D) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var z := on.global_basis.z
	var b := Basis(Vector3.UP, atan2(z.x, z.z))
	var at := on.global_position + b * Vector3(0.15, 0.85, 0.0)
	for v: String in (["side", "front"] if not OS.has_environment("VIEW") else [OS.get_environment("VIEW")]):
		cam.global_position = at + b * (Vector3(3.9, 0.35, 0.3) if v == "side" else Vector3(0.9, 0.35, 3.9))
		cam.look_at(at)
		if paused:
			await process_frame
		await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		var w := im.get_height() * W / H
		im = im.get_region(Rect2i((im.get_width() - w) / 2, 0, w, im.get_height()))
		im.resize(W, H, Image.INTERPOLATE_LANCZOS)
		(cells[v] as Array).append(im)

func sheet(name: String) -> void:
	for v: String in cells:
		var c: Array = cells[v]
		if c.is_empty():
			continue
		var all := Image.create(W * 10, H * ceili(c.size() / 10.0), false, Image.FORMAT_RGB8)
		for i in c.size():
			all.blit_rect(c[i], Rect2i(0, 0, W, H), Vector2i(i % 10 * W, i / 10 * H))
		all.save_jpg("%s/%s_%s_%s.jpg" % [OS.get_environment("OUT").get_base_dir(), name, who, v], 0.88)
		c.clear()

func follow(name: String, act: Callable, on: Node3D, every: int, most := 700) -> void:
	watch.track.clear()
	var state := [false]
	var run := func() -> void:
		await act.call()
		state[0] = true
	run.call()
	var after := 0
	for i in most:
		await process_frame
		watch.step()
		if i % every == 0 and (g.rides.saddle or state[0]):
			paused = not OS.has_environment("VIEW")  # Both cameras see the same moment. With one of them the game need not stop, and its pace is measured right.
			await shot(on)
			paused = false
		if state[0]:
			after += 1
			if after > 24:
				break
	watch.measure(name)
	if OS.has_environment("TRACE"):
		for i in range(0, watch.track.size(), 6):
			var o: Dictionary = watch.track[i]
			print("SAY ", name, " ", i, " hips ", o["hips"], " L ", o["foot.L"], " R ", o["foot.R"])

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_saddle_%d.json" % OS.get_process_id()
	who = OS.get_environment("BODY") if OS.has_environment("BODY") else "boy"
	gs.new_life({"gender": who})
	gs.start_exploring(who)
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(4.0).timeout
	g = current_scene
	g.city.director.gap = 1e9
	root.get_node("PrayerClock").running = false
	root.get_node("PrayerClock").hour = 10.0
	cam = Camera3D.new()
	cam.fov = 34
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	root.add_child(cam)
	cam.make_current()
	if OS.has_environment("AS"):  # Any body: child_f, elder_m and so on.
		who = OS.get_environment("AS")
		var look := (g.player.model.get_meta("look", {}) as Dictionary).duplicate()
		look["female"] = who.ends_with("_f")
		g.player.dress(who.left(-2), look)
		await create_timer(0.3).timeout
	watch = Watch.new(g)
	print("BODY ", Look.skeleton_of(g.player.model).get_meta("body"), " ", Look.height(g.player.model))
	g.get_node("UI").visible = false
	for o: Dictionary in g.world.traffic.cars.duplicate():
		g.world.traffic.remove_car(o)
	var every := int(OS.get_environment("EVERY")) if OS.has_environment("EVERY") else 9
	for k: String in OS.get_environment("KINDS").split(","):
		await one(k, every)
	quit()

func one(kind: String, every: int) -> void:
	var r: Node = g.rides
	var on: Node3D
	var c: CharacterBody3D
	if kind == "bicycle":
		on = r.bike
		on.global_position = Vector3(1.75, 0, 60)
		on.rotation = Vector3(0, PI, -0.12)
		on.scale = Vector3.ONE * g.player.bike_size()
	else:
		c = r.new_car(g.city.garage.new_state(kind, "4f7a8c", true))
		c.global_position = Vector3(1.75, 0.02, 60)
		c.rotation.y = PI
		r.car = c
		on = c.hull
	watch.machine = on
	watch.scan(kind, g.player.bike_size() if kind == "bicycle" else 1.0)
	g.player.global_position = on.global_position + Vector3(-1.6, 0.1, -0.6)
	await create_timer(0.6).timeout
	await follow(kind + "_on", r.ride_bike if kind == "bicycle" else r.get_in, on, every)
	print("MODE ", kind, " ", r.mode, " saddle ", r.saddle != null)
	await create_timer(0.5).timeout
	belongs(kind)
	await shot(on)
	sheet(kind + "_on")
	if OS.get_environment("RIDE") == "1":
		var ahead := func(how: bool) -> void:
			var e := InputEventAction.new()
			e.action = "move_forward"
			e.pressed = how
			Input.parse_input_event(e)
		g.player.yaw = on.global_rotation.y + PI
		ahead.call(true)
		await follow(kind + "_start", func() -> void: await create_timer(1.3 if kind == "bicycle" else 0.7).timeout, on, 12)
		belongs(kind)
		if kind == "bicycle":
			await follow(kind + "_crank", func() -> void: await create_timer(0.8).timeout, on, 4)
			belongs(kind)
		ahead.call(false)
		await follow(kind + "_stop", func() -> void: await create_timer(2.2).timeout, on, 16)
		belongs(kind)
		sheet(kind + "_ride")
	if c:
		c.speed = 0.0
	await follow(kind + "_off", r.get_off_bike if kind == "bicycle" else r.get_out, on, every)
	print("MODE ", kind, " '", r.mode, "' stands at ", on.global_transform.orthonormalized().affine_inverse() * g.player.global_position, " landing ", g.player.landing)
	sheet(kind + "_off")
	if c:
		r.fleet.erase(c)
		r.car = r.fleet[0]
		c.queue_free()
	else:
		on.global_position.x += 12.0  # Out of the way of the next one.
	await create_timer(0.4).timeout

## How far the balls of the feet are from pedals or pegs and the hands from the bar, in centimetres.
func belongs(kind: String) -> void:
	var s: RefCounted = g.rides.saddle
	if s == null:
		return
	var inv: Transform3D = (s.on as Node3D).get_global_transform_interpolated().orthonormalized().affine_inverse()
	var row := "PLACE %s down %.2f" % [kind, s.down]
	for w: String in [".L", ".R"]:
		var toe: Vector3 = inv * (watch.probe["toes" + w] as Vector3) - s.peg(w) - Vector3(0, s.ball, 0)
		var hand: Vector3 = inv * (watch.probe["hand" + w] as Vector3) - s.grip(w)
		row += "  %s ball %.1v cm hand %.1v cm knee x %.0f" % [w, toe * 100, hand * 100, (inv * (watch.probe["shin" + w] as Vector3)).x * 100]
	print(row, "  hips ", (inv * (watch.probe["hips"] as Vector3)).snapped(Vector3.ONE * 0.01))
