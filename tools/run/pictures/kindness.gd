extends SceneTree
## Shoes at the door, washing, ducks and cats, from close by. OUT=<file.png>: twelve pictures, four in a row.
const W := 640
const H := 480
var g: Node
var out: Image
var cam: Camera3D
var n := 0

func wait(s: float) -> void:
	await create_timer(s).timeout

func snap(at: Vector3, eye: Vector3, fov := 45.0) -> void:
	cam.fov = fov
	cam.global_position = at + eye
	cam.look_at(at)
	cam.make_current()
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	var wide := im.get_height() * W / H
	im = im.get_region(Rect2i((im.get_width() - wide) / 2, 0, wide, im.get_height()))
	im.resize(W, H, Image.INTERPOLATE_LANCZOS)
	out.blit_rect(im, Rect2i(0, 0, W, H), Vector2i(n % 4 * W, n / 4 * H))
	n += 1

func _initialize() -> void:
	await process_frame
	out = Image.create(4 * W, 3 * H, false, Image.FORMAT_RGB8)
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_kindness_pic_%d.json" % OS.get_process_id()
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await wait(4.0)
	g = current_scene
	g.city.director.gap = 1e9
	root.get_node("PrayerClock").hour = 10.0
	root.get_node("PrayerClock").running = false
	cam = Camera3D.new()
	cam.physics_interpolation_mode = 2
	g.add_child(cam)
	var p: CharacterBody3D = g.player
	var s: Node = g.city.shoes
	p.global_position = Vector3(-14.0, 0.1, -10.6)
	p.model.rotation.y = 0.0
	await wait(0.6)
	await snap(Vector3(-15.0, 0.6, -9.5), Vector3(0.6, 1.2, -3.2))
	p.global_position = Vector3(16.7, 0.1, -10.1)
	p.model.rotation.y = PI
	await wait(0.7)
	g._guard(s._use)
	await wait(0.42)
	await snap(Vector3(16.6, 0.7, -10.5), Vector3(2.0, 0.8, 1.6))
	var line: Node3D = get_nodes_in_group("washing").reduce(func(a: Node3D, b: Node3D) -> Node3D: return a if a.global_position.distance_to(Vector3(-63, 2, -69)) < b.global_position.distance_to(Vector3(-63, 2, -69)) else b)
	g.city.washing.set_physics_process(false)
	line.set_out(false, true)
	await wait(2.3)
	await snap(line.global_position + Vector3(0, -0.4, 0), Vector3(1.0, 0.2, 4.4))
	line.set_out(true, false)
	g.city.washing.set_physics_process(true)
	p.global_position = Vector3(19, 0.1, -5)
	await wait(0.4)
	while p.global_position.z > -12.2:
		p.global_position.z -= 0.1
		await physics_frame
	await wait(0.2)
	await snap(Vector3(19.0, 0.3, -11.4), Vector3(0.9, 0.9, 1.6))
	await wait(1.5)
	await snap(Vector3(18.0, 0.4, -11.6), Vector3(1.4, 1.2, 2.2))
	await snap(Vector3(-63, 1.5, -69), Vector3(1.5, 0.2, 5.0))
	await snap(Vector3(-64.4, 1.6, -69), Vector3(0.5, 0.1, 2.0))
	g.city.bag.add("bread", 2)
	p.global_position = Vector3(-24.2, 0.3, 57.4)
	p.model.rotation.y = 0.4
	await wait(1.0)
	g._guard(g.city.feeding.feed_ducks)
	await wait(1.1)
	await snap(Vector3(-23.0, 0.2, 60.0), Vector3(-2.6, 1.5, -3.2))
	await wait(3.0)
	var d: Node3D = get_nodes_in_group("ducks").reduce(func(a: Node3D, b: Node3D) -> Node3D: return a if a.global_position.distance_to(p.global_position) < b.global_position.distance_to(p.global_position) else b)
	await snap(d.global_position + Vector3(0, 0.08, 0), Vector3(0.9, 0.45, -0.7), 50.0)
	for i in 300:
		await process_frame
		if d.dip > 0.9 and is_instance_valid(d.bite):
			break
	await snap(d.global_position + Vector3(0, 0.08, 0), Vector3(0.9, 0.45, -0.7), 50.0)
	var cat: Area3D = get_nodes_in_group("animals")[0]
	p.global_position = cat.global_position + Vector3(1.0, 0.1, 0)
	await wait(0.4)
	g._guard(g.city.feeding.feed_cat.bind(cat))
	await wait(0.55)
	await snap(cat.global_position + Vector3(0.4, 0.4, 0), Vector3(0.4, 0.7, 2.6))
	for i in 600:
		await process_frame
		if cat.eating > 0.4:
			break
	await snap(cat.global_position + Vector3(0.1, 0.15, 0), Vector3(0.3, 0.35, 1.1))
	out.save_png(OS.get_environment("OUT"))
	quit()
