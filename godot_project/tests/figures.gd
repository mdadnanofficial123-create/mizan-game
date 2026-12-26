extends SceneTree
## Bodies side by side: thin, as made, full, heavy, strong. Env: SHOT_DIR
## godot --path godot_project --resolution 1280x720 -s tests/figures.gd

func _initialize() -> void:
	await process_frame
	var look: GDScript = load("res://scripts/world/character_look.gd")
	var w := Node3D.new()
	root.add_child(w)
	var l := DirectionalLight3D.new()
	l.rotation_degrees = Vector3(-35, 25, 0)
	l.shadow_enabled = true
	w.add_child(l)
	var e := WorldEnvironment.new()
	e.environment = Environment.new()
	e.environment.background_mode = Environment.BG_COLOR
	e.environment.background_color = Color("8fa3ad")
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.environment.ambient_light_color = Color.WHITE
	e.environment.ambient_light_energy = 0.5
	w.add_child(e)
	var cam := Camera3D.new()
	cam.fov = 34
	cam.position = Vector3(0, 1.0, 10.5)
	w.add_child(cam)
	var shapes := [Vector2(-0.6, -0.6), Vector2.ZERO, Vector2(0.5, 0), Vector2(1, 0), Vector2(0, 1), Vector2(0.4, 1)]
	var at := -4.9
	for k: Array in [["adult", {"wear": "tee"}], ["adult", {"thobe": "#e9e6de", "head": "kufi"}]]:
		for s: Vector2 in shapes:
			var d: Dictionary = k[1].duplicate()
			d["shape"] = s
			var m: Node3D = look.person(k[0], d)
			w.add_child(m)
			m.position.x = at
			m.rotation.y = 0.55
			at += 0.88
	at = -4.4
	await create_timer(0.8).timeout
	root.get_texture().get_image().save_png(OS.get_environment("SHOT_DIR") + "/figures_1.png")
	for c in w.get_children():
		if c.name.begins_with("Person") or c.has_meta("kind"):
			c.queue_free()
	for k: Array in [["young_adult", {"female": true}], ["elder", {"thobe": "#c9b896"}]]:
		for s: Vector2 in shapes:
			var d: Dictionary = k[1].duplicate()
			d["shape"] = s
			var m: Node3D = look.person(k[0], d)
			w.add_child(m)
			m.position.x = at
			m.rotation.y = 1.2
			at += 0.82
	await create_timer(0.8).timeout
	root.get_texture().get_image().save_png(OS.get_environment("SHOT_DIR") + "/figures_2.png")
	quit()
