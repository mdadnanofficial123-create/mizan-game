extends SceneTree
## The camera in every view, seen as the player sees it, and what tests/view_watch.gd says: ONLY=foot,room,posts,trees,car,bikes,heavy,bus,fight,talk,rail,craft,scene,cost OUT=<folder/prefix>
## The picture is the player's own camera unless a line says "side".
var g: Node
var p: CharacterBody3D
var cam: Camera3D
var clock: Node
var shots := []
var gs: Node
var eye: Node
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
	p.spring_arm.cut()
	await wait(0.8)
	eye.clear()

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

func during(s: float, n: int, note: String) -> void:
	for i in n:
		await wait(s / n)
		await shoot("%s %d %s" % [note, i, p.spring_arm.name_now])

func told(what: String) -> void:
	print("VIEW ", what, ": ", eye.says())
	eye.clear()
	eye._views.clear()

func _initialize() -> void:
	await process_frame
	gs = root.get_node("GameState")
	clock = root.get_node("PrayerClock")
	gs.save_path = "user://test_views_%d.json" % OS.get_process_id()
	gs.new_life({"gender": "man"})
	gs.start_exploring("man")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await wait(4.0)
	g = current_scene
	p = g.player
	cam = Camera3D.new()
	g.add_child(cam)
	cam.fov = 45
	g.city.director.gap = 1e9
	clock.running = false
	clock.hour = 10.5
	eye = load("res://tests/view_watch.gd").new(p)
	g.add_child(eye)
	for id: String in OS.get_environment("ONLY").split(","):
		await call("_" + id)
		await sheet(id)
	print("PIC done")
	gs.clear_save()
	quit()

func _foot() -> void:
	await put(Vector3(58, 0.1, 22))
	await shoot("stands")
	key("move_forward", true)
	await during(2.0, 3, "walks")
	key("run", true)
	await during(2.0, 3, "runs")
	key("run", false)
	key("move_forward", false)
	await during(1.0, 1, "stops")
	told("on foot")
	for a: float in [0.0, 1.5, 3.0, 4.5]:
		p.spring_arm.by_hand(Vector2(1.5, 0))
		await wait(0.4)
		await shoot("turned %.1f" % a)
	for d: float in [-0.9, 0.25]:
		p.pitch = d
		await wait(0.5)
		await shoot("pitch %.1f" % d)
	eye.clear()

func _room() -> void:
	for at: Vector3 in [Vector3(-24.4, 0.1, -14.0), Vector3(-19, 0.1, -16)]:
		await put(at, 0.0)
		for i in 4:
			await wait(0.6)
			await shoot("room %d %.2f" % [i, p.spring_arm.shown])
			p.yaw += PI / 2
		told("room")
	key("move_forward", true)
	for i in 4:
		p.yaw += 1.2
		await during(0.7, 1, "walks inside")
	key("move_forward", false)
	told("walking in rooms")

func _posts() -> void:
	# Along a pavement with lamps, trees and posts, the camera on the street side and then on the house side.
	for yaw: float in [0.0, PI / 2, -PI / 2]:
		await put(Vector3(6.2, 0.1, 40), yaw)
		key("move_forward", true)
		var least := 99.0
		for i in 4:
			await wait(0.9)
			least = minf(least, p.spring_arm.shown)
			await shoot("pavement %.1f %.2f" % [yaw, p.spring_arm.shown])
		key("move_forward", false)
		told("pavement %.1f" % yaw)

func _drives(kind: String, note: String) -> void:
	var r: Node = g.rides
	var c: CharacterBody3D = null
	for one: CharacterBody3D in r.fleet:
		if one.spec["model"] == kind:
			c = one
	if c == null:
		c = r.new_car(g.city.garage.new_state(kind, "3a5f8a"))
		await wait(0.2)
	c.global_position = Vector3(1.75, 0.05, 40)
	c.rotation = Vector3(0, PI, 0)
	c.visible = true
	await put(c.global_position + c.global_basis.x * (float(c.spec["wide"]) + 1.6) + Vector3(0, 0.1, 0.4), PI * 0.3)
	r.car = c
	await shoot(note + " before")
	r.get_in()
	await during(5.0, 6, note + " in")
	var t := 0.0
	while r.stepping and t < 12.0:
		await wait(0.2)
		t += 0.2
	await during(1.0, 1, note + " sits")
	told(note + " getting in")
	key("move_forward", true)
	await during(2.4, 2, note + " drives")
	print("STATE ", c.speed, " ", r.mode, " ", r.stepping, " ", c.driving, " ", c.state.get("fuel"), " ", c.global_position, " ", c.velocity)
	key("move_left", true)
	await during(1.0, 1, note + " left")
	key("move_left", false)
	key("move_forward", false)
	key("jump", true)
	await during(2.0, 1, note + " brakes")
	key("jump", false)
	told(note + " driving")
	r.get_out()
	await during(3.6, 3, note + " out")
	await wait(1.5)
	await shoot(note + " beside %s" % r.mode)
	told(note + " getting out")

func _car() -> void:
	await _drives("sedan", "car")

func _bikes() -> void:
	await _drives("motorbike", "motorbike")
	await _drives("quad", "quad")

func _bus() -> void:
	await _drives("bus", "bus")

func _heavy() -> void:
	await _drives("truck", "truck")
	await _drives("bus", "bus")

func _fight() -> void:
	await put(Vector3(58, 0.1, 22))
	var n: Node3D = g.crowd.free_walkers(0.0, 400.0)[0]
	n.busy = true
	n.global_position = p.global_position + Vector3(0.3, 0, 1.3)
	g.fight._engage(n, true, 1)
	for i in 10:
		await wait(0.7)
		if i % 3 == 1:
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = true
			Input.parse_input_event(e)
		await shoot("fight %d %s" % [i, p.spring_arm.name_now])
	told("fight")
	if g.fight.foe:
		g.fight._end("away")
	await during(1.2, 2, "after")
	told("after the fight")

func _talk() -> void:
	await put(Vector3(58, 0.1, 22))
	var n: Node3D = g.crowd.free_walkers(0.0, 400.0)[0]
	n.busy = true
	n.global_position = p.global_position + Vector3(0.3, 0, 1.9)
	g.busy = true
	g.actions.meet(n, 1.3)
	await during(2.4, 4, "meets")
	g.busy = false
	g.actions.part(n)
	await during(1.2, 2, "parted")
	told("talk")

func _rail() -> void:
	var t: Node = g.city.trains
	t._board(t.trains[0])
	g.rides.mode = "train"
	await during(4.0, 4, "train")
	t._see()
	t.outside = true
	t._see()
	await during(1.0, 2, "train outside")
	t.outside = false
	told("train")
	t.let_go()
	t._take_cab(t.trains[0])
	await during(3.0, 2, "cab")
	told("cab")

func _craft() -> void:
	var b: Node = g.city.boats
	b._board(b.boats[0])
	await during(2.0, 2, "boat")
	key("move_forward", true)
	await during(4.0, 2, "boat fast")
	key("move_forward", false)
	told("boat")
	b.let_go()
	await wait(0.5)

func _scene() -> void:
	for at: Vector3 in [Vector3(-20, 0.1, -13), Vector3(-15, 0.1, -12)]:
		await put(at, 0.0)
		p.model.rotation.y = PI
		var v: Vector3 = g._clear_view(62.0, -20.0)
		p.set_frozen(true)
		p.spring_arm.ask("scene", {"far": v.z, "yaw": v.x, "pitch": v.y, "turn": 0.0, "creep": 0.006, "back": true})
		p.spring_arm.cut()
		await during(1.0, 2, "prayer %s" % v)
		p.spring_arm.leave("scene", true)
		p.set_frozen(false)
		await during(0.5, 1, "after")
	told("scene")

func _trees() -> void:
	# Past a trunk and its leaves on the grass: they are between the eye and the player for a while.
	for from: Vector3 in [Vector3(-9.5, 0.1, 57), Vector3(-8.9, 0.1, 57), Vector3(-8.2, 0.1, 57)]:
		await put(from)
		p.pitch = -0.1
		key("move_forward", true)
		await wait(1.6)
		for i in 4:
			await wait(0.4)
			await shoot("walks past, arm %.2f" % p.spring_arm.shown)
		key("move_forward", false)
		told("tree")

func _cost() -> void:
	var arm: Node3D = p.spring_arm
	for at: Vector3 in [Vector3(58, 0.1, 22), Vector3(-19, 0.1, -16), Vector3(6.2, 0.1, 40)]:
		await put(at, 0.4)
		var t := Time.get_ticks_usec()
		for i in 1000:
			arm._process(0.0001)
		print("VIEW cost at %s: %.3f ms a picture" % [at, (Time.get_ticks_usec() - t) / 1.0e6])
	await shoot("cost")

# --- What was not seen before -------------------------------------------------

func _swim() -> void:
	await put(Vector3(-10, 0.0, 111.5), PI)
	await during(1.2, 1, "floats")
	key("move_forward", true)
	await during(2.4, 2, "swims")
	p.global_position = Vector3(20, -1.6, 101.7)
	p.yaw = 0.0
	p.model.rotation.y = PI
	p.spring_arm.cut()
	await wait(1.0)
	await shoot("at the bank")
	key("move_forward", false)
	await press(KEY_SPACE)
	await during(2.4, 4, "climbs out")
	told("swimming")

func _high() -> void:
	var l: Dictionary = g.world.ladders[0]
	await put(l["foot"] + Vector3(-0.3, 0.1, 0), 0.6)
	await shoot("ladder below")
	await press(KEY_E)
	key("move_forward", true)
	await during(6.0, 4, "ladder")
	for i in 40:
		if p.ladder.is_empty(): break
		await wait(0.2)
	key("move_forward", false)
	await during(2.6, 3, "onto the roof")
	told("ladder")
	key("move_forward", true)
	await during(2.0, 2, "roof")
	key("move_forward", false)
	await put(Vector3(-5, 5.0, 5))
	await during(1.6, 4, "falls")
	await during(2.4, 2, "gets up")
	told("fall")

func _sits() -> void:
	for at: Vector3 in [Vector3(-13.6, 0.1, 24.4), Vector3(-16.6, 0.1, -17.9)]:
		await put(at, 0.8)
		await press(KEY_E)
		await during(1.6, 3, "sits")
		key("move_forward", true)
		await wait(0.2)
		key("move_forward", false)
		await during(1.4, 1, "up")
		told("seat")

func _bicycle() -> void:
	var r: Node = g.rides
	r.bike.global_position = Vector3(1.75, 0.05, 44)
	await put(Vector3(0.6, 0.1, 44), 0.4)
	await shoot("before")
	r.ride_bike()
	await during(3.4, 3, "on")
	key("move_forward", true)
	await during(3.0, 2, "rides")
	key("move_left", true)
	await during(1.4, 2, "bends")
	key("move_left", false)
	key("move_forward", false)
	await wait(2.0)
	r.get_off_bike()
	await during(2.6, 2, "off")
	told("bicycle")

func _air() -> void:
	var a: Node = g.city.pilot
	gs.earn(200)
	for i in [0, 1]:
		var c: Dictionary = a.crafts[i]
		await put(c["node"].position + Vector3(3.5, 0.3, 0), 0.5)
		await shoot("craft before")
		a.take_off(c)
		await during(2.0, 2, "in the craft")
		c["node"].position = Vector3(-100, 110, 100)
		c["node"].reset_physics_interpolation()
		p.spring_arm.cut()
		c.merge({"aloft": true, "speed": 40.0 if i == 0 else 0.0, "spin": 1.0, "throttle": 0.7}, true)
		await during(1.5, 1, "flies")
		key("move_right", true)
		await during(1.5, 1, "bends")
		key("move_right", false)
		told("craft")
		if i == 1:
			a.jump()
			await during(3.0, 3, "falls")
			a.open_chute()
			await during(5.0, 3, "hangs")
			told("parachute")
			p.global_position.y = 14.0
			await during(6.0, 4, "lands")
			told("landing")
		else:
			a.let_go()
			await wait(0.3)

func _sink() -> void:
	var r: Node = g.rides
	r._drive()
	var car: CharacterBody3D = r.car
	car.global_position = Vector3(20, 0.1, 106)
	car.rotation.y = 0.0
	car.speed = 8.0
	key("move_forward", true)
	await during(9.0, 6, "sinks")
	key("move_forward", false)
	await press(KEY_E)
	await during(3.0, 3, "out")
	told("sinking")

func _night() -> void:
	clock.hour = 22.5
	await put(Vector3(6.2, 0.1, 40), 0.0)
	key("move_forward", true)
	await during(2.4, 2, "walks at night")
	key("move_forward", false)
	await _drives("sedan", "night")
	clock.hour = 10.5

func _coach() -> void:
	var r: Node = g.rides
	var bus := {}
	for c: Dictionary in g.world.traffic.cars:
		if c["bus"]:
			bus = c
	if bus.is_empty():
		print("SHOT no bus")
		return
	r._board(bus, "bus")
	await during(8.0, 6, "coach")
	told("coach")

func _race() -> void:
	g.sport.race()
	await wait(0.8)
	await shoot("question")
	await press(KEY_1)
	await during(5.0, 4, "race begins")
	key("move_forward", true)
	key("run", true)
	await during(3.0, 2, "race")
	key("run", false)
	key("move_forward", false)
	told("race")

func _crowd() -> void:
	# Through the market with the mouse going round, as somebody plays.
	await put(Vector3(46, 0.1, 14), -PI / 2)
	key("move_forward", true)
	for i in 8:
		for k in 25:
			p.spring_arm.by_hand(Vector2(0.03 * sin(i * 1.7), 0.002 * cos(i)))
			await process_frame
		await shoot("market %d %.2f" % [i, p.spring_arm.shown])
	key("move_forward", false)
	told("market by hand")

func _stairs() -> void:
	await put(Vector3(-1.2, 0.1, -20))
	key("move_forward", true)
	for i in 8:
		p.spring_arm.by_hand(Vector2(0.4, 0))
		await during(0.7, 1, "house %.2f" % p.spring_arm.shown)
	key("move_forward", false)
	told("house")

func _own() -> void:
	# The views that wudu, Qur'an and prayer ask for themselves.
	await put(Vector3(-20, 0.1, -13))
	g._wudu()
	await during(5.0, 4, "wudu")
	print("SHOT asked ", p.spring_arm.asked.keys(), " busy ", g.busy)
	told("wudu")

func _probe() -> void:
	await put(Vector3(-198.49, 4.45, -115.9), 0.35)
	key("move_forward", true)
	var a: Node = p.spring_arm
	for i in 26:
		if i == 9: key("move_forward", false)
		await wait(0.2)
		print("SHOT at ", p.global_position, " pivot ", a.global_position, " cam ", a.cam.global_position, " shown ", a.shown, " side ", a.side, " apart ", a._apart, " in ", p.indoors, " froz ", p.frozen, " view ", a.name_now, " own ", a._own.size(), "/", a._spared.size(), " mask ", p.collision_layer)
		if i > 1 and i % 2 == 0: await shoot("probe")
