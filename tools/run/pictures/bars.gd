extends SceneTree
## The bar, the fork and the front wheel of everything that is sat on astride: standing with the bar left, middle and right, then a bend.
## Env: OUT (folder/name.jpg), KINDS. One row for each kind and view. HOLD: how far the hands are from the grips, in centimetres.
const W := 240
const H := 260
var g: Node
var cam: Camera3D
var cells := []

func shot(on: Node3D, front: bool) -> void:
	var z := on.global_basis.z
	var b := Basis(Vector3.UP, atan2(z.x, z.z))
	var at := on.global_position + b * Vector3(0, 0.8, 0.15)
	cam.global_position = at + b * (Vector3(0.7, 0.55, 3.6) if front else Vector3(3.4, 0.7, 1.4))
	cam.look_at(at)
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	var w := im.get_height() * W / H
	im = im.get_region(Rect2i((im.get_width() - w) / 2, 0, w, im.get_height()))
	im.resize(W, H, Image.INTERPOLATE_LANCZOS)
	cells.append(im)

func press(action: String, how: bool) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = how
	Input.parse_input_event(e)

func hold(kind: String, when: String) -> void:
	var s: RefCounted = g.rides.saddle
	if s == null:
		return
	var sk: Skeleton3D = s.sk
	var got := {}
	var see := func() -> void:
		for w: String in [".L", ".R"]:
			got[w] = sk.global_transform * sk.get_bone_global_pose(sk.find_bone("hand" + w)).origin
	sk.skeleton_updated.connect(see)
	await process_frame
	await process_frame
	await process_frame
	sk.skeleton_updated.disconnect(see)
	var inv: Transform3D = (s.on as Node3D).get_global_transform_interpolated().orthonormalized().affine_inverse()
	var row := "HOLD %s %s bar %.2f" % [kind, when, s.wheels.steer]
	for w: String in got:
		row += "  %s %.1f" % [w, (inv * (got[w] as Vector3) - s.grip(w)).length() * 100]
	print(row)

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_bars_%d.json" % OS.get_process_id()
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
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
	g.get_node("UI").visible = false
	for o: Dictionary in g.world.traffic.cars.duplicate():
		g.world.traffic.remove_car(o)
	for k: String in (OS.get_environment("KINDS") if OS.has_environment("KINDS") else "bicycle,motorbike,scooter,quad").split(","):
		await one(k)
	var n := 8
	var all := Image.create(W * n, H * ceili(cells.size() / float(n)), false, Image.FORMAT_RGB8)
	for i in cells.size():
		all.blit_rect(cells[i], Rect2i(0, 0, W, H), Vector2i(i % n * W, i / n * H))
	all.save_jpg(OS.get_environment("OUT"), 0.88)
	quit()

func one(kind: String) -> void:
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
	g.player.global_position = on.global_position + Vector3(-1.6, 0.1, -0.6)
	await create_timer(0.8).timeout
	await shot(on, true)  # 1: parked
	await (r.ride_bike if kind == "bicycle" else r.get_in).call()
	await create_timer(0.8).timeout
	for way: String in ["move_left", "", "move_right"]:  # 2 to 4: standing
		if way != "" and kind != "bicycle":
			press(way, true)
		await create_timer(0.7).timeout
		await hold(kind, "stands " + way)
		await shot(on, true)
		if way != "" and kind != "bicycle":
			press(way, false)
	g.player.yaw = on.global_rotation.y + PI
	press("move_forward", true)
	await create_timer(1.0).timeout
	press("move_left", true)
	for i in 4:  # 5 to 8: a bend
		await create_timer(0.35).timeout
		await hold(kind, "bend")
		await shot(on, i % 2 == 0)
	press("move_left", false)
	press("move_forward", false)
	if c:
		c.speed = 0.0
	await create_timer(1.5).timeout
	await (r.get_off_bike if kind == "bicycle" else r.get_out).call()
	if c:
		r.fleet.erase(c)
		r.car = r.fleet[0]
		c.queue_free()
	else:
		on.global_position.x += 12.0
	await create_timer(0.4).timeout
