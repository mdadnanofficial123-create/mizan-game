extends SceneTree
## Pictures of people close by, without the city: whole figures and faces.
## godot --path godot_project --resolution 1600x900 -s tests/people_look.gd    Env: SHOT_DIR, BODIES ("adult_m adult_f"), POSE (an animation)

const Look := preload("res://scripts/world/character_look.gd")
const MEN := [{"wear": "shirt", "face": "a", "beard": "short", "top": "#7d93a8", "skin": "#c08d68"}, {"thobe": "#f0ece2", "face": "b", "head": "kufi", "beard": "full", "skin": "#6b432c"}, {"wear": "polo", "face": "c", "top": "#5b7d5a", "hairstyle": "curly", "skin": "#d3a47e", "pants": "#3b4a63"},
	{"wear": "kurta", "face": "d", "head": "turban", "beard": "long", "top": "#a88f63", "skin": "#8f6040"}, {"wear": "suit", "face": "e", "pants": "#2f3947", "glasses": true, "hairstyle": "side", "skin": "#c99a76"}, {"wear": "shirt", "face": "f", "vest": "#e0801c", "head": "cap", "head_color": "#264a7a", "beard": "stubble", "skin": "#a57250"},
	{"wear": "jacket", "face": "a", "jacket": "#474d3c", "hairstyle": "sleek", "skin": "#b98560", "beard": "moustache"}, {"wear": "overalls", "face": "c", "top": "#c9c3b5", "pants": "#3f618f", "hairstyle": "short", "skin": "#c69670"}]
const WOMEN := [{"face": "a", "top": "#22303f", "scarf": "#c4b49c"}, {"face": "b", "top": "#5a2f3e", "scarf": "#e6dccb", "skin": "#6b432c", "glasses": true}, {"face": "c", "wear": "sweater", "top": "#8d5a5a", "bare": true, "hairstyle": "long", "pants": "#39465c", "skin": "#d9ab88"},
	{"face": "d", "wear": "kurta", "top": "#3f7a72", "scarf": "#d9d2c2", "skin": "#a57250"}, {"face": "e", "wear": "shirt", "top": "#b8bcc8", "bare": true, "hairstyle": "bun", "pants": "#4a4a52"}, {"face": "f", "wear": "sweater", "top": "#6b7f5c", "bare": true, "hairstyle": "bob", "pants": "#2f3947", "skin": "#c08d68"}]

func _initialize() -> void:
	await process_frame
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("9fb2c4")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("c4d0de")
	env.environment.ambient_light_energy = 0.55
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 32, 0)
	sun.light_energy = 1.05
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 12.0
	root.add_child(sun)
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = PlaneMesh.new()
	(floor_mesh.mesh as PlaneMesh).size = Vector2(40, 40)
	root.add_child(floor_mesh)
	root.msaa_3d = Viewport.MSAA_4X
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.make_current()
	for body: String in OS.get_environment("BODIES").split(" ", false) if OS.has_environment("BODIES") else PackedStringArray(["adult_m", "adult_f"]):
		var list: Array = WOMEN if body.ends_with("_f") else MEN
		var made := []
		var t := Time.get_ticks_msec()
		for i in list.size():
			var look: Dictionary = (list[i] as Dictionary).duplicate()
			look["female"] = body.ends_with("_f")
			if body.begins_with("child"):
				look.erase("beard")
			var p := Look.person(body.left(-2), look)
			root.add_child(p)
			p.position.x = (i - (list.size() - 1) * 0.5) * 0.95
			(p.get_meta("alive") as Node).process_mode = Node.PROCESS_MODE_DISABLED
			var anim := p.get_node("AnimationPlayer") as AnimationPlayer
			anim.play(OS.get_environment("POSE") if OS.has_environment("POSE") else "idle")
			anim.seek(0.6, true)
			anim.pause()
			made.append(p)
		var tris := 0
		for l in (Look.skeleton_of(made[0]).get_node("Body") as MeshInstance3D).mesh.get_surface_count():
			tris += (Look.skeleton_of(made[0]).get_node("Body") as MeshInstance3D).mesh.surface_get_array_index_len(l) / 3
		print(body, ": ", Time.get_ticks_msec() - t, " ms for ", list.size(), " people, first has ", tris, " triangles")
		var high := Look.height(made[0])
		cam.fov = 28
		for side in 2:
			cam.position = Vector3(0, high * 0.62, 8.2 if side == 0 else -8.2)
			cam.look_at(Vector3(0, high * 0.5, 0))
			sun.rotation_degrees.y = 32 if side == 0 else 212
			await _shot("people_%s_%d" % [body, side])
		sun.rotation_degrees.y = 32
		cam.fov = 22
		for i in made.size():
			var x: float = made[i].position.x
			cam.position = Vector3(x + 0.34, high * 0.955, 1.25)
			cam.look_at(Vector3(x, high * 0.915, 0))
			await _shot("people_%s_face%d" % [body, i])
		for p: Node in made:
			p.free()
	quit()

func _shot(id: String) -> void:
	for i in 4:
		await process_frame
	root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("SHOT_DIR"), id])
