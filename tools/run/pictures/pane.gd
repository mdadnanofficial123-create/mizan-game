extends SceneTree
## Small see-through things behind and before a long pane: above in the order of before, below as it is. OUT=<file.png>
## Left to right: person and lettering behind the pane, the same in front of it, a person fading in.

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
	var Kit: GDScript = load("res://scripts/world/kit.gd")
	var sheet := Image.create(1920, 1080, false, Image.FORMAT_RGB8)
	var glass: StandardMaterial3D = load("res://scripts/world/car.gd").glass()
	var p := Look.person("adult", MEN[0])
	root.add_child(p)
	(p.get_meta("alive") as Node).process_mode = Node.PROCESS_MODE_DISABLED
	var anim := p.get_node("AnimationPlayer") as AnimationPlayer
	anim.play("idle")
	anim.seek(0.6, true)
	anim.pause()
	var y := Look.height(p) * 0.9
	var sign: Label3D = Kit.letters()
	sign.text = "Market"
	sign.pixel_size = 0.004
	sign.position = Vector3(0.45, y, 0)
	root.add_child(sign)
	var pane := MeshInstance3D.new()
	pane.mesh = BoxMesh.new()
	(pane.mesh as BoxMesh).size = Vector3(9, 1.2, 0.02)
	pane.material_override = glass
	root.add_child(pane)
	cam.fov = 30
	cam.position = Vector3(0.25, y, 2.2)
	cam.look_at(Vector3(0.25, y, 0))
	var hair: ShaderMaterial = Look._material(1)
	var now: Shader = hair.shader
	var before := Shader.new()
	before.code = now.code.replace(", depth_prepass_alpha", "")
	for row in 2:
		hair.shader = before if row == 0 else now
		hair.render_priority = 0 if row == 0 else -1
		sign.alpha_cut = Label3D.ALPHA_CUT_DISABLED if row == 0 else Label3D.ALPHA_CUT_OPAQUE_PREPASS
		sign.render_priority = 0 if row == 0 else -1
		sign.outline_render_priority = -1 if row == 0 else -2
		for k in 3:
			pane.visible = k < 2
			pane.position = Vector3(4.4, y + 0.1, 0.4) if k == 0 else Vector3(0.3, y + 0.1, -0.3)  # Its middle is farther off than what is behind it; then nearer than it seems.
			for m: GeometryInstance3D in p.find_children("*", "GeometryInstance3D", true, false):
				m.transparency = 0.5 if k == 2 else 0.0
			for i in 6:
				await process_frame
			var im := root.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			im = im.get_region(Rect2i(im.get_width() / 2 - im.get_height() * 16 / 27, 0, im.get_height() * 32 / 27, im.get_height()))
			im.resize(640, 540, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(im, Rect2i(0, 0, 640, 540), Vector2i(k * 640, row * 540))
	sheet.save_png(OS.get_environment("OUT"))
	print("DONE")
	quit()
