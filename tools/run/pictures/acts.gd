extends SceneTree
## Everyday moves from the side in ten pictures each, over their whole length. Env: OUT (folder/name.jpg), ACTS, BODIES (such as adult_m,child_f).
const W := 190
const H := 240
const N := 10
var g: Node

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_acts_%d.json" % OS.get_process_id()
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(4.0).timeout
	g = current_scene
	g.city.director.gap = 1e9
	root.get_node("PrayerClock").running = false
	root.get_node("PrayerClock").hour = 10.0
	g.get_node("UI").visible = false
	for o: Dictionary in g.world.traffic.cars.duplicate():
		g.world.traffic.remove_car(o)
	var cam := Camera3D.new()
	cam.fov = 34
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	root.add_child(cam)
	cam.make_current()
	var p: CharacterBody3D = g.player
	var cells := []
	for who: String in (OS.get_environment("BODIES") if OS.has_environment("BODIES") else "adult_m").split(","):
		var look := (p.model.get_meta("look", {}) as Dictionary).duplicate()
		look["female"] = who.ends_with("_f")
		p.dress(who.left(-2), look)
		p.global_position = Vector3(58, 0.1, 22)
		await create_timer(0.6).timeout
		for id: String in OS.get_environment("ACTS").split(","):
			var anim: AnimationPlayer = p.model.get_node("AnimationPlayer")
			if not anim.has_animation(id):
				print("MISSING ", who, " ", id)
				continue
			p.model.rotation.y = 0.0
			await create_timer(0.5).timeout
			p.act(id)
			var long := anim.get_animation(id).length
			print("ACT ", who, " ", id, " %.2f s" % long)
			for i in N:
				var tall: float = p.tall
				var at := p.global_position + Vector3(0, tall * 0.5, 0)
				cam.global_position = at + Vector3(3.6, 0.3, 1.6) * tall / 1.78
				cam.look_at(at)
				await RenderingServer.frame_post_draw
				var im := root.get_texture().get_image()
				im.convert(Image.FORMAT_RGB8)
				var w := im.get_height() * W / H
				im = im.get_region(Rect2i((im.get_width() - w) / 2, 0, w, im.get_height()))
				im.resize(W, H, Image.INTERPOLATE_LANCZOS)
				cells.append(im)
				await create_timer(long / N).timeout
	var all := Image.create(W * N, H * ceili(cells.size() / float(N)), false, Image.FORMAT_RGB8)
	for i in cells.size():
		all.blit_rect(cells[i], Rect2i(0, 0, W, H), Vector2i(i % N * W, i / N * H))
	all.save_jpg(OS.get_environment("OUT"), 0.86)
	quit()
