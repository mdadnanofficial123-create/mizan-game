extends SceneTree
## The keeper of a broken stall: calling out, walking, at work on his knees from two sides, and the player helping.
##   STALL=0..5: which stall of the market   HELP=1: the player at work   GIRL=1: a woman as the player
const W := 460
const H := 400
var g: Node
var cam: Camera3D
var out: Image
var col := 0

func shoot(n: Node3D, facing: float, high := 0.55, back := 2.3) -> void:
	for v in 2:
		var turn := facing + [0.9, -0.7][v] as float
		var mid := n.global_position + Vector3(sin(facing) * 0.35, high, cos(facing) * 0.35)
		cam.global_position = mid + Vector3(sin(turn), 0.42, cos(turn)) * back
		cam.look_at(mid)
		for i in 2:
			await process_frame
		var im := root.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		var w := im.get_height() * W / H
		im = im.get_region(Rect2i((im.get_width() - w) / 2, 0, w, im.get_height()))
		im.resize(W, H, Image.INTERPOLATE_LANCZOS)
		out.blit_rect(im, Rect2i(0, 0, W, H), Vector2i((col % 4) * W, (col / 4 * 2 + v) * H))
	col += 1

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_keeper_%d.json" % OS.get_process_id()
	gs.start_exploring("girl" if OS.has_environment("GIRL") else "boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(5.0).timeout
	g = current_scene
	g.city.director.gap = 1e9
	g.hud.visible = false
	root.get_node("PrayerClock").running = false
	root.get_node("PrayerClock").hour = 10.5
	cam = Camera3D.new()
	g.add_child(cam)
	cam.fov = 40
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	out = Image.create(4 * W, 4 * H, false, Image.FORMAT_RGB8)
	var k: Node = g.city.keepers
	var b: Node = g.city.breakage
	var ids: Array = k.stalls.keys().filter(func(i: int) -> bool: return b._stands(g.world.frails[i]).origin.distance_to(Vector3(60, 0, 15)) < 20.0)
	var i: int = ids[int(OS.get_environment("STALL")) % ids.size()]
	var n: Node3D = k.stalls[i]
	var at: Vector3 = b._stands(g.world.frails[i]).origin
	var way: Vector3 = (at - n.global_position).slide(Vector3.UP).normalized()
	g.player.global_position = at + way * 5.0 + Vector3(2.5, 0.1, 0)
	await create_timer(1.0).timeout
	cam.current = true
	b.hurt[i] = {"broken": false, "taken": 0.0, "at": b.time, "pieces": [], "stand": null}
	b._break(i, g.world.frails[i], b.hurt[i], way, 7.0, at + Vector3(0, 0.6, 0))
	var j: Dictionary = k.jobs[0]
	var wait_for := func(stage: String) -> void:
		for s in 60 * 20:
			if j["stage"] == stage:
				return
			await physics_frame
	await create_timer(0.4).timeout
	await shoot(n, n.rotation.y, 0.9, 3.4)
	await wait_for.call("cry")
	await create_timer(0.9).timeout
	await shoot(n, n.rotation.y, 0.9, 3.4)
	var who := n
	if OS.has_environment("HELP"):
		await wait_for.call("kneel")
		k._help(j)
		who = g.player
		for s in 60 * 20:
			if g.player.anim.current_animation == "kneel_work":
				break
			await physics_frame
	else:
		await wait_for.call("walk")
		await create_timer(0.5).timeout
		await shoot(n, n.rotation.y, 0.9, 3.4)
		await wait_for.call("kneel")
	var facing: float = atan2((who.model as Node3D).global_basis.z.x, who.model.global_basis.z.z)
	for t in (6 if OS.has_environment("HELP") else 5):
		await create_timer(0.7).timeout
		await shoot(who, facing, 0.3, 1.5)
	for s in 60 * 30:
		if j["rounds"] >= 5:
			break
		await physics_frame
	print("PIC moved ", j["saved"], " stage ", j["stage"])
	out.save_png(OS.get_environment("OUT"))
	quit()
