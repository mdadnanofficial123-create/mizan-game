extends SceneTree
## The game's own clips as a sheet of stills, one row for each clip. Run it once with BAKED=off and once without to compare.
## Env: CLIPS "phone_use,car_in", BODY adult_m, VIEW 0 half from the front, 1 side, 2 close to the right hand from outside, 5 from inside, 6 both hands, 7 them from the eyes, 8 from ahead and below, OUT the picture, SHOTS 8.
## FILM "phone_use:7:4,ladder_up:2:4" (clip, view, seconds) with --write-movie --fixed-fps 30 plays them instead.
const Look := preload("res://scripts/world/character_look.gd")
const Held := preload("res://scripts/world/held.gd")

func _initialize() -> void:
	await process_frame
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("b9c4cc")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("c8d4e0")
	env.environment.ambient_light_energy = 0.6
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.85, 0.7, 0)
	sun.shadow_enabled = true
	world.add_child(sun)
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	ground.mesh.size = Vector2(60, 60)
	world.add_child(ground)
	var body := OS.get_environment("BODY") if OS.has_environment("BODY") else "adult_m"
	var n := Look.person(body.left(-2), {"female": body.ends_with("_f"), "pick": 3})
	world.add_child(n)
	for c in n.find_children("*", "SkeletonModifier3D", true, false):
		c.active = false
	var cam := Camera3D.new()
	cam.fov = 30
	world.add_child(cam)
	cam.current = true
	var sk := Look.skeleton_of(n)
	var anim := n.get_node("AnimationPlayer") as AnimationPlayer
	var clips := OS.get_environment("CLIPS").split(",")
	var shots := int(OS.get_environment("SHOTS")) if OS.has_environment("SHOTS") else 8
	var view := int(OS.get_environment("VIEW"))
	if OS.has_environment("FILM"):
		await film(n, sk, anim, cam)
		quit()
		return
	var out := Image.create(shots * 240, clips.size() * 300, false, Image.FORMAT_RGB8)
	for c in clips.size():
		var phone: Node3D = null
		if clips[c].begins_with("phone"):
			phone = Held.phone(n)
			phone.transform = Held.lies(n)
		for i in shots:
			var t := anim.get_animation(clips[c]).length * (i + 0.5) / shots
			anim.play(clips[c])
			anim.seek(t, true)
			anim.pause()
			await process_frame
			aim(sk, cam, view)
			for w in 2:
				await process_frame
			var im := root.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			var wide := im.get_height() * 240 / 300
			im = im.get_region(Rect2i((im.get_width() - wide) / 2, 0, wide, im.get_height()))
			im.resize(240, 300, Image.INTERPOLATE_LANCZOS)
			out.blit_rect(im, Rect2i(0, 0, 240, 300), Vector2i(i * 240, c * 300))
		Held.drop(phone)
	out.save_png(OS.get_environment("OUT"))
	print("SAY done %d clips" % clips.size())
	quit()

func aim(sk: Skeleton3D, cam: Camera3D, view: int) -> void:
	var at := func(b: String) -> Vector3: return sk.global_transform * sk.get_bone_global_pose(sk.find_bone(b)).origin
	var hips: Vector3 = at.call("hips")
	var hand: Vector3 = at.call("fingers1.R")
	var look := Vector3(hips.x, hips.y - 0.05, hips.z)
	match view:
		11:  # From behind, the whole person.
			cam.position = hips + Vector3(0, 0.1, -3.4)
			look = hips - Vector3(0, 0.05, 0)
		0: cam.position = look + Vector3(-2.2, 0.5, 3.4)
		1: cam.position = look + Vector3(-4.0, 0.3, 0.2)
		2: look = hand; cam.position = hand + Vector3(-0.75, 0.25, 0.75)
		5: look = hand; cam.position = hand + Vector3(0.75, 0.3, 0.8)
		6: look = (hand + at.call("fingers1.L")) / 2.0; cam.position = look + Vector3(0.45, 0.75, 1.0)
		7: look = (hand + at.call("fingers1.L")) / 2.0; cam.position = look + Vector3(0.05, 0.45, -0.05); cam.near = 0.02
		8: look = (hand + at.call("fingers1.L")) / 2.0; cam.position = look + Vector3(0.1, -0.12, 0.62); cam.near = 0.02
	cam.look_at(look, Vector3.BACK if view == 7 else Vector3.UP)

func film(n: Node3D, sk: Skeleton3D, anim: AnimationPlayer, cam: Camera3D) -> void:
	for part: String in OS.get_environment("FILM").split(","):
		var id := part.get_slice(":", 0)
		var long := anim.get_animation(id).length
		var phone: Node3D = null
		if id.begins_with("phone"):
			phone = Held.phone(n)
			phone.transform = Held.lies(n)
		for f in int(float(part.get_slice(":", 2)) * 30.0):
			anim.play(id)
			anim.seek(fmod(f / 30.0, long), true)
			anim.pause()
			aim(sk, cam, int(part.get_slice(":", 1)))
			await process_frame
		Held.drop(phone)
