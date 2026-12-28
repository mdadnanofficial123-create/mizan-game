extends SceneTree
## The faults of step 1 of the audit, each filmed: ONLY=water,camera,room,fall,wall,swim,bike,night,rain,wudu,prayer,duck OUT=<folder/prefix>
## The picture is the player's own camera unless a line says "side".
var g: Node
var p: CharacterBody3D
var cam: Camera3D
var clock: Node
var shots := []
var gs: Node
const W := 480
const H := 270

func key(id: String, yes: bool) -> void:
	if yes: Input.action_press(id)
	else: Input.action_release(id)

func wait(s: float) -> void:
	await create_timer(s).timeout

## side: 0 the player's own camera, else metres from the side of `on`.
func shoot(note := "", side := 0.0, on: Node3D = null, high := 0.9) -> void:
	if side != 0.0:
		on = on if on else p
		var body: Node3D = on.model if "model" in on else on
		var mid := body.global_position + Vector3(0, high, 0)
		var x := body.global_basis.orthonormalized().x
		x.y = 0
		cam.global_position = mid + x.normalized() * side + Vector3(0, 0.35, 0)
		cam.look_at(mid)
		cam.current = true
	await process_frame
	await process_frame
	var im := root.get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	im.resize(W, H, Image.INTERPOLATE_BILINEAR)
	shots.append(im)
	print("SHOT %d %s clip=%s at=%s floor=%s frozen=%s thin=%.2f" % [shots.size() - 1, note, p.anim.current_animation, p.global_position.snapped(Vector3.ONE * 0.01), p.is_on_floor(), p.frozen, p.spring_arm.thin])
	if side != 0.0:
		p.spring_arm.get_child(0).current = true

func put(at: Vector3, yaw := 0.0) -> void:
	p.global_position = at
	p.velocity = Vector3.ZERO
	p.yaw = yaw
	p.pitch = -0.2
	await wait(1.0)

func press(code: int) -> void:
	for yes: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = yes
		Input.parse_input_event(e)
		await wait(0.05)

func sheet(id: String) -> void:
	var rows := ceili(shots.size() / 4.0)
	var out := Image.create(W * 4, H * rows, false, Image.FORMAT_RGB8)
	for i in shots.size():
		out.blit_rect(shots[i], Rect2i(0, 0, W, H), Vector2i(i % 4 * W, i / 4 * H))
	out.save_jpg(OS.get_environment("OUT") + id + ".jpg", 0.9)
	shots.clear()

func _initialize() -> void:
	await process_frame
	gs = root.get_node("GameState")
	clock = root.get_node("PrayerClock")
	gs.save_path = "user://test_step1_%d.json" % OS.get_process_id()
	gs.new_life({"gender": "man"})
	gs.start_exploring("man")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await wait(4.0)
	g = current_scene
	p = g.player
	cam = Camera3D.new()
	cam.fov = 45
	g.add_child(cam)
	clock.hour = 10.0
	for id: String in OS.get_environment("ONLY").split(","):
		await call("_" + id)
		await sheet(id)
	gs.clear_save()
	quit()

func _water() -> void:
	await put(Vector3(23.4, 0.1, 7.2), PI)
	print("PROMPT ", p.focus_prompt)
	await press(KEY_E)
	for i in 8:
		await wait(0.55)
		await shoot("water", 2.0 if i % 2 else 0.0)

func _camera() -> void:  # A person beside the player, and one right behind them.
	await put(Vector3(-5, 0.1, 5), 0.0)
	var n: Node3D = g.crowd.free_walkers(0.0, 200.0)[0]
	n.busy = true
	n.anim.play("idle")
	for off: Vector3 in [Vector3(0.6, 0, 0.3), Vector3(0, 0, 0.8), Vector3(0, 0, 1.8), Vector3(0.2, 0, 2.6)]:
		n.global_position = p.global_position + off
		await wait(0.5)
		await shoot("person at %s arm %.2f of %.2f" % [off, p.spring_arm.shown, p.spring_arm.spring_length])
	n.busy = false

func _room() -> void:
	for at: Vector3 in [Vector3(-15.0, 0.1, -19.0), Vector3(-24.4, 0.1, -14.0), Vector3(-12.0, 0.1, -10.0), Vector3(-9.0, 0.1, -17.0)]:
		await put(at, 0.0)
		for yaw: float in [0.0, PI]:
			p.yaw = yaw
			await wait(0.7)
			await shoot("room arm %.2f" % p.spring_arm.shown)

func _fall() -> void:
	for high: float in [1.2, 5.0]:
		p.global_position = Vector3(-5, high, 5)
		p.velocity = Vector3(1.5, 0, 0)
		p.was_on_floor = true
		await wait(0.12)
		for i in 4:
			await shoot("fall v=%.1f" % p.velocity.y, 3.0)
			await wait(0.12)

func _wall() -> void:
	await put(Vector3(20.2, 0.1, 9.2), -PI / 2)  # At the side of the water stall.
	key("move_forward", true)
	key("run", true)
	for i in 4:
		await wait(0.35)
		await shoot("wall against %.2f" % p.against, 2.6)
	key("move_forward", false)
	key("run", false)

func _swim() -> void:
	for q: Array in [[Vector3(-10, 0.0, 111.5)], [Vector3(-76, -0.3, 20)]]:
		if not g.world.water_at(q[0]).is_empty():
			await put(q[0], PI)
			break
	print("SWIM ", p.swimming, g.world.water_at(p.global_position))
	await shoot("tread", 2.4)
	await shoot("tread")
	key("move_forward", true)
	for i in 4:
		await wait(0.6)
		await shoot("swim", 2.4)
		await shoot("swim")
	key("run", true)
	await wait(1.2)
	await shoot("crawl", 2.4)
	await shoot("crawl")
	key("run", false)
	key("move_forward", false)

func _bike() -> void:
	for o: Dictionary in g.world.traffic.cars.duplicate():
		g.world.traffic.remove_car(o)
	var c: CharacterBody3D = g.rides.new_car(g.city.garage.new_state("motorbike", "4f7a8c", true))
	c.global_position = Vector3(0, 0.05, 40)
	c.rotation = Vector3.ZERO
	g.rides.car = c
	g.rides._drive()
	await wait(1.0)
	c.speed = 12.0
	await wait(0.3)
	g.rides.thrown_off(Vector3(0, 2.4, 7))
	for i in 8:
		await shoot("bike fallen %.0f a=%.2f" % [c.fallen, c.hull.rotation.z], 4.0, c, 0.5)
		await wait(0.22 if i < 6 else 2.0)
	await wait(2.5)
	p.global_position = c.global_position + Vector3(1.4, 0.1, 0)
	await wait(1.5)
	print("PROMPT ", p.focus_prompt)
	await press(KEY_E)
	for i in 4:
		await wait(0.7)
		await shoot("lift a=%.2f mode %s" % [c.hull.rotation.z, g.rides.mode], 3.4, c, 0.5)

func _night() -> void:
	clock.hour = 22.0
	await wait(1.5)
	var kept: Array = g.world.traffic.cars.slice(0, 3)
	for o: Dictionary in g.world.traffic.cars.duplicate():
		if not o in kept:
			g.world.traffic.remove_car(o)
	var c: CharacterBody3D
	for one: CharacterBody3D in g.rides.fleet:
		if one.spec["model"] == "car":
			c = one
	c.global_position = Vector3(-1.8, 0.05, 40)
	c.rotation = Vector3(0, PI, 0)
	g.rides.car = c
	g.rides._drive()
	await wait(1.5)
	await shoot("own lamps")
	key("move_forward", true)
	for i in 3:
		await wait(1.0)
		await shoot("driving %.1f" % c.speed)
	key("move_forward", false)
	await wait(0.2)
	c.speed = 0.0
	g.rides.release(Vector3(-5, 0.1, 5))
	for t: Dictionary in kept:
		var n: Node3D = t["node"]
		cam.global_position = n.global_transform * Vector3(-4.5, 2.6, -6.5)
		cam.look_at(n.global_transform * Vector3(0, 0.6, 5.0))
		cam.current = true
		await wait(0.5)
		cam.global_position = n.global_transform * Vector3(-4.5, 2.6, -6.5)
		cam.look_at(n.global_transform * Vector3(0, 0.6, 5.0))
		await shoot("traffic")
		p.spring_arm.get_child(0).current = true

func _rain() -> void:
	await put(Vector3(-5, 0.1, 5), 0.6)
	g.nature.rain = 1.0
	for i in 4:
		g.nature.rain = 1.0
		await wait(0.7)
		await shoot("rain %.2f" % g.nature.rain)

func _wudu() -> void:
	g.rides.let_go()
	gs.steps["wudu_seen_" + gs.stage_id] = true
	await put(Vector3(-8.9, 0.1, -18.4), 0.0)
	print("PROMPT ", p.focus_prompt)
	await press(KEY_E)
	for i in 6:
		await wait(0.5)
		if i < 3: await shoot("basin", -1.3, null, 1.0)
		else: await shoot("basin")
	await wait(2.0)
	load("res://scripts/wudu.gd").perform(g, false)
	for i in 10:
		await wait(1.3)
		await shoot("wudu")

func _prayer() -> void:
	for at: Vector3 in [Vector3(-20, 0.1, -13), Vector3(-15, 0.1, -12), Vector3(-23, 0.1, -17)]:
		await put(at, 0.0)
		p.model.rotation.y = PI
		var v: Vector3 = g._clear_view(62.0, -20.0)
		p.yaw = v.x
		p.pitch = v.y
		p.set_frozen(true)
		p.spring_arm.spring_length = v.z
		await wait(1.6)
		await shoot("prayer %s" % v)
		p.set_frozen(false)

func _crash() -> void:
	var c: CharacterBody3D = g.rides.new_car(g.city.garage.new_state("sedan", "4f7a8c", true))
	c.global_position = Vector3(20.2, 0.05, 1.8)
	c.rotation = Vector3(0, PI / 2, 0)
	c.global_position = Vector3(1.8, 0.05, 40)
	c.rotation = Vector3.ZERO
	g.rides.car = c
	g.rides._drive()
	await wait(0.6)
	for f: float in [9.0, 13.0]:
		c.hit_at = c.global_transform * Vector3(0.3, 0.6, 2.0)
		c.crashed.emit(f)
		await wait(0.8)
		await shoot("dents %.0f" % float(c.state["dents"]), 4.5, c, 0.6)
	await wait(3.0)
	for a: float in [0.6, 2.2]:
		cam.global_position = c.global_transform * Vector3(sin(a) * 4.0, 1.9, cos(a) * 4.5)
		cam.look_at(c.global_transform * Vector3(0, 0.6, 1.0))
		cam.current = true
		await shoot("crash")
	g.rides.release(Vector3(-5, 0.1, 5))
	await wait(1.0)
	g.city.wreck.blast(c.global_position + Vector3(0, 0.9, 9), 7.5)
	c.topple(1.0, Vector3.ZERO)
	c.global_position += Vector3(0, 0, -7)
	g.city.stains.put("scuff", c.global_position + Vector3(2.5, 0.3, 9), 0.7, 3.0, 0.3)
	await wait(8.0)
	cam.global_position = c.global_position + Vector3(4.0, 5.0, 2.0)
	cam.look_at(c.global_position + Vector3(0, 0, 11))
	cam.current = true
	await shoot("stains %d" % g.city.stains.all.size())

func _sink() -> void:
	for q: Array in [[Vector3(-15.8, 0.1, -18.3), "sink"]]:
		await put(q[0], PI)
		await wait(0.8)
		print("PROMPT ", p.focus_prompt)
		g.city.taps.use(q[1])
		for i in 3:
			await wait(0.9)
			var sk: Skeleton3D = g.Look.skeleton_of(p.model)
			var hand := (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("fingers1.R"))).origin
			await shoot("%s yaw=%.2f hand=%s" % [q[1], p.model.rotation.y, hand.snapped(Vector3.ONE * 0.01)], -1.6, p, 1.0)
		while p.frozen:
			await wait(0.2)

## What the headlight with shadows costs: the same place at night, light on and off in turn. Alone, --disable-vsync.
func _lampcost() -> void:
	clock.hour = 22.0
	var c: CharacterBody3D = g.rides.new_car(g.city.garage.new_state("sedan", "4f7a8c", true))
	c.global_position = Vector3(-1.8, 0.05, 40)
	c.rotation.y = PI
	g.rides.car = c
	g.rides._drive()
	await wait(3.0)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	var sum := {true: [0.0, 0.0, 0], false: [0.0, 0.0, 0]}
	for turn in 8:
		var on := turn % 2 == 0
		for i in 90:
			c.own_light.visible = on
			await process_frame
			if i >= 30:
				sum[on][0] += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
				sum[on][1] += RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid())
				sum[on][2] += 1
	for on: bool in sum:
		print("SHOT lamp %s: graphics card %.2f ms, drawing on the processor %.2f ms" % [on, sum[on][0] / sum[on][2], sum[on][1] / sum[on][2]])

func _duck() -> void:
	await put(Vector3(-24.2, 0.3, 57.4), PI)
	print("PROMPT ", p.focus_prompt)
	await press(KEY_E)
	await wait(0.6)
	await shoot("ducks")
	var cat: Area3D = get_nodes_in_group("animals")[0]
	g.city.bag.add("cat_food", 1)
	await put(cat.global_position + Vector3(0.9, 0.1, 0))
	print("PROMPT ", p.focus_prompt)
	await press(KEY_E)
	await wait(1.5)
	await shoot("cat", 2.0)
	await wait(1.5)
	await shoot("cat", 2.0)
