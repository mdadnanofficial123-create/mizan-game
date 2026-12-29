extends SceneTree
## Clothes from close by: market traders with an apron over a shirt and over a kurta, a woman in a long dress, a worker with a vest, a man in a thobe.
## Each stands, speaks, walks, bends, and kneels and gets up as in "kneel_work", from the front and from the side.   SHAPE=1: fuller bodies   SET=1: other bodies   COATS=1: suit, jacket, overalls, women in shirt and kurta   MOVES="ruku:1 sujud:1": other moves, seen from the front and from behind
const Look := preload("res://scripts/world/character_look.gd")
const Postures := preload("res://scripts/world/postures.gd")
const W := 200
const H := 260
var POSES := [["idle", 0.5], ["talk_open", 0.6], ["walk", 0.2], ["pick_up", 0.45], ["kneel_work", 0.35], ["kneel_work", 2.4], ["kneel_work", 4.7]]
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
	sun.rotation = Vector3(-0.8, 0.5, 0)
	sun.shadow_enabled = true
	w.add_child(sun)
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.fov = 34
	cam.current = true
	var shape := Vector2(0.7, 0.3) if OS.has_environment("SHAPE") else Vector2.ZERO
	var who := [["adult", {"wear": "shirt", "top": "#6b7f4a", "pants": "#3d3630", "apron": "#f1eee6", "beard": "short", "head": "kufi"}], ["adult", {"wear": "kurta", "top": "#8a5a3c", "pants": "#3d3630", "apron": "#f1eee6", "beard": "full", "head": "cap"}],
		["adult", {"female": true, "thobe": "#2f6b5a", "wear": "abaya", "scarf": "#9fc0d0"}], ["adult", {"wear": "shirt", "top": "#3f5d7a", "vest": "#e8762c"}], ["adult", {"thobe": "#e9e6dc", "beard": "full", "head": "kufi"}]]
	if OS.has_environment("SET"):
		who = [["elder", {"wear": "shirt", "top": "#6b7f4a", "apron": "#f1eee6"}], ["young_adult", {"wear": "tee", "top": "#8a5a3c", "apron": "#f1eee6"}], ["elder", {"female": true, "wear": "abaya", "top": "#6b3f5a"}], ["young_adult", {"female": true, "wear": "abaya", "top": "#2a3f6b"}], ["child", {"female": true, "top": "#b5476a"}]]
	if OS.has_environment("COATS"):
		who = [["adult", {"wear": "suit", "pants": "#39404a"}], ["adult", {"wear": "shirt", "jacket": "#7a5a34", "top": "#dddddd"}], ["adult", {"wear": "overalls", "top": "#b04a30"}], ["adult", {"female": true, "wear": "shirt", "top": "#7a5a9a"}], ["adult", {"female": true, "wear": "kurta", "top": "#7a5a34", "scarf": "#dddddd"}]]
	if OS.has_environment("MOVES"):
		POSES = Array(OS.get_environment("MOVES").split(" ")).map(func(m: String) -> Array: return [m.get_slice(":", 0), float(m.get_slice(":", 1))])
	var out := Image.create(POSES.size() * 2 * W, who.size() * H, false, Image.FORMAT_RGB8)
	for r in who.size():
		var look: Dictionary = who[r][1]
		look["shape"] = shape
		var m: Node3D = Look.person(who[r][0], look)
		w.add_child(m)
		await process_frame
		var a: AnimationPlayer = m.get_node("AnimationPlayer")
		a.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		for c in POSES.size():
			if a.has_animation(POSES[c][0]):
				a.play(POSES[c][0], 0.0)
				a.seek(POSES[c][1], true)
			else:  # A posture of the prayer, or a way to sit.
				Postures.apply(m, POSES[c][0], 0.1)
				for i in 30:
					a.advance(0.05)
					await process_frame
			var high: float = Look.height(m) * (0.33 if OS.has_environment("MOVES") or c == 5 else 0.52)
			for v in 2:
				var mid := Vector3(0, high, 0.2 if c == 5 else 0.05)
				var turn: float = ([0.6, 2.6] if OS.has_environment("MOVES") else [0.35, -1.35])[v]
				turn += float(OS.get_environment("TURN")) if OS.has_environment("TURN") else 0.0
				cam.global_position = mid + Vector3(sin(turn), 0.15, cos(turn)) * 2.75 * Look.height(m) / 1.78
				cam.look_at(mid)
				for i in 2:
					await process_frame
				await RenderingServer.frame_post_draw
				var im := root.get_texture().get_image()
				im.convert(Image.FORMAT_RGB8)
				var wide := im.get_height() * W / H
				im = im.get_region(Rect2i((im.get_width() - wide) / 2, 0, wide, im.get_height()))
				im.resize(W, H, Image.INTERPOLATE_LANCZOS)
				out.blit_rect(im, Rect2i(0, 0, W, H), Vector2i((c * 2 + v) * W, r * H))
		m.queue_free()
	out.save_png(OS.get_environment("OUT"))
	print("PIC done")
	quit()
