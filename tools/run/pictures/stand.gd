extends SceneTree
## How people stand: the player from the front, the side and behind, at once and later in the clip, and after getting up; then four others.
## NEAR=1: from close by.   CLIP=<name>: another clip in the place of "idle".
const Look := preload("res://scripts/world/character_look.gd")
var g: Node
var cam: Camera3D
var out: Image

func shoot(at: Node3D, turn: float, col: int, row: int) -> void:
	var near := OS.has_environment("NEAR")  # Only from the belt to the knees.
	var mid := at.global_position + Vector3(0, 0.80 if near else 0.88, 0)
	cam.global_position = mid + at.global_basis.orthonormalized() * Vector3(sin(turn), 0.08, cos(turn)) * (1.15 if near else 3.1)
	cam.look_at(mid)
	for i in 3:
		await process_frame
	var im := root.get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	var w := im.get_height() * 300 / 560
	im = im.get_region(Rect2i((im.get_width() - w) / 2, 0, w, im.get_height()))
	im.resize(300, 560, Image.INTERPOLATE_LANCZOS)
	out.blit_rect(im, Rect2i(0, 0, 300, 560), Vector2i(col * 300, row * 560))

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_stand_%d.json" % OS.get_process_id()
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(4.0).timeout
	g = current_scene
	g.city.director.gap = 1e9
	g.hud.visible = false
	root.get_node("PrayerClock").running = false
	root.get_node("PrayerClock").hour = 10.5
	cam = Camera3D.new()
	g.add_child(cam)
	cam.fov = 38
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	out = Image.create(6 * 300, 2 * 560, false, Image.FORMAT_RGB8)
	var p: Node3D = g.player
	p.global_position = Vector3(58, 0.1, 22)
	await create_timer(1.5).timeout
	cam.current = true
	print("PIC stands at ", p.global_position, p.model.rotation.y)
	if OS.has_environment("CLIP"):
		p.anim.play(OS.get_environment("CLIP"), 0.2)
	await create_timer(0.8).timeout
	await shoot(p.model, 0.0, 0, 0)
	await shoot(p.model, PI / 2, 1, 0)
	await shoot(p.model, PI, 2, 0)
	await shoot(p.model, 0.6, 3, 0)
	await create_timer(3.0).timeout
	await shoot(p.model, 0.0, 4, 0)
	await shoot(p.model, 0.6, 5, 0)
	var who: Array = g.crowd.strangers.filter(func(n: Node3D) -> bool: return n.visible and n.is_inside_tree() and str(n.get_meta("type", "")) != "" and not n.has_meta("post") and not n.busy)
	var k := 0
	for n: Node3D in who if not OS.has_environment("NEAR") else []:
		if k == 6:
			break
		n.process_mode = Node.PROCESS_MODE_DISABLED
		n.anim.process_mode = Node.PROCESS_MODE_ALWAYS
		n.anim.play(OS.get_environment("CLIP") if OS.has_environment("CLIP") else "idle", 0.1)
		p.global_position = n.global_position + Vector3(4, 0.2, 4)
		await create_timer(0.6).timeout
		await shoot(n.model if "model" in n else n, 0.3, k, 1)
		k += 1
	out.save_png(OS.get_environment("OUT"))
	print("PIC done")
	quit()
