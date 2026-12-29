extends SceneTree
## Vehicles that go over, from the back: a bend taken too fast and a slide into the kerb. Env: OUT (folder/name.jpg), KINDS.
## GOES: the largest hop of the model between two steps that its speed does not explain (cm), before, at and after the change to a loose body.
const W := 240
const H := 180
var g: Node
var cam: Camera3D
var cells := []
var rows := 0

func shot(on: Node3D) -> void:
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	im = im.get_region(Rect2i(160, 0, 960, 720))
	im.resize(W, H, Image.INTERPOLATE_LANCZOS)
	cells.append(im)

func press(action: String, how: bool) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = how
	Input.parse_input_event(e)

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_over_%d.json" % OS.get_process_id()
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(4.0).timeout
	g = current_scene
	g.city.director.gap = 1e9
	root.get_node("PrayerClock").running = false
	root.get_node("PrayerClock").hour = 10.0
	cam = Camera3D.new()
	cam.fov = 50
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	root.add_child(cam)
	g.get_node("UI").visible = false
	for o: Dictionary in g.world.traffic.cars.duplicate():
		g.world.traffic.remove_car(o)
	for k: String in (OS.get_environment("KINDS") if OS.has_environment("KINDS") else "truck:bend,van:bend,family:kerb,family:bend").split(","):
		await one(k.get_slice(":", 0), k.get_slice(":", 1))
	var all := Image.create(W * 8, H * ceili(cells.size() / 8.0), false, Image.FORMAT_RGB8)
	for i in cells.size():
		all.blit_rect(cells[i], Rect2i(0, 0, W, H), Vector2i(i % 8 * W, i / 8 * H))
	all.save_jpg(OS.get_environment("OUT"), 0.88)
	quit()

func one(kind: String, how: String) -> void:
	var r: Node = g.rides
	var c: CharacterBody3D = r.new_car(g.city.garage.new_state(kind, "4f7a8c", true))
	c.global_position = Vector3(0, 0.02, float(OS.get_environment("Z")) if OS.has_environment("Z") else 200.0)
	c.rotation.y = PI
	r.car = c
	g.player.global_position = c.global_position + Vector3(3, 0, 0)
	await create_timer(0.5).timeout
	r._drive()
	cam.make_current()
	c.speed = 21.0 if how == "bend" else 14.0
	press("move_left", how == "bend")
	press("move_forward", how == "bend")
	var was := Transform3D.IDENTITY
	var step := Vector3.INF
	var hop := [0.0, 0.0, 0.0]
	var began := -1
	var next := 0
	var most := 0.0
	for i in 420:
		await physics_frame
		if how == "kerb" and began < 0 and absf(c.tip) < 0.01:
			c.slip = 9.0
		var now: Transform3D = c.hull.global_transform
		most = maxf(most, absf(c.tip))
		if i > 2:
			var s := now.origin - was.origin
			if step != Vector3.INF:
				var part := 0 if not is_instance_valid(c.tumbling) else (1 if began < 0 or i - began < 3 else 2)
				hop[part] = maxf(hop[part], (s - step).length() * 100.0)
			step = s
		if OS.has_environment("TRACE") and absf(c.tip) > 0.4:
			print("SAY tip %.2f v %.2f speed %.1f slip %.1f moved %.2f" % [c.tip, c.tip_v, c.speed, c.slip, (now.origin - was.origin).length() * 60.0])
		if OS.has_environment("TRACE") and is_instance_valid(c.tumbling) and (began < 0 or i - began < 4):
			print("SAY ", i, " moved ", now.origin - was.origin, " body v ", c.tumbling.linear_velocity, " w ", c.tumbling.angular_velocity, " y ", now.origin.y, " roll ", now.basis.get_euler().z)
		if OS.has_environment("TRACE") and is_instance_valid(c.tumbling) and (began < 0 or i - began < 3):
			for k in c.tumbling.get_contact_count():
				print("SAY touches ", c.tumbling.get_colliding_bodies())
		was = now
		if is_instance_valid(c.tumbling) and began < 0:
			began = i
		if absf(c.tip) > 0.04 and next == 0 or next > 0 and i >= next and next < 420:
			next = i + 14
			var z := Basis(Vector3.UP, c.rotation.y)
			cam.global_position = c.global_position + z * Vector3(2.5, 2.0, -9.5)
			cam.look_at(c.global_position + Vector3(0, 0.9, 0))
			if cells.size() < (rows + 1) * 8:
				await shot(c)
		if OS.has_environment("TRACE") and began >= 0 and (i - began) % 15 == 0:
			print("SAY +", i - began, " loose ", is_instance_valid(c.tumbling), " over ", c.over, " roll %.2f y %.2f" % [now.basis.get_euler().z, now.origin.y], (" v %.1f w %.2f sleeping %s on %s" % [c.tumbling.linear_velocity.length(), c.tumbling.angular_velocity.length(), c.tumbling.sleeping, c.tumbling.get_colliding_bodies().map(func(o: Node) -> String: return str(o.get_parent().name) + "/" + str(o.name) + " " + str(o.global_position) + " " + str(o.get_meta_list()) + " " + str(o.collision_layer) + " " + str(o.get_children().map(func(k: Node) -> String: return k.get_class() + (" " + k.shape.get_class() + (str(k.shape.size) if k.shape is BoxShape3D else "") if k is CollisionShape3D else ""))).left(160) + " in " + str(o.get_parent().get_meta_list()) + str(o.get_parent().get_children().size()))]) if is_instance_valid(c.tumbling) else "")
		if began >= 0 and i - began > 160:
			break
	press("move_left", false)
	press("move_forward", false)
	print("GOES %s %s: leaned %.2f, went over %s, hop before %.1f at %.1f after %.1f cm" % [kind, how, most, began >= 0, hop[0], hop[1], hop[2]])
	rows += 1
	while cells.size() < rows * 8:
		cells.append(Image.create(W, H, false, Image.FORMAT_RGB8))
	await create_timer(3.0).timeout
	r._stop_driving()
	r.fleet.erase(c)
	r.car = r.fleet[0]
	c.queue_free()
	await create_timer(0.3).timeout
