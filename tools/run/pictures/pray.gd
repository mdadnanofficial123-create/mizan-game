extends SceneTree
## Every movement of the prayer in an empty place, large, from the side and half from the front.   BODY=adult_m   PART=0 (bow, rise, kneel, prostrate), 1 (sit back, down again, up to standing), 2 (raising the hands, sitting, salam)
const Look := preload("res://scripts/world/character_look.gd")
const Salah := preload("res://scripts/salah.gd")
const PARTS := [[["qiyam", "ruku"], ["ruku", "stand"], ["stand", "sujud"]], [["sujud", "sit"], ["sit", "sujud"], ["sujud", "qiyam"]], [["stand", "takbir"], ["takbir", "qiyam"], ["sujud", "tashahhud"], ["tashahhud", "salam_right"], ["salam_right", "salam_left"]]]
const W := 230
const H := 300

func _initialize() -> void:
	await process_frame
	var w := Node3D.new()
	root.add_child(w)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("9fb0bd")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("c8d4e0")
	env.environment.ambient_light_energy = 0.7
	w.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.9, 0)
	sun.shadow_enabled = true
	w.add_child(sun)
	var floor_ := MeshInstance3D.new()
	floor_.mesh = PlaneMesh.new()
	floor_.mesh.size = Vector2(60, 60)
	w.add_child(floor_)
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.current = true
	cam.fov = 34
	var body := OS.get_environment("BODY") if OS.has_environment("BODY") else "adult_m"
	var m := Look.person(body.left(-2), {"female": body.ends_with("_f"), "cap": true})
	w.add_child(m)
	Look.shoes(m, false)
	(m.get_node("AnimationPlayer") as AnimationPlayer).stop(true)
	await process_frame
	var clips: PackedStringArray = OS.get_environment("CLIPS").split(" ", false)
	var plan: Array = Array(clips).map(func(c: String) -> Array: return [c, ""]) if clips else PARTS[int(OS.get_environment("PART"))]
	var out := Image.create(8 * W, plan.size() * 2 * H, false, Image.FORMAT_RGB8)
	for r in plan.size():
		var long := 0.0
		if clips:  # The recording by itself, as it was fitted to the body.
			var a: AnimationPlayer = m.get_node("AnimationPlayer")
			a.play(clips[r])
			a.seek(0.0, true)
			long = a.get_animation(clips[r]).length - 0.06
		else:
			Salah.put(m, plan[r][0])
			await create_timer(0.1).timeout
			long = Salah.go(m, plan[r][1])
		print("PIC %s to %s: %.2f s" % [plan[r][0], plan[r][1], long])
		var t := 0.0
		for c in 8:
			var goal := long * c / 7.0 + (0.05 if c == 7 else 0.0)
			while t < goal:
				await process_frame
				t += 1.0 / 60.0
			for v in 2:
				var turn: float = [PI / 2, 0.55][v]
				cam.global_position = Vector3(sin(turn), 0.16, cos(turn)) * 3.4 + Vector3(0, 0.78, 0.1)
				cam.look_at(Vector3(0, 0.78, 0.1))
				Engine.time_scale = 0.0
				await process_frame
				await process_frame
				await RenderingServer.frame_post_draw
				Engine.time_scale = 1.0
				var im := root.get_texture().get_image()
				im.convert(Image.FORMAT_RGB8)
				var wide := im.get_height() * W / H
				im = im.get_region(Rect2i((im.get_width() - wide) / 2, 0, wide, im.get_height()))
				im.resize(W, H, Image.INTERPOLATE_LANCZOS)
				out.blit_rect(im, Rect2i(0, 0, W, H), Vector2i(c * W, (r * 2 + v) * H))
	out.save_png(OS.get_environment("OUT"))
	quit()
