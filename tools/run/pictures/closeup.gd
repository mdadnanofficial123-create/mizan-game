extends SceneTree
## What the bots never show, from the side and close by: jumping, landing, umbrella, crouching, blows, a car in the way, a driver pulled out
## and followed for half a minute, a van that tips over. One row each, nine pictures, with a line of numbers. OUT=<picture>
var g: Node
var p: CharacterBody3D
var cam: Camera3D
var out: Image
var on: Node3D  # What is filmed.
var far := 3.6
const W := 320
const H := 260

func key(id: String, yes: bool) -> void:
	if yes:
		Input.action_press(id)
	else:
		Input.action_release(id)

func shoot(col: int, row: int, note := "") -> void:
	if is_instance_valid(on):
		var body: Node3D = on.model if "model" in on else on
		var mid: Vector3 = body.global_position + Vector3(0, 0.9, 0)
		var side: Vector3 = body.global_basis.orthonormalized().x
		side.y = 0.0
		cam.global_position = mid + side.normalized() * far + Vector3(0, 0.5, 0)
		cam.look_at(mid)
	cam.current = true
	await process_frame
	await process_frame
	var im := root.get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	var w := im.get_height() * W / H
	im = im.get_region(Rect2i((im.get_width() - w) / 2, 0, w, im.get_height()))
	im.resize(W, H, Image.INTERPOLATE_BILINEAR)
	out.blit_rect(im, Rect2i(0, 0, W, H), Vector2i(col * W, row * H))
	print("CLOSE %d.%d %s" % [row, col, note])

func how() -> String:
	return "clip=%s x%.2f v=%.1f y=%.2f floor=%s frozen=%s" % [p.anim.current_animation, p.anim.speed_scale, Vector2(p.velocity.x, p.velocity.z).length(), p.global_position.y, p.is_on_floor(), p.frozen]

func wait(s: float) -> void:
	await create_timer(s).timeout

func put(at: Vector3) -> void:
	p.global_position = at
	p.velocity = Vector3.ZERO
	await wait(0.7)
	on = p
	far = 3.6

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_closeup_%d.json" % OS.get_process_id()
	gs.new_life({"gender": "man"})
	gs.start_exploring("man")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await wait(4.0)
	g = current_scene
	p = g.player
	g.city.director.gap = 1e9
	g.hud.visible = false
	root.get_node("PrayerClock").running = false
	root.get_node("PrayerClock").hour = 10.5
	cam = Camera3D.new()
	g.add_child(cam)
	cam.fov = 45
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	out = Image.create(9 * W, 10 * H, false, Image.FORMAT_RGB8)
	var free := Vector3(58, 0.1, 22)
	# 0 jump on the spot, 1 jump at a run
	for row in 2:
		await put(free)
		if row == 1:
			key("run", true)
			key("move_forward", true)
			await wait(1.0)
		key("jump", true)
		for i in 9:
			await wait(0.09)
			await shoot(i, row, how())
			if i == 0:
				key("jump", false)
		key("run", false)
		key("move_forward", false)
	# 2 landing from three metres
	await put(free)
	p.global_position.y = 3.2
	for i in 9:
		await wait(0.13)
		await shoot(i, 2, how())
	# 3 umbrella: open, walk, run, shut
	await put(free)
	g.city.bag.add("umbrella")
	g.city.arms.take_up("umbrella")
	await wait(0.4)
	await shoot(0, 3, "in the hand " + how())
	g.city.arms.handle()
	for i in 3:
		await wait(0.12)
		await shoot(i + 1, 3, "opening")
	key("move_forward", true)
	await wait(0.8)
	await shoot(4, 3, how())
	key("run", true)
	await wait(0.6)
	await shoot(5, 3, how())
	await wait(0.2)
	await shoot(6, 3, how())
	key("run", false)
	key("move_forward", false)
	await wait(0.5)
	g.city.arms.handle()
	await wait(0.06)
	await shoot(7, 3, "shutting")
	await wait(0.15)
	await shoot(8, 3, "shut")
	g.city.arms.put_away()
	# 4 crouching
	await put(free)
	key("crouch", true)
	for i in 9:
		if i == 2:
			key("move_forward", true)
		await wait(0.22)
		await shoot(i, 4, how())
	key("crouch", false)
	key("move_forward", false)
	# 5 blows into the air
	await put(free)
	for i in 9:
		if i % 3 == 0:
			g.fight._hit("strike")
		await wait(0.13)
		await shoot(i, 5, how())
	# 6 and 7 a car in the way: against its front at a run with jump, then only running
	var car: CharacterBody3D = g.rides.car
	for row in [6, 7]:
		car.global_position = free + Vector3(0, 0, 0)
		car.rotation.y = 0.0
		car.show_car(true)
		await put(free + Vector3(0.3, 0, 5.2))
		p.yaw = 0.0
		p.model.rotation.y = PI
		key("move_forward", true)
		key("run", true)
		for i in 9:
			if row == 6 and i == 2:
				key("jump", true)
			if i == 4:
				key("jump", false)
			await wait(0.17)
			await shoot(i, row, how() + " z to the car %.2f %s" % [p.global_position.z - car.global_position.z, p.refused])
		key("move_forward", false)
		key("run", false)
		await wait(1.0)
	car.global_position = free + Vector3(0, 0, -40)
	# 8 a driver pulled out, then where that person is for half a minute
	var th: Node = g.city.theft
	var c := {}
	for k: Dictionary in g.world.traffic.cars:
		if k["kind"] == "car" and not k["rider"]:
			c = k
			break
	c["dwell"] = 30.0
	c["v"] = 0.0
	p.global_position = th.door({"node": c["node"]}) + c["node"].global_basis.x * 0.6 + Vector3(0, 0.1, 0)
	await wait(1.2)
	c["v"] = 0.0
	th.near = {"car": c, "node": c["node"], "kind": "car"}
	var before := {}
	for n: Node3D in g.crowd.strangers:
		before[n] = n.global_position
	on = p
	far = 6.0
	g._guard(th.take_vehicle)
	var who: Node3D
	for i in 60:
		await wait(0.1)
		for n: Node3D in g.crowd.strangers:
			if n.has_meta("down") and n.global_position.distance_to(p.global_position) < 5.0:
				who = n
		if who:
			break
	print("CLOSE driver was taken from %s, metas %s" % [before.get(who), who.get_meta_list() if who else []])
	if who:
		on = who
		for i in 9:
			await shoot(i, 8, "visible=%s at %s speed=%.1f busy=%s route=%d fading=%s down=%s far=%.0f clip=%s" % [who.visible, who.global_position.snapped(Vector3.ONE * 0.1), who.speed, who.busy, who.route.size(), g.crowd.fading.has(who), who.has_meta("down"), who.global_position.distance_to(p.global_position), who.anim.current_animation])
			await wait(0.6 if i < 4 else 5.0)
	# 9 a van that goes over in a bend
	if g.rides.mode == "drive":
		g.rides.car.speed = 0.0
		await g.rides._stop_driving()
		await wait(2.0)
	var van: CharacterBody3D = g.rides.new_car(g.city.garage.new_state("van", "e9e6de", true))
	van.global_position = free
	van.rotation.y = 0.0
	van.dress(Color("e9e6de"))
	g.rides.car = van
	await wait(0.5)
	on = null
	van.driving = true
	van.speed = 14.0
	van.tip_v = 1.6
	var shot := 0
	var last := Vector3.ZERO
	for i in 150:
		await physics_frame
		var node: Node3D = van.tumbling if is_instance_valid(van.tumbling) else van
		var at: Vector3 = van.hull.global_position
		if last != Vector3.ZERO and i < 130:
			print("TIP %d tip=%.2f tumbling=%s v=%.1f y=%.3f turn=%s" % [i, van.tip, is_instance_valid(van.tumbling), (at - last).length() * 60.0, at.y, van.hull.global_rotation.snapped(Vector3.ONE * 0.01)]) if i % 3 == 0 or is_instance_valid(van.tumbling) != (node == van) else null
		last = at
		if i % 16 == 0 and shot < 9:
			cam.global_position = at + Vector3(2.0, 1.6, 8.0)
			cam.look_at(at + Vector3(0, 0.7, 0))
			await shoot(shot, 9, "tip %.2f" % van.tip)
			shot += 1
	out.save_png(OS.get_environment("OUT"))
	print("PIC done")
	quit()
