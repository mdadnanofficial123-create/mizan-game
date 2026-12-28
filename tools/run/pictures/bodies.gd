extends SceneTree
## All eight bodies in an empty place.   CLIP=idle: from the front, the side and half (three rows).   CLIP=get_up: one row for each body, nine pictures and the last one standing.
const Look := preload("res://scripts/world/character_look.gd")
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
	env.environment.ambient_light_energy = 0.6
	w.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.5, 0)
	sun.shadow_enabled = true
	w.add_child(sun)
	var floor_ := MeshInstance3D.new()
	floor_.mesh = PlaneMesh.new()
	floor_.mesh.size = Vector2(200, 200)
	w.add_child(floor_)
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.fov = 34
	cam.current = true
	var clip := OS.get_environment("CLIP") if OS.has_environment("CLIP") else "idle"
	var bodies := ["adult_m", "adult_f", "young_adult_m", "young_adult_f", "elder_m", "elder_f", "child_m", "child_f"]
	var made := []
	for k in 8:
		var n: Node3D = _make(bodies[k], k)
		w.add_child(n)
		n.position = Vector3(k * 6.0, 0, 0)
		made.append(n)
	await process_frame
	var still := not clip.begins_with("get_up")
	var out := Image.create((8 if still else 10) * 190, (3 if still else 8) * 330, false, Image.FORMAT_RGB8)
	for k in 8:
		var a: AnimationPlayer = made[k].get_node("AnimationPlayer")
		a.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		a.play(clip)
		a.seek(0.0, true)
		var at := Vector3(k * 6.0, 0.88, 0)
		if still:
			a.advance(1.2)
			for r in 3:
				var turn: float = [0.0, PI / 2, 0.6][r]
				await _shoot(cam, at, turn, out, k, r)
		else:
			var long := a.get_animation(clip).length
			var was := 0.0
			for c in 10:
				var t := long * (0.02 + 0.97 * c / 8.0)
				if c == 9:
					a.play("idle", 0.25)
					for i in 30:
						a.advance(0.03)
				else:
					a.advance(t - was)
				was = t
				await _shoot(cam, at, -0.9 if clip == "get_up_front" else 0.6, out, c, k)
	out.save_png(OS.get_environment("OUT"))
	print("PIC done")
	quit()

func _make(body: String, k: int) -> Node3D:
	return Look.person(body.left(-2), {"female": body.ends_with("_f"), "pick": 3 + k * 7})

func _shoot(cam: Camera3D, at: Vector3, turn: float, out: Image, col: int, row: int) -> void:
	cam.global_position = at + Vector3(sin(turn), 0.10, cos(turn)) * (5.0 if row > 2 or col > 7 or out.get_width() > 1600 else 3.9)
	cam.look_at(at)
	await process_frame
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	var w := im.get_height() * 190 / 330
	im = im.get_region(Rect2i((im.get_width() - w) / 2, 0, w, im.get_height()))
	im.resize(190, 330, Image.INTERPOLATE_LANCZOS)
	out.blit_rect(im, Rect2i(0, 0, 190, 330), Vector2i(col * 190, row * 330))
