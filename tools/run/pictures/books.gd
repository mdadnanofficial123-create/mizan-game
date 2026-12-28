extends SceneTree
## Reading where books are: the desk at home, the bookcase at home, a bookcase of the library, a seat of the library.
## Two views each, from the side and over the shoulder. OUT=<file.png>
const W := 960
const H := 540
var g: Node
var out: Image
var k := 0
var cam: Camera3D

func wait(s: float) -> void:
	await create_timer(s).timeout

func snap(yaw: float, far: float, up: float) -> void:
	var p: CharacterBody3D = g.player
	var at := p.global_position + Vector3(0, 0.72 if not p.seat.is_empty() else 1.12, 0)
	yaw += p.model.global_rotation.y
	cam.global_position = at + Vector3(sin(yaw) * far, up, cos(yaw) * far)
	cam.look_at(at)
	cam.make_current()
	await process_frame
	await process_frame
	var im := root.get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	im.resize(W, H, Image.INTERPOLATE_LANCZOS)
	out.blit_rect(im, Rect2i(0, 0, W, H), Vector2i(k % 2 * W, k / 2 * H))
	k += 1

func both() -> void:
	await wait(2.2)
	await snap(0.9, 1.35, 0.25)
	await snap(PI - 0.45, 0.95, 0.75)
	await wait(4.5)

func _initialize() -> void:
	await process_frame
	out = Image.create(2 * W, 4 * H, false, Image.FORMAT_RGB8)
	var gs: Node = root.get_node("GameState")
	gs.save_path = "user://test_books_%d.json" % OS.get_process_id()
	gs.start_exploring("adult")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await wait(4.0)
	g = current_scene
	g.city.director.gap = 1e9
	g.get_node("UI").visible = false
	root.get_node("PrayerClock").hour = 11.0
	cam = Camera3D.new()
	cam.fov = 50
	cam.near = 0.03
	root.add_child(cam)
	var p: CharacterBody3D = g.player
	p.global_position = g.world.props["desk"].global_position + Vector3(0, 0.05, 0)
	p.model.rotation.y = PI
	await wait(0.6)
	g.props.use(g.world.props["desk"])
	await both()
	var cases := get_nodes_in_group("bookcase")
	for at: Vector3 in [Vector3(-24.65, 0, -15.0), g.world.venues["library"]["at"]]:
		cases.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_to(at) < b.global_position.distance_to(at))
		var own: Transform3D = cases[0].global_transform.orthonormalized()
		p.global_position = own * Vector3(0, 0.05, cases[0].get_meta("books").z / 2.0 + 0.6)
		p.model.rotation.y = atan2(-own.basis.z.x, -own.basis.z.z)
		await wait(1.2)
		g.city.books.read()
		await both()
	var seat := {}
	for s: Dictionary in g.world.seats:
		if s["pos"].distance_to(g.world.venues["library"]["at"]) < 12.0 and seat.is_empty() and s.get("high", 0.0) > 0.4:
			seat = s
	p.global_position = seat["pos"] + Vector3(sin(seat["yaw"]), 0.05, cos(seat["yaw"])) * 0.6
	p.sit(seat)
	await wait(1.8)
	g.city.books.read()
	await both()
	out.save_png(OS.get_environment("OUT"))
	gs.clear_save()
	gs.clear_city()
	quit()
