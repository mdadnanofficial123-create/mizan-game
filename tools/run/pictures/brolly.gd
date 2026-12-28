extends SceneTree
## The open umbrella while walking and running, from the right (two rows) and from the front (two rows). Prints how far the hand is from the shaft. OUT=<picture>
var g: Node
var p: CharacterBody3D
var cam: Camera3D
var out: Image
var on: Node3D  # What is filmed.
var far := 2.6
const W := 320
const H := 260

func key(id: String, yes: bool) -> void:
	if yes:
		Input.action_press(id)
	else:
		Input.action_release(id)

func shoot(col: int, row: int, note := "") -> void:
	if is_instance_valid(on):
		var body: Node3D = on.model if "model" in on else on
		var mid: Vector3 = body.global_position + Vector3(0, 0.9, 0)
		var side: Vector3 = body.global_basis.orthonormalized() * (Vector3(-1, 0, 0.1) if row < 2 else Vector3(-0.35, 0, 1))
		side.y = 0.0
		cam.global_position = mid + side.normalized() * far + Vector3(0, 0.5, 0)
		cam.look_at(mid)
	cam.current = true
	await process_frame
	await process_frame
	var im := root.get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	var w := im.get_height() * W / H
	im = im.get_region(Rect2i((im.get_width() - w) / 2, 0, w, im.get_height()))
	im.resize(W, H, Image.INTERPOLATE_BILINEAR)
	out.blit_rect(im, Rect2i(0, 0, W, H), Vector2i(col * W, row * H))
	print("CLOSE %d.%d %s" % [row, col, note])

func how() -> String:
	return "clip=%s x%.2f v=%.1f y=%.2f floor=%s frozen=%s" % [p.anim.current_animation, p.anim.speed_scale, Vector2(p.velocity.x, p.velocity.z).length(), p.global_position.y, p.is_on_floor(), p.frozen]

func wait(s: float) -> void:
	await create_timer(s).timeout

func put(at: Vector3) -> void:
	p.global_position = at
	p.velocity = Vector3.ZERO
	await wait(0.7)
	on = p
	far = 2.6

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_closeup_%d.json" % OS.get_process_id()
	gs.new_life({"gender": "man"})
	gs.start_exploring("man")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await wait(4.0)
	g = current_scene
	p = g.player
	g.city.director.gap = 1e9
	g.hud.visible = false
	root.get_node("PrayerClock").running = false
	root.get_node("PrayerClock").hour = 10.5
	cam = Camera3D.new()
	g.add_child(cam)
	cam.fov = 45
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	out = Image.create(9 * W, 4 * H, false, Image.FORMAT_RGB8)
	var free := Vector3(58, 0.1, 22)
	g.city.bag.add("umbrella")
	for row in 4:
		await put(Vector3(58, 0.1, 22))
		if g.city.arms.hand == "":
			g.city.arms.take_up("umbrella")
		if not p.holds_brolly():
			g.city.arms.handle()
		await wait(0.6)
		key("move_forward", true)
		key("run", row % 2 == 1)
		await wait(0.5)
		for i in 9:
			await wait(0.07)
			var sk: Skeleton3D = p.alive.sk
			var hand: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone("hand.R")).origin
			await shoot(i, row, "hand to grip %.3f m, open %s, %s" % [hand.distance_to(p.brolly.global_position), p.holds_brolly(), how()])
		key("move_forward", false)
		key("run", false)
	out.save_jpg(OS.get_environment("OUT"), 0.85)
	print("PIC done")
	quit()
