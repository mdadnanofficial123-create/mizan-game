extends SceneTree
## Film strips and measures of getting into and out of vehicles, and of the people at the wheels.
## Env: SHOT_DIR, KINDS (kinds of data/vehicles.json), DO (ways, drivers, hands), BODY (boy or girl), VIEW (side the camera stands on, 1 or -1)
## godot --path godot_project --resolution 640x480 --fixed-fps 60 -s ../tools/run/pictures/seats.gd
## Prints JUMP for every moment hips or feet move more than a body can from one picture to the next.

const Rig := preload("res://scripts/world/rig.gd")
const Look := preload("res://scripts/world/character_look.gd")
const W := 200
const H := 240
var g: Node
var cam: Camera3D
var cells: Array[Image] = []
var track: Array[Dictionary] = []
var probe := {}

func shot() -> void:
	if DisplayServer.get_name() == "headless":  # Then it only measures.
		return
	var im := root.get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	var w := im.get_height() * W / H
	im = im.get_region(Rect2i((im.get_width() - w) / 2, 0, w, im.get_height()))
	im.resize(W, H)
	cells.append(im)

func seen() -> void:
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw

func sheet(name: String, across: int) -> void:
	if cells.is_empty():
		return
	var all := Image.create(W * across, H * ceili(cells.size() / float(across)), false, Image.FORMAT_RGB8)
	for i in cells.size():
		all.blit_rect(cells[i], Rect2i(0, 0, W, H), Vector2i(i % across * W, i / across * H))
	all.save_jpg("%s/%s.jpg" % [OS.get_environment("SHOT_DIR"), name], 0.85)
	cells.clear()

func listen(sk: Skeleton3D) -> void:
	sk.skeleton_updated.connect(func() -> void:
		var t := sk.get_global_transform_interpolated()
		for b: String in ["hips", "foot.L", "foot.R", "hand.L", "hand.R", "head"]:
			probe[b] = t * sk.get_bone_global_pose(sk.find_bone(b)).origin)

func measure(name: String) -> void:
	var worst := {}
	for i in range(2, track.size()):
		for b: String in ["hips", "foot.L", "foot.R", "head"]:
			var v: Vector3 = track[i][b] - track[i - 1][b]
			var u: Vector3 = track[i - 1][b] - track[i - 2][b]
			var jerk := (v - u).length()
			if jerk > float(worst.get(b, [0.0])[0]):
				worst[b] = [jerk, i, track[i]["say"]]
			if jerk > 0.035:
				print("JUMP %s %s frame %d %s: %.1f cm" % [name, b, i, track[i]["say"], jerk * 100])
	for b: String in worst:
		print("WORST %s %s %.1f cm at frame %d %s of %d" % [name, b, worst[b][0] * 100, worst[b][1], worst[b][2], track.size()])

func follow(name: String, act: Callable, view: Callable, every: int, most: int) -> void:
	track.clear()
	var state := [false]
	var run := func() -> void:
		await act.call()
		state[0] = true
	run.call()
	var after := 0
	for i in most:
		await process_frame
		if not probe.is_empty():
			var one := probe.duplicate()
			var a: AnimationPlayer = g.player.anim
			one["say"] = "%s %.2f %s" % [a.current_animation, a.current_animation_position if a.is_playing() else 0.0, g.rides.mode]
			track.append(one)
		if i % every == 0:
			var v: Array = view.call()
			cam.global_position = v[0]
			cam.look_at(v[1])
			await seen()
			shot()
		if state[0]:
			after += 1
			if after > 30:
				break
	measure(name)
	if OS.has_environment("TRACE"):  # The last second and a half, step by step.
		for i in range(maxi(1, track.size() - 90), track.size(), 3):
			var o: Dictionary = track[i]
			print("SAY %s %d %s hips %s L %s R %s" % [name, i, o["say"], o["hips"], o["foot.L"], o["foot.R"]])

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_seats_%d.json" % OS.get_process_id()
	var who := OS.get_environment("BODY") if OS.has_environment("BODY") else "boy"
	gs.new_life({"gender": who})
	gs.start_exploring(who)
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(4.0).timeout
	g = current_scene
	g.city.director.gap = 1e9
	root.get_node("PrayerClock").running = false
	root.get_node("PrayerClock").hour = 10.0
	cam = Camera3D.new()
	cam.fov = 40
	root.add_child(cam)
	cam.make_current()
	listen(Look.skeleton_of(g.player.model))
	var kinds := OS.get_environment("KINDS").split(",")
	if OS.get_environment("DO") == "drivers":
		await drivers(kinds)
	elif OS.get_environment("DO") == "hands":
		await hands()
	else:
		for k in kinds:
			await ways(k)
	g.hud.visible = false
	quit()

func ways(kind: String) -> void:
	for o: Dictionary in g.world.traffic.cars.duplicate():
		g.world.traffic.remove_car(o)
	g.get_node("UI").visible = false
	var state: Dictionary = g.city.garage.new_state(kind, "4f7a8c", true)
	var c: CharacterBody3D = g.rides.new_car(state)
	c.global_position = Vector3(1.75, 0.02, 60)
	c.rotation.y = PI
	g.rides.car = c
	var bus: bool = c.spec["model"] == "bus"
	var m := -1.0 if bus else 1.0
	if OS.has_environment("VIEW"):
		m = float(OS.get_environment("VIEW"))
	g.player.global_position = c.to_global(Vector3(m * (float(c.spec["wide"]) + 1.2), 0.1, 2.0 if not bus else 4.0))
	await create_timer(0.6).timeout
	var seat: Vector3 = g.rides.Wheel.AT[c.spec["model"]][0]
	var view := func() -> Array:
		var at := c.to_global(Vector3(m * (float(c.spec["wide"]) * (0.6 if bus else 1.0)), 1.05, seat.z + 0.1))
		return [at + c.global_basis * Vector3(m * 4.4, 0.7, -1.8 if not bus else 0.5), at]
	await follow(kind + "_in", g.rides.get_in, view, 14, 700)
	print("MODE ", kind, " ", g.rides.mode)
	await create_timer(0.6).timeout
	await follow(kind + "_out", g.rides.get_out, view, 14, 700)
	print("MODE ", kind, " '", g.rides.mode, "' stands at ", c.to_local(g.player.global_position))
	sheet("ways_" + kind, 12)
	g.rides.fleet.erase(c)
	g.rides.car = g.rides.fleet[0]
	await create_timer(0.6).timeout
	c.queue_free()

func drivers(kinds: PackedStringArray) -> void:
	var t: Node = g.world.traffic
	g.get_node("UI").visible = false
	for k in kinds:
		for o: Dictionary in t.cars.duplicate():
			t.remove_car(o)
		var lane: Array = load("res://scripts/world/roads.gd").nearest_lane(Vector3(1.75, 0, 60))
		var c: Dictionary = t.add_car(k, Color("4f7a8c"), lane[0], lane[1], lane[2])
		c["dwell"] = 60.0
		c["v"] = 0.0
		var n: Node3D = c["node"]
		g.player.global_position = n.global_position + n.global_basis.x.normalized() * 5.0 + Vector3(0, 0.1, 0)
		await create_timer(1.0).timeout
		var d: Dictionary = g.city.drivers.of(n)
		print("SITS ", k, " ", d.get("type", "nobody"))
		var seat: Vector3 = g.rides.Wheel.AT[k][0]
		for off: Vector3 in [Vector3(2.0, 0.9, 1.7), Vector3(0.9, 0.75, 2.3), Vector3(-1.5, 0.75, 0.9), Vector3(1.9, 0.6, 0.1)]:
			var at := n.to_global(seat + Vector3(0, 0.45, 0.15))
			cam.global_position = n.to_global(seat + Vector3(0, 0.45, 0.15) + off)
			cam.look_at(at)
			for gl: Node in n.find_children("*glass*", "", true, false):
				gl.visible = false
			await process_frame
			await seen()
			shot()
	sheet("drivers", 8)

## The phone out, in use and away, a book, and both on a seat.
func hands() -> void:
	var p: CharacterBody3D = g.player
	g.get_node("UI").visible = false
	p.global_position = Vector3(-6, 0.05, 5)
	p.model.rotation.y = 0.0
	p.set_frozen(true)
	await create_timer(0.6).timeout
	var near := func(yaw: float, far: float) -> Callable: return func() -> Array:
		var at := p.global_position + Vector3(0, 1.12, 0)
		return [at + Vector3(sin(yaw), 0.30, cos(yaw)) * far, at]
	await follow("phone_out", func() -> void:
		g.city.phone.take_out()
		await create_timer(2.6).timeout, near.call(0.75, 2.4), 16, 400)
	await follow("phone_behind", func() -> void: await create_timer(0.3).timeout, func() -> Array: return [p.global_position + Vector3(-0.35, 1.9, -0.2), p.global_position + Vector3(0, 1.15, 0.3)], 12, 40)
	await follow("phone_away", func() -> void:
		await g.city.phone.put_away()
		await create_timer(1.0).timeout, near.call(0.75, 2.4), 14, 400)
	while cells.size() % 12:
		cells.append(Image.create(W, H, false, Image.FORMAT_RGB8))
	await follow("read", func() -> void: await g.city.phone.read(5.0), near.call(0.6, 2.2), 26, 500)
	await follow("read_near", func() -> void: await g.city.phone.read(1.5), func() -> Array: return [p.global_position + Vector3(-0.45, 1.95, -0.25), p.global_position + Vector3(0, 1.15, 0.35)], 12, 200)
	while cells.size() % 12:
		cells.append(Image.create(W, H, false, Image.FORMAT_RGB8))
	var s: Dictionary = g.world.seats[0]
	p.global_position = s["pos"] + Vector3(sin(s["yaw"]), 0, cos(s["yaw"])) * 0.9
	p.set_frozen(false)
	p.sit(s)
	await create_timer(1.4).timeout
	await follow("seat_phone", func() -> void:
		g.city.phone.take_out()
		await create_timer(1.2).timeout
		await g.city.phone.put_away(), near.call(s["yaw"] + 0.8, 2.3), 20, 300)
	await create_timer(0.5).timeout
	await follow("seat_read", func() -> void: await g.city.phone.read(2.0), near.call(s["yaw"] + 0.8, 2.3), 24, 300)
	sheet("hands", 12)
