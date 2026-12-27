extends SceneTree
## One sheet for each body: outfits side by side, one row for each movement, to see how the clothes follow.
## godot --path godot_project --resolution 1600x900 -s tests/people_moves.gd   Env: SHOT_DIR, BODIES, MOVES ("walk:0.3 crouch:0.6", part of the movement)

const Look := preload("res://scripts/world/character_look.gd")
const Shapes := preload("res://tests/people_shapes.gd")

func _initialize() -> void:
	await process_frame
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("9fb2c4")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("c4d0de")
	env.environment.ambient_light_energy = 0.6
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 60, 0)
	root.add_child(sun)
	root.msaa_3d = Viewport.MSAA_4X
	var cam := Camera3D.new()
	cam.fov = 26
	root.add_child(cam)
	cam.make_current()
	for body: String in OS.get_environment("BODIES").split(" ", false):
		var sex := body.right(1)
		var made: Array[Node3D] = []
		var n := 0
		for w: Dictionary in Shapes.WEAR[sex]:
			var look := w.duplicate()
			look["female"] = sex == "f"
			look["face"] = Look.FACES[n % 6]
			look["top"] = ["#5a7d9a", "#a88f63", "#7a4a5a", "#5b7d5a"][n % 4]
			if body.begins_with("child"):
				look.erase("beard")
			var p := Look.person(body.left(-2), look)
			root.add_child(p)
			p.position.x = (n - 3.5) * 1.25
			p.rotation.y = 0.9
			(p.get_meta("alive") as Node).process_mode = Node.PROCESS_MODE_DISABLED
			made.append(p)
			n += 1
		for m: String in OS.get_environment("MOVES").split(" ", false):
			var id := m.get_slice(":", 0)
			for p: Node3D in made:
				var anim := p.get_node("AnimationPlayer") as AnimationPlayer
				if not anim.has_animation(id):
					print("no movement ", id)
					break
				anim.play(id)
				anim.seek(anim.get_animation(id).length * float(m.get_slice(":", 1)), true)
				anim.pause()
			cam.position = Vector3(0, 1.5, 11.5)
			cam.look_at(Vector3(0, 0.85, 0))
			for i in 4:
				await process_frame
			root.get_texture().get_image().save_png("%s/moves_%s_%s.png" % [OS.get_environment("SHOT_DIR"), body, id])
		for p: Node3D in made:
			p.free()
	quit()
