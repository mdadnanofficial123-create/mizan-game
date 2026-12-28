extends SceneTree
## Films any movement as a sheet of pictures, and measures how far planted feet slide.
## Env: SHOT_DIR, CASE (wudu, wudu_f, basin, feet, ...). godot --path godot_project --resolution 480x480 --fixed-fps 30 -s tests/film.gd

var cam: Camera3D
var g: Node
var p: CharacterBody3D
var shots: Array[Image] = []
var size := 200

func snap(from: Vector3, at: Vector3) -> void:
	cam.global_position = from
	cam.look_at(at)
	cam.reset_physics_interpolation()
	await process_frame
	await process_frame
	var img := root.get_texture().get_image()
	img.resize(size, size, Image.INTERPOLATE_LANCZOS)
	img.convert(Image.FORMAT_RGB8)
	shots.append(img)

func save(name: String, wide: int) -> void:
	var rows := ceili(shots.size() / float(wide))
	var all := Image.create(size * wide, size * rows, false, Image.FORMAT_RGB8)
	for i in shots.size():
		all.blit_rect(shots[i], Rect2i(0, 0, size, size), Vector2i(size * (i % wide), size * (i / wide)))
	all.save_png(OS.get_environment("SHOT_DIR") + "/film_%s.png" % name)
	shots.clear()

func frames(n: int) -> void:
	for i in n:
		await process_frame

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	var which := OS.get_environment("CASE")
	gs.save_path = "user://test_film_%s.json" % which
	var who := "girl" if which.ends_with("_f") else "boy"
	gs.new_life({"gender": who})
	gs.start_exploring(who)
	change_scene_to_file("res://scenes/courtyard.tscn")
	await frames(40)
	g = current_scene
	p = g.player
	g.hud.visible = OS.has_environment("HUD")
	g.city.director.gap = 1e9
	root.get_node("PrayerClock").running = false
	root.get_node("PrayerClock").hour = 10.0
	cam = Camera3D.new()
	cam.fov = 40
	root.add_child(cam)
	cam.make_current()
	match which:
		"wudu", "wudu_f": await wudu(false, which)
		"basin", "basin_f": await wudu(true, which)
		"feet": await feet()
		_: await call(which)
	quit()

func wudu(home: bool, name: String) -> void:
	var W: GDScript = load("res://scripts/wudu.gd")
	root.get_node("GameState").steps["wudu_seen"] = true
	p.global_position = Vector3(8, 0.1, -13) if not home else g.world.home_tap["seat"] + Vector3(0, 0.1, 0.6)
	await frames(10)
	W.perform(g, home)
	await frames(16)
	cam.make_current()
	for i in 32:
		await frames(20)
		p.get_node("SpringArm3D/Camera3D").make_current()
		if i % 2 == 0:
			await frames(2)
			var img := root.get_texture().get_image()
			img.resize(size, size, Image.INTERPOLATE_LANCZOS)
			img.convert(Image.FORMAT_RGB8)
			shots.append(img)
		else:
			cam.make_current()
			var yaw: float = p.model.global_rotation.y + float(OS.get_environment("YAW") if OS.has_environment("YAW") else "2.6")
			var at := p.global_position + Vector3(0, 0.7, 0)
			await snap(at + Vector3(sin(yaw) * 1.5, 0.75, cos(yaw) * 1.5), at)
	p.get_node("SpringArm3D/Camera3D").make_current()
	print("seat ", W._tap(g, home)["seat"], " player ", p.global_position)
	save(name, 8)

## Walks at every pace. A foot that is on the ground must not move over it.
func feet() -> void:
	var sk: Skeleton3D = p.Look.skeleton_of(p.model)
	for pace: Array in [["walk", false, false], ["run", true, false], ["crouch", false, true]]:
		p.global_position = Vector3(-7, 0.05, 5)
		p.yaw = -PI / 2
		p.model.rotation.y = PI / 2
		await frames(10)
		if pace[2]:
			Input.action_press("crouch")
		Input.action_press("move_forward")
		if pace[1]:
			Input.action_press("run")
		await frames(30)
		var last := {}
		var slip := 0.0
		var steps := 0
		var low := 99.0
		for i in 60:
			await process_frame
			var t: Transform3D = p.get_global_transform_interpolated() * p.model.transform
			for bone: String in ["toes.L", "toes.R"]:
				var at: Vector3 = t * p.model.global_transform.affine_inverse() * sk.global_transform * sk.get_bone_global_pose(sk.find_bone(bone)).origin
				low = minf(low, at.y)
				if last.has(bone) and at.y < 0.045 and last[bone].y < 0.045:
					slip += Vector2(at.x - last[bone].x, at.z - last[bone].z).length()
					steps += 1
				last[bone] = at
		print("FEET %s: speed %.2f, slides %.2f m/s while planted (%d), lowest toe %.3f" % [pace[0], Vector2(p.velocity.x, p.velocity.z).length(), slip * 30.0 / maxi(1, steps), steps, low])
		for i in 8:
			await frames(2)
			var at := p.global_position + Vector3(0, 0.85, 0)
			await snap(at + Vector3(0.3, 0.05, 2.7), at)
		Input.action_release("move_forward")
		Input.action_release("run")
		Input.action_release("crouch")
		await frames(20)
	save("feet", 8)

## Each pose of wudu, close by, from two sides.
func washing() -> void:
	var P: GDScript = load("res://scripts/world/postures.gd")
	var tap: Dictionary = g.world.home_tap
	size = 266
	p.set_frozen(true)
	p.global_position = tap["seat"] + Vector3(0, P.seated("bench", tap["high"], p.tall)[1], 0)
	p.model.rotation.y = tap["yaw"]
	await frames(5)
	for id: String in ["w_hands", "w_mouth", "w_nose", "w_face", "w_right", "w_right_up", "w_left", "w_head", "w_head_back", "w_ears", "w_foot_right", "w_foot_left"]:
		P.take(p.model, P.on_seat(id, tap["high"], p.tall), 0.02)
		await frames(3)
		for turn: float in [0.55, -1.5]:
			var yaw: float = tap["yaw"] + turn
			var at := p.global_position + Vector3(0, 0.62, 0)
			await snap(at + Vector3(sin(yaw), 0.18, cos(yaw)) * (1.25 if turn > 0 else 1.7), at)
	save("washing", 6)

## Standing still, starting, stopping, turning and a kerb.
func stops() -> void:
	p.global_position = Vector3(-7, 0.05, 5)
	p.yaw = -PI / 2
	p.model.rotation.y = PI / 2
	await frames(20)
	var look := func(k: float) -> void:
		var at := p.global_position + Vector3(0, 0.85, 0)
		await snap(at + Vector3(0.3, 0.05, 2.7), at)
	for i in 8:
		if i == 1:
			Input.action_press("move_forward")
		await look.call(0.0)
	await frames(20)
	Input.action_release("move_forward")
	for i in 8:
		await look.call(0.0)
	p.yaw = PI / 2
	Input.action_press("move_forward")
	for i in 8:
		await look.call(0.0)
	Input.action_release("move_forward")
	# Standing with one foot on the kerb.
	var sp := p.get_world_3d().direct_space_state
	for z in range(0, 200):
		var a := Vector3(-7, 1, 5 + z * 0.05)
		var q := PhysicsRayQueryParameters3D.create(a, a + Vector3(0, -2, 0), 1)
		var q2 := PhysicsRayQueryParameters3D.create(a + Vector3(0, 0, 0.05), a + Vector3(0, -2, 0.05), 1)
		var h := sp.intersect_ray(q)
		var h2 := sp.intersect_ray(q2)
		if h and h2 and absf(h["position"].y - h2["position"].y) > 0.05 and absf(h["position"].y - h2["position"].y) < 0.3:
			p.global_position = Vector3(-7, maxf(h["position"].y, h2["position"].y) + 0.03, h2["position"].z)
			break
	await frames(40)
	for i in 8:
		var at := p.global_position + Vector3(0, 0.6, 0)
		await snap(at + Vector3(sin(i * 0.8), 0.1, cos(i * 0.8)) * 2.2, at)
	save("stops", 8)

## Every clip, one to a row, seen half from the front. CLIPS: names with commas between.
func clips() -> void:
	p.global_position = Vector3(-20, 0.1, 22)
	await frames(20)
	p.set_frozen(true)
	size = 180
	for id: String in OS.get_environment("CLIPS").split(","):
		p.model.rotation.y = 0.0
		var a: Animation = p.anim.get_animation(id)
		var at := p.global_position + Vector3(0, 0.8, 0)
		for i in 9:
			p.anim.play(id, 0.0)
			p.anim.seek(a.length * i / 8.0 * 0.999, true)
			p.anim.pause()
			await snap(at + Vector3(2.0, 0.25, 2.0), at)
	save(OS.get_environment("CLIPS").split(",")[0], 9)

## The whole of one prayer in order, then sitting, driving, cycling and swimming poses.
func salah() -> void:
	var P: GDScript = load("res://scripts/world/postures.gd")
	p.global_position = Vector3(-20, 0.1, 22)
	await frames(20)
	p.set_frozen(true)
	size = 180
	p.model.rotation.y = 0.0
	var at := p.global_position + Vector3(0, 0.75, 0)
	for id: String in ["takbir", "qiyam", "ruku", "stand", "sujud", "sit", "sujud", "tashahhud", "stand"]:
		P.apply(p.model, id, 0.9)
		for i in 9:
			await frames(1)
			await snap(at + Vector3(2.4, 0.25, 1.3), at)
	save("salah", 9)

## Falls, meals and a burning car. Prints what the body and the car say.
func hurt() -> void:
	var c: Node = g.city
	p.global_position = Vector3(-14, 0.1, 5.2)
	await frames(20)
	size = 200
	var side := func() -> void:
		var at := p.global_position + Vector3(0, 0.6, 0)
		await snap(at + Vector3(0.6, 0.5, 3.6), at)
	p.model.rotation.y = PI / 2
	p.velocity = Vector3(5, 0, 0)
	c.body.throw(Vector3(0, 1.6, 1.5), 0.9, true)
	for i in 16:
		await frames(4)
		await side.call()
	await frames(50)
	p.model.rotation.y = -PI / 2
	c.impact.hit_player(Vector3(1, 0, 0), 7.0)
	for i in 16:
		await frames(5)
		await side.call()
	print("FACT health ", c.body.health, " down ", p.down)
	await frames(80)
	p.model.rotation.y = 0.4
	for id: String in ["sandwich", "water_bottle"]:
		c.meals.have(id, c.bag.items[id])
		for i in 16:
			await frames(6 if id == "sandwich" else 5)
			var at := p.global_position + Vector3(0, 1.3, 0)
			await snap(at + Vector3(0.9, 0.12, 1.25), at)
		await frames(60)
	save("hurt", 8)

func crash() -> void:
	size = 300
	var c: CharacterBody3D = g.rides.car
	var n: Node3D = g.crowd.strangers.filter(func(x: Node3D) -> bool: return x.visible and not g.actions.is_child(x))[0]
	c.global_position = Vector3(-14, 0.02, 3)
	c.rotation.y = PI / 2
	g.rides._drive()
	await frames(5)
	c.speed = 9.0
	n.busy = true
	n.route = []
	n.global_position = Vector3(-7, 0.02, 3)
	n.rest_pose = ""
	n.anim.play("idle")
	Input.action_press("move_forward")
	for i in 8:
		await frames(4)
		var at := c.global_position + Vector3(1.5, 0.8, 0)
		await snap(at + Vector3(1.0, 1.6, 7.0), at)
	Input.action_release("move_forward")
	c.speed = 0.0
	print("FACT case ", g.city.impact.case.keys(), " health ", g.city.body.health)
	for i in 5:
		c.hit_at = c.to_global(Vector3([0.5, -0.4, 0.0, 0.8, -0.8][i], 0.75, [2.1, 2.1, -2.1, 0.8, 1.9][i]))
		c.state["dents"] = 20.0 + i * 14
		c.crashed.emit(8.0)
		await frames(8)
		var at := c.global_position + Vector3(0, 0.8, 0)
		await snap(at + Vector3(3.6, 1.6, 3.2), at)
	g.city.wreck.ignite(c)
	for i in 3:
		await frames(25)
		var at := c.global_position + Vector3(0, 1.0, 0)
		await snap(at + Vector3(4.6, 1.8, 3.8), at)
	g.rides._stop_driving()
	g.city.wreck.known[c]["burning"] = 0.05
	for i in 8:
		await frames(5 if i < 5 else 25)
		var at := c.global_position + Vector3(0, 1.0, 0)
		await snap(at + Vector3(5.0, 2.0, 3.6), at)
	print("FACT burnt ", c.state["burnt"], " health ", g.city.body.health)
	save("crash", 8)

## Sparring with the coach, and the bag.
func spar() -> void:
	size = 260
	var gym: Node = g.city.gym
	print("FACT gym at ", gym.mid)
	gym.begin(6)
	await frames(20)
	var look := func() -> void:
		var at: Vector3 = (p.global_position + gym.coach.global_position) / 2 + Vector3(0, 0.95, 0)
		await snap(at + Vector3(3.4, 0.35, 0.6), at)
	for i in 24:
		if i % 4 == 0 and i < 12 and g.fight.cool <= 0.0:
			g.fight._hit("strike")
		await frames(3)
		await look.call()
	Input.action_press("block")
	for i in 8:
		await frames(9)
		await look.call()
	Input.action_release("block")
	print("FACT heat ", g.fight.heat, " health ", g.city.body.health, " stamina ", g.city.body.stamina)
	g.fight._end("left")
	p.global_position = gym.bag.global_position * Vector3(1, 0, 1) + Vector3(-0.95, 0.1, 0)
	p.model.rotation.y = PI / 2
	await frames(8)
	for i in 8:
		if i in [1, 3, 5]:
			g.fight.cool = 0.0
			g.fight._hit("strike")
		await frames(7)
		await snap(p.global_position + Vector3(0.6, 1.5, 4.2), p.global_position + Vector3(0.6, 1.3, 0))
	print("FACT blows ", gym.blows)
	save("spar", 8)

## Marks on the skin, somebody dying, and the ground under them.
func harm() -> void:
	size = 300
	var h: Node = g.city.harm
	p.global_position = g.world.venues["hospital"]["door"] + Vector3(6, 0.1, 4)
	await frames(80)
	var n: Node3D = g.crowd.strangers.filter(func(o: Node3D) -> bool: return o.get_meta("type") == "man" and not o.has_meta("post"))[0]
	n.route = []
	n.crossing = null
	n.visible = true
	n.global_position = p.global_position + Vector3(1.6, 0, 0)
	n.busy = true
	n.play("idle")
	var face := func(o: Node3D, back := 0.75) -> void:
		var head: Vector3 = o.global_position + Vector3(0, o.tall * 0.9, 0)
		var out: Vector3 = o.model.global_basis.z.normalized()
		await snap(head + out * back + Vector3(0.12, 0.02, 0), head)
	await face.call(n)
	h.hurt(n, 20.0, "brow_l", 0.6)
	h.hurt(n, 10.0, "cheek_r", -0.9)
	await frames(8)
	await face.call(n)
	h.hurt(n, 15.0, "nose", 0.9)
	h.hurt(n, 5.0, "lip", 0.5)
	await frames(8)
	await face.call(n)
	await face.call(n, 2.6)
	g.city.body.hurt(9.0, "a blow")
	g.city.body.hurt(9.0, "a blow")
	g.city.body.hurt(20.0, "a car")
	await frames(20)
	await face.call(p)
	await face.call(p, 2.8)
	h.wash()
	await frames(5)
	await face.call(p)
	print("FACT hp ", h.health(n), " marks ", h.mine)
	h.hurt(n, 90.0, "chest", 0.9)
	print("FACT dying ", not h.dying.is_empty())
	for i in 4:
		await frames(28)
		await snap(n.global_position + Vector3(1.6, 1.7, 2.6), n.global_position + Vector3(0, 0.2, 0))
	h.die(n, "fight", true)
	for i in 4:
		await frames(110)
		await snap(n.global_position + Vector3(1.6, 1.7, 2.6), n.global_position + Vector3(0, 0.2, 0))
	print("FACT dead ", h.dead, " chase ", h.chase, " wanted ", gs().city.get("wanted"))
	save("harm", 5)

## Phone, swimming, ladder, bicycle and motorbike from the side.
func active() -> void:
	size = 260
	await frames(70)
	p.global_position = Vector3(-12, 0.1, -4.4)
	await frames(10)
	var side := func(far := 2.2, up := 0.9, to := 0.0) -> void:
		var f: Vector3 = p.model.global_basis.z
		f.y = 0.0
		f = f.normalized() if f.length() > 0.1 else Vector3.FORWARD
		var at: Vector3 = p.global_position + Vector3(0, up, 0)
		await snap(at + f.rotated(Vector3.UP, to) * far + Vector3(0, 0.35, 0), at)
	p.set_frozen(true)
	g.city.phone.take_out()
	for i in 4:
		await frames(8)
		await side.call(1.5, 1.25, 0.5)
	g.city.phone.take_out("phone_shoot")
	await frames(20)
	await side.call(1.5, 1.3, 0.6)
	g.city.phone.take_out("phone_ear")
	await frames(20)
	await side.call(1.5, 1.3, -0.6)
	g.city.phone.put_away()
	await frames(9)
	await side.call(1.8, 1.0, 0.4)
	await frames(16)
	await side.call(1.8, 1.0, 0.4)
	# Water.
	p.set_frozen(false)
	p.global_position = Vector3(-20, -0.5, 118)
	await frames(30)
	for i in 6:
		await frames(5)
		await side.call(2.6, 1.1, 1.2)
	p.yaw = PI / 2
	Input.action_press("move_forward")
	await frames(45)
	for i in 9:
		await frames(6)
		await side.call(3.0, 1.3, PI / 2)
	Input.action_press("run")
	await frames(30)
	for i in 9:
		await frames(5)
		await side.call(3.0, 1.3, PI / 2)
	Input.action_release("run")
	Input.action_release("move_forward")
	# Ladder.
	p.global_position = Vector3(-60, 0.1, 40)
	await frames(5)
	p.use_ladder(g.world.ladders[0])
	Input.action_press("move_forward")
	await frames(12)
	for i in 8:
		await frames(4)
		await side.call(2.4, 1.0, 2.1)
	Input.action_release("move_forward")
	await frames(6)
	p.global_position = Vector3(0, 0.1, 5)
	p.ladder = {}
	await frames(4)
	await g.rides.ride_bike()
	p.global_position = Vector3(1, 0.1, 20)
	Input.action_press("move_forward")
	await frames(20)
	for i in 8:
		await frames(4)
		await side.call(2.4, 0.8, PI / 2)
	Input.action_release("move_forward")
	g.rides.leave_bike()
	var c: CharacterBody3D = g.rides.new_car(g.city.garage.new_state("motorbike", "7a2f34"))
	c.global_position = Vector3(1.5, 0.05, 26)
	await frames(4)
	g.rides.car = c
	g.rides._drive()
	await frames(30)
	for to: float in [PI / 2, 0.6, 2.6]:
		await side.call(2.6, 0.8, to)
	save("active", 9)

## Homes and new shops from outside and inside.
func homes() -> void:
	size = 380
	var w: Node3D = g.world
	for id: String in ["home_west_0", "home_old_1_1", "home_flat_54", "home_west_2"]:
		var h: Dictionary = w.homes[id]
		p.global_position = h["door"] + Vector3(0, 0.1, 0)
		await frames(50)
		var out: Vector3 = (h["door"] - h["in"]).normalized()
		await snap(h["door"] + out * 9.0 + out.cross(Vector3.UP) * 5.0 + Vector3(0, 3.5, 0), h["door"] + Vector3(0, 2.0, 0))
		p.global_position = h["in"] + Vector3(0, 0.1, 0)
		g.city.homes.guest = id
		await frames(20)
		await snap(h["in"] + Vector3(0, 2.2, 0) + out * 0.6 + out.cross(Vector3.UP) * -0.8, h["host"] - out * 1.5 + Vector3(0, 0.6, 0))
		await snap(h["host"] + Vector3(0, 2.3, 0) + out * 0.5, h["door"] - out * 4.0 + out.cross(Vector3.UP) * 1.5)
		await snap(h["chest"] + Vector3(0, 2.3, 0) + out * 2.0, h["chest"] - out * 0.6 + out.cross(Vector3.UP) * 1.5 + Vector3(0, 0.3, 0))
	for id: String in ["lamps", "soap", "hospital", "copper"]:
		var v: Dictionary = w.venues[id]
		p.global_position = v["at"] + Vector3(0, 0.1, 0)
		await frames(25)
		var out: Vector3 = (v["door"] - v["at"]).normalized()
		await snap(v["door"] - out * 2.3 + Vector3(0, 2.3, 0), v["at"] - out * 1.5 + Vector3(0, 0.8, 0))
	save("homes", 4)

## Railway, stations, airport, aeroplanes, boats and the new vehicles.
func travel() -> void:
	size = 420
	var c: Node = g.city
	var go := func(at: Vector3, eye: Vector3, to: Vector3, n := 25) -> void:
		p.global_position = at
		await frames(n)
		await snap(eye, to)
	var s: Dictionary = g.world.rail[0]
	c.trains._bring(s)
	await go.call(s["out"], s["out"] + Vector3(14, 5, 12), s["out"] + Vector3(0, 1, -2), 60)
	await go.call(s["out"], s["out"] + Vector3(2, 1.8, 3), s["out"] + Vector3(-4, 1.5, -6), 5)
	c.trains._board(c.trains.here(s))
	await frames(30)
	var mid: Node3D = c.trains.riding["cars"][1]
	await snap(mid.global_transform * Vector3(0.9, 2.2, 3.0), mid.global_transform * Vector3(-0.8, 1.2, 0.8))
	await snap(mid.global_transform * Vector3(6, 2.4, 9.0), mid.global_transform * Vector3(0, 1.4, 2))
	await c.trains._alight(g.world.rail[2])
	await go.call(Vector3(-214, 0.1, 224), Vector3(-206, 6, 236), Vector3(-226, 1, 218))
	await go.call(Vector3(-238, 0.1, 220), Vector3(-226, 7, 204), Vector3(-252, 3, 224))
	await go.call(Vector3(-272, 0.1, 230), Vector3(-262, 9, 190), Vector3(-290, 1, 226))
	await go.call(Airport_SMALL + Vector3(4, 0, 3), Airport_SMALL + Vector3(-7, 2.6, 7), Airport_SMALL + Vector3(0, 1, 0))
	await go.call(Vector3(-240, 0.1, 220), Vector3(-243.4, 2.4, 220), Vector3(-256, 1, 220))
	c.flights._begin("lesson")
	await frames(60)
	var f: Node = c.flights
	for i in 260:
		await physics_frame
		f._fly(0.033, Vector2(0, -1) if f.speed < 24.0 else Vector2(0.0 if f.small.position.y < 40.0 else 0.6, 0.8), false)
		if i in [60, 200, 259]:
			var sm: Node3D = f.small
			print("FACT plane ", i, " ", sm.position.round(), " v ", f.speed)
			await snap(sm.position - sm.basis.z * 11.0 + Vector3(3, 4, 0), sm.position + Vector3(0, 1, 0))
	f.small.position = Vector3(-60, 130, 150)
	await snap(Vector3(-60, 140, 165), Vector3(-60, 90, 60))
	await f.finish()
	c.boats._board(c.boats.boats[0])
	Input.action_press("move_forward")
	await frames(70)
	var b: Node3D = c.boats.boats[0]["node"]
	await snap(b.global_position + b.basis.x * 4.0 + b.basis.z * 1.0 + Vector3(0, 1.8, 0), b.global_position + Vector3(0, 0.6, 0))
	await snap(b.global_position - b.basis.z * 6.0 + Vector3(0, 2.4, 0), b.global_position + Vector3(0, 0.6, 0))
	Input.action_release("move_forward")
	c.boats._leave()
	p.global_position = Vector3(1, 0.1, 30)
	var i := 0
	for k: String in ["scooter", "quad", "tuktuk", "truck", "sport"]:
		var car: CharacterBody3D = g.rides.new_car(c.garage.new_state(k, ["2f7d6b", "c98a2e", "2f7d6b", "33506e", "c23b2e"][i]))
		car.global_position = Vector3(-8.0 + i * 3.6, 0.05, 24)
		car.rotation.y = 0.5
		i += 1
	await frames(20)
	await snap(Vector3(0, 3.4, 34), Vector3(0, 0.6, 24))
	for k in [1, 2]:
		g.rides.car = g.rides.fleet[k]
		g.rides._drive()
		await frames(25)
		var q: Node3D = g.rides.car
		await snap(q.global_position + q.basis.x * 2.6 + q.basis.z * 1.0 + Vector3(0, 1.5, 0), q.global_position + Vector3(0, 0.8, 0))
		g.rides._stop_driving()
		await frames(5)
	save("travel", 5)

## Taking hold of somebody, and things swung as weapons.
func brawl() -> void:
	size = 300
	p.global_position = Vector3(1, 0.1, 30)
	p.yaw = PI
	p.model.rotation.y = 0.0
	var n: Node3D = g.crowd.strangers.filter(func(o: Node3D) -> bool: return o.get_meta("type") == "man" and not o.has_meta("post"))[0]
	var place := func(back := false) -> void:
		n.busy = true
		n.route = []
		n.visible = true
		n.global_position = p.global_position + Vector3(0, 0, 0.8)
		n.rotation.y = 0.0 if back else PI
		n.reset_physics_interpolation()
	var look := func(side := 1.0) -> void:
		var mid: Vector3 = (p.global_position + n.global_position) / 2.0 + Vector3(0, 1.0, 0)
		await snap(mid + Vector3(3.0 * side, 0.5, 0.5), mid)
	var gr: Node = g.city.grapple
	place.call()
	await frames(6)
	gr.seize(n)
	gr.how = "front"
	await frames(22)
	await look.call()
	await look.call(-1.0)
	gr.blow()
	for i in 4:
		await frames(3)
		await look.call()
	gr.grip = 1.0
	gr.cool = 0.0
	await frames(20)
	gr.throw()
	for i in 6:
		await frames(4)
		await look.call()
	g.fight.drop()
	await frames(120)
	place.call(true)
	await frames(6)
	gr.seize(n)
	gr.how = "back"
	await frames(24)
	await look.call()
	await look.call(-1.0)
	g.city.harm.list[g.actions.id_of(n)]["hp"] = 14.0
	gr.warned = true
	await frames(24)
	await look.call()
	gr._drop(true)
	g.fight.drop()
	g.city.harm.list.clear()
	p.global_position = Vector3(1, 0.1, 34)
	for id: String in ["pipe", "stick", "bat", "pan", "umbrella", "spade"]:
		g.city.bag.add(id)
		g.city.arms.take_up(id)
		await frames(16)
		await snap(p.global_position + Vector3(-1.7, 1.3, 1.4), p.global_position + Vector3(0, 0.95, 0))
	g.city.arms.take_up("pipe")
	place.call()
	g.fight._engage(n, true, 3)
	p.act("swing_a")
	for i in 5:
		await frames(3)
		await look.call(-1.0)
	await frames(20)
	p.act("swing_b")
	for i in 4:
		await frames(3)
		await look.call(-1.0)
	g.fight.drop()
	p.set_frozen(true)
	for k: String in ["swing_a", "swing_b"]:
		p.anim.play(k, 0.0)
		p.anim.seek(0.3, true)
		p.anim.speed_scale = 0.0
		await frames(4)
		var tip: Vector3 = p.model.global_basis.inverse() * g.city.arms.shown.get_child(0).global_basis.y
		print("FACT ", k, " the thing points ", tip.snapped(Vector3.ONE * 0.01))
		await snap(p.global_position + Vector3(-2.6, 1.5, 0.6), p.global_position + Vector3(0, 1.1, 0.3))
	p.anim.speed_scale = 1.0
	g.city.arms.put_away()
	for k: String in ["hands_up", "cuffed"]:
		p.anim.play(k, 0.1)
		await frames(20)
		await snap(p.global_position + Vector3(1.2, 1.4, 2.6), p.global_position + Vector3(0, 0.95, 0))
		await snap(p.global_position + Vector3(-1.4, 1.4, -2.4), p.global_position + Vector3(0, 0.95, 0))
	place.call(true)
	n.global_position = p.global_position + Vector3(0, 0, 0.62)
	n.anim.play("cuffed", 0.1)
	p.anim.play("cuffing", 0.1)
	await frames(24)
	await look.call(-1.0)
	save("brawl", 6)

## Up a ladder and over its top, down again, and over a low wall.
func climbing() -> void:
	size = 300
	await frames(60)
	var l: Dictionary = g.world.ladders[0]
	var out: Vector3 = l["out"]
	var shot := func() -> void:
		var at: Vector3 = p.global_position + Vector3(0, 0.9, 0)
		await snap(at + out.cross(Vector3.UP) * 3.0 - out * 1.2 + Vector3(0, 0.6, 0), at)
	p.global_position = l["foot"] - out * 0.7 + Vector3(0, 0.1, 0)
	await frames(10)
	p.use_ladder(l)
	for i in 3:
		await frames(4)
		await shot.call()
	Input.action_press("move_forward")
	await frames(24)
	for i in 4:
		await frames(5)
		await shot.call()
	while not p.ladder.is_empty():
		await frames(1)
	for i in 9:
		await shot.call()
		await frames(4)
	Input.action_release("move_forward")
	await frames(20)
	p.use_ladder(l)
	for i in 4:
		await frames(4)
		await shot.call()
	p.ladder = {}
	Kit_box(Vector3(20, 0, 60), Vector3(4, 1.0, 1.4))
	p.global_position = Vector3(20, 0.1, 58.7)
	p.model.rotation.y = 0.0
	out = Vector3(0, 0, 1)
	await frames(20)
	print("FACT mantle ", p.mantle())
	for i in 8:
		await shot.call()
		await frames(4)
	save("climbing", 7)

func Kit_box(at: Vector3, box: Vector3) -> void:
	load("res://scripts/world/kit.gd").box(g.world, box, at + Vector3(0, box.y / 2.0, 0), load("res://scripts/world/kit.gd").mat(Color("a39e93")), true)

const Airport_SMALL := Vector3(-282, 0, 262)

func gs() -> Node:
	return root.get_node("GameState")
