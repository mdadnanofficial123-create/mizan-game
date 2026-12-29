extends SceneTree
## Hands in the running game, from close by: on a ladder, on a crate that is pushed, with the phone in the street. OUT=<picture>, eight stills a row.
const Look := preload("res://scripts/world/character_look.gd")
var g: Node
var p: CharacterBody3D
var cam: Camera3D
var out: Image

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_fingers_%d.json" % OS.get_process_id()
	gs.new_life({"gender": "man"})
	gs.start_exploring("man")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(4.0).timeout
	g = current_scene
	root.get_node("PrayerClock").hour = 11.0
	g.city.director.gap = 1e9
	p = g.player
	cam = Camera3D.new()
	cam.fov = 32
	cam.near = 0.02
	g.add_child(cam)
	out = Image.create(8 * 240, 3 * 300, false, Image.FORMAT_RGB8)
	var l: Dictionary = g.world.ladders[0]
	p.global_position = l["foot"] + Vector3(-0.3, 0.1, 0)
	await create_timer(0.4).timeout
	p.use_ladder(l)
	Input.action_press("move_forward")
	await create_timer(0.5).timeout
	await row(0, Vector3(1.0, 0.35, -0.75), 0.16)
	Input.action_release("move_forward")
	p._off_ladder(Vector3(0, 0.1, 6))
	await create_timer(1.0).timeout
	var crate: Node3D = null
	for n: Node in g.find_children("*", "RigidBody3D", true, false):
		if n.is_inside_tree() and (n as RigidBody3D).mass > 25.0 and (n as RigidBody3D).mass < 120.0 and n.is_visible_in_tree() and (crate == null or n.global_position.length() < crate.global_position.length()):
			crate = n
	print("SAY crate ", crate, " ", crate.global_position if crate else Vector3.ZERO)
	var heft: Node = g.city.heft
	crate.global_position = Vector3(0, 0.6, 9.0)
	crate.linear_velocity = Vector3.ZERO
	p.global_position = Vector3(0, 0.1, 7.6)
	await create_timer(0.8).timeout
	p.model.rotation.y = 0.0
	heft.take(crate)
	Input.action_press("move_forward")
	await create_timer(0.5).timeout
	await row(1, Vector3(1.4, 0.5, 0.1), 0.25)
	Input.action_release("move_forward")
	heft.let_go()
	p.global_position = Vector3(0, 0.1, 6)
	await create_timer(0.8).timeout
	g.city.phone.open()
	await create_timer(0.6).timeout
	await row(2, Vector3(0.5, 0.3, 1.1), 0.5)
	out.save_png(OS.get_environment("OUT"))
	DirAccess.remove_absolute(gs.save_path)
	quit()

func row(r: int, off: Vector3, every: float) -> void:
	var sk := Look.skeleton_of(p.model)
	for i in 8:
		await create_timer(every).timeout
		var mid := (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("hand.R")).origin + sk.global_transform * sk.get_bone_global_pose(sk.find_bone("hand.L")).origin) / 2.0
		cam.global_position = mid + p.model.global_basis.orthonormalized() * off
		cam.look_at(mid)
		cam.current = true
		await process_frame
		await process_frame
		var im := root.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		var wide := im.get_height() * 240 / 300
		im = im.get_region(Rect2i((im.get_width() - wide) / 2, 0, wide, im.get_height()))
		im.resize(240, 300, Image.INTERPOLATE_LANCZOS)
		out.blit_rect(im, Rect2i(0, 0, 240, 300), Vector2i(i * 240, r * 300))
		print("SAY ", r, " ", p.anim.current_animation)
