extends Node
## Pictures of the goods, taken from their models in a small world of their own. Each is taken once and kept.
## of(id) gives a texture at once. It is empty for a frame or two and then shows the thing.

const Goods := preload("res://scripts/world/goods.gd")
const SIZE := 160

var made := {}
var waiting: Array[String] = []
var view: SubViewport
var stage: Node3D
var camera: Camera3D
var working := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if DisplayServer.get_name() == "headless":
		return
	view = SubViewport.new()
	view.size = Vector2i(SIZE, SIZE)
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(view)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("e8ecff")
	env.environment.ambient_light_energy = 0.42
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	view.add_child(env)
	for q: Array in [[Vector3(-50, -35, 0), 0.95, Color("fff1dc")], [Vector3(-15, 130, 0), 0.3, Color("cfe0ff")]]:
		var l := DirectionalLight3D.new()
		l.rotation_degrees = q[0]
		l.light_energy = q[1]
		l.light_color = q[2]
		view.add_child(l)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	view.add_child(camera)
	stage = Node3D.new()
	view.add_child(stage)

func of(id: String) -> Texture2D:
	if not made.has(id):
		var t := ImageTexture.create_from_image(Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8))
		made[id] = t
		waiting.append(id)
		if view and not working:
			_work.call_deferred()
	return made[id]

func _work() -> void:
	if working:
		return
	working = true
	while not waiting.is_empty():
		var id: String = waiting.pop_front()
		for c in stage.get_children():
			stage.remove_child(c)
			c.queue_free()
		var n := Goods.make(id)
		stage.add_child(n)
		if id in Goods.Arms.KINDS:  # Long and thin: laid across the picture.
			n.rotation.z = -0.75
		_aim(n)
		await get_tree().process_frame
		await get_tree().process_frame
		view.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		var img := view.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		(made[id] as ImageTexture).update(img)
	working = false

## Fits the thing into the picture, seen from a little above.
func _aim(n: Node3D) -> void:
	var look := Basis.from_euler(Vector3(deg_to_rad(-28), deg_to_rad(28), 0))
	var low := Vector3.INF
	var high := -Vector3.INF
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var t := Transform3D.IDENTITY
		var up: Node3D = mi
		while up != stage:
			t = up.transform * t
			up = up.get_parent()
		var b := mi.mesh.get_aabb()
		for i in 8:
			var p: Vector3 = look.inverse() * (t * b.get_endpoint(i))
			low = low.min(p)
			high = high.max(p)
	var mid := (low + high) / 2.0
	camera.basis = look
	camera.position = look * Vector3(mid.x, mid.y, high.z + 1.0)
	camera.near = 0.05
	camera.far = high.z - low.z + 3.0
	camera.size = maxf(maxf(high.x - low.x, high.y - low.y) * 1.08, 0.01)
