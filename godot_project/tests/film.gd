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
	c.body.slip()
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
