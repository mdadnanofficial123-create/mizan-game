extends SceneTree
## Film strips of movements, to look at how they flow. Env: SHOT_DIR
## godot --path godot_project --resolution 420x560 --fixed-fps 30 -s tests/strip.gd

var cam: Camera3D
var g: Node
var strips := []

func film(name: String, frames: int, every: int, from: Callable) -> void:
	var sheet: Image = null
	for i in frames:
		for k in every:
			await process_frame
		var v: Array = from.call()
		cam.global_position = v[0]
		cam.look_at(v[1])
		await process_frame
		var img := root.get_texture().get_image()
		img.resize(210, 280)
		img.convert(Image.FORMAT_RGB8)
		if sheet == null:
			sheet = Image.create(210 * frames, 280, false, Image.FORMAT_RGB8)
		sheet.blit_rect(img, Rect2i(0, 0, 210, 280), Vector2i(210 * i, 0))
	strips.append(sheet)

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_strip.json"
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	for i in 60:
		await process_frame
	g = current_scene
	g.hud.visible = false
	root.get_node("PrayerClock").running = false
	root.get_node("PrayerClock").hour = 10.0
	cam = Camera3D.new()
	cam.fov = 42
	root.add_child(cam)
	cam.make_current()
	var p: CharacterBody3D = g.player
	var side := func(yaw: float, far: float) -> Callable: return func() -> Array:
		var at := p.global_position + Vector3(0, 0.95, 0)
		return [at + Vector3(sin(yaw), 0.12, cos(yaw)) * far, at]
	# Standing, walking, running, stopping.
	p.global_position = Vector3(-6, 0.05, 5)
	p.yaw = -PI / 2
	p.model.rotation.y = PI / 2
	for i in 20:
		await process_frame
	Input.action_press("move_forward")
	await film("start", 9, 2, side.call(0.0, 3.6))
	Input.action_press("run")
	await film("run", 9, 2, side.call(0.0, 3.6))
	Input.action_release("run")
	Input.action_release("move_forward")
	await film("stop", 9, 2, side.call(0.0, 3.6))
	# A door.
	var d: Node3D = null
	for id: String in g.world.doors:
		var x: Node3D = g.world.doors[id]
		if not x.automatic and (d == null or x.global_position.distance_to(Vector3(-16, 0, -8)) < d.global_position.distance_to(Vector3(-16, 0, -8))):
			d = x
	if d.is_open:
		d.toggle()
		for i in 30:
			await process_frame
	p.global_position = d.to_global(Vector3(0.1, 0.05, 0.75))
	p.model.rotation.y = d.global_rotation.y + PI
	for i in 20:
		await process_frame
	d.prompt()
	p.act("interact")
	p.touch(d.handle(p.global_position), 0.15)
	d.toggle()
	await film("door", 9, 2, side.call(d.global_rotation.y + 0.9, 2.6))
	# Sitting down and getting up.
	var s: Dictionary = g.world.seats[0]
	p.global_position = s["pos"] + Vector3(sin(s["yaw"]), 0, cos(s["yaw"])) * 0.9
	p.global_position.y = 0.05
	p.model.rotation.y = s["yaw"] + PI
	for i in 12:
		await process_frame
	p.sit(s)
	await film("sit", 9, 3, side.call(s["yaw"] + 1.2, 3.0))
	p.stand_up()
	await film("rise", 9, 2, side.call(s["yaw"] + 1.2, 3.0))
	# A handshake.
	var n: Node3D = g.people["grandfather"] if g.people.has("grandfather") else g.crowd.strangers[0]
	n.global_position = Vector3(-4, 0.0, 3.4)
	n.visible = true
	n.busy = true
	p.global_position = Vector3(-4, 0.05, 5.2)
	for i in 10:
		await process_frame
	g.actions._together("shake", n)
	await film("shake", 9, 5, side.call(PI / 2, 3.4))
	var all := Image.create(210 * 9, 280 * strips.size(), false, Image.FORMAT_RGB8)
	for i in strips.size():
		all.blit_rect(strips[i], Rect2i(0, 0, 210 * 9, 280), Vector2i(0, 280 * i))
	all.save_png(OS.get_environment("SHOT_DIR") + "/strip.png")
	quit()
