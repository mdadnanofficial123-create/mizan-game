extends Node3D
## Wind, grass, falling leaves, rain and its splashes. The weather decides how strong each of them is.

const Kit := preload("res://scripts/world/kit.gd")
const TILE := 13.0
const GRASS := [Color("6f9150"), Color("8f9a62"), Outskirts.MEADOW]

var world: Node3D
var follow: Node3D  # The player.
var leaves: GPUParticles3D
var drops: GPUParticles3D
var roofs: GPUParticlesCollisionHeightField3D
var rng := RandomNumberGenerator.new()
var wind := Vector3(0.8, 0.35, 0.5)  # x and z give the way it blows, y how strongly.
var rain := 0.0
var wet := 0.0

func setup(w: Node3D, who: Node3D) -> void:
	world = w
	follow = who
	rng.seed = 5
	_grass()
	leaves = _falling_leaves()
	drops = _rain()
	roofs = GPUParticlesCollisionHeightField3D.new()
	roofs.size = Vector3(56, 60, 56)
	roofs.resolution = GPUParticlesCollisionHeightField3D.RESOLUTION_512
	roofs.update_mode = GPUParticlesCollisionHeightField3D.UPDATE_MODE_WHEN_MOVED
	roofs.visible = false
	add_child(roofs)

static var blown := 0.0  # The way of the wind so far, for the shaders.

func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set("wet", 0.0)
	RenderingServer.global_shader_parameter_set("rain_now", 0.0)

func _process(delta: float) -> void:
	wet = move_toward(wet, 1.0 if rain > 0.1 else 0.0, delta * (0.06 if rain > 0.1 else 0.012))
	RenderingServer.global_shader_parameter_set("wind", wind)
	blown += wind.y * delta
	RenderingServer.global_shader_parameter_set("wind_way", blown)
	RenderingServer.global_shader_parameter_set("wet", wet)
	RenderingServer.global_shader_parameter_set("rain_now", rain)
	if world and world.has_meta("sails"):
		(world.get_meta("sails") as Node3D).rotate_object_local(Vector3.BACK, delta * wind.y * 0.9)
	if follow == null:
		return
	var at := follow.global_position
	RenderingServer.global_shader_parameter_set("walker_at", at)
	var eye := get_viewport().get_camera_3d()
	_lay(eye.global_position if eye else at)
	var wet_eye: Dictionary = world.water_at(eye.global_position) if world and eye else {}
	drops.visible = wet_eye.is_empty() or eye.global_position.y > float(wet_eye["level"])  # Rain ends where the water begins.
	drops.emitting = rain > 0.02
	drops.amount_ratio = clampf(rain, 0.05, 1.0)
	roofs.visible = drops.emitting
	drops.global_position = at + Vector3(-wind.x * wind.y * 3.0, 13.0, -wind.z * wind.y * 3.0)
	if Vector2(roofs.global_position.x - at.x, roofs.global_position.z - at.z).length() > 6.0:
		roofs.global_position = Vector3(roundf(at.x / 4.0) * 4.0, 28.0, roundf(at.z / 4.0) * 4.0)
	_leaves_near(at)
	leaves.visible = not world.is_indoors(eye.global_position if eye else at)

## Leaves only fall where there are trees, and more of them in a strong wind.
func _leaves_near(at: Vector3) -> void:
	var best := Vector3.ZERO
	var count := 0
	for t: Vector3 in world.trees:
		var d := Vector2(t.x - at.x, t.z - at.z).length()
		if d < 18.0:
			best += t
			count += 1
	leaves.emitting = count > 0
	if count > 0:
		var mid := best / count
		leaves.global_position = Vector3(lerpf(mid.x, at.x, 0.4), 4.2, lerpf(mid.z, at.z, 0.4))
		leaves.amount_ratio = clampf(count * 0.08 + wind.y * 0.45, 0.1, 1.0)
		(leaves.process_material as ParticleProcessMaterial).gravity = Vector3(wind.x * wind.y * 1.4, -0.75, wind.z * wind.y * 1.4)

func _falling_leaves() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 110
	p.lifetime = 6.5
	p.preprocess = 5.0
	p.visibility_aabb = AABB(Vector3(-22, -8, -22), Vector3(44, 14, 44))
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(13, 0.9, 13)
	m.direction = Vector3(1, -0.3, 0.4)
	m.initial_velocity_min = 0.1
	m.initial_velocity_max = 0.5
	m.gravity = Vector3(0.3, -0.75, 0.2)
	m.damping_min = 0.5
	m.damping_max = 0.9
	m.angle_min = -180
	m.angle_max = 180
	m.angular_velocity_min = -160
	m.angular_velocity_max = 160
	m.particle_flag_rotate_y = true
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 0.7
	m.turbulence_noise_scale = 3.0
	m.turbulence_influence_min = 0.04
	m.turbulence_influence_max = 0.12
	var g := Gradient.new()
	g.colors = PackedColorArray([Color("7d9a3e"), Color("c9a03a"), Color("b5622e"), Color("8a6a35")])
	g.offsets = PackedFloat32Array([0.0, 0.4, 0.75, 1.0])
	var gt := GradientTexture1D.new()
	gt.gradient = g
	m.color_initial_ramp = gt
	p.process_material = m
	var o := PackedVector3Array()
	for tri: Array in [[Vector3(0, 0, -0.07), Vector3(0.035, 0.012, 0), Vector3(0, 0, 0.07)], [Vector3(0, 0, -0.07), Vector3(0, 0, 0.07), Vector3(-0.035, 0.012, 0)]]:
		o.append_array(tri)
	var mesh := Kit.faceted(o)
	var look := StandardMaterial3D.new()
	look.vertex_color_use_as_albedo = true
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	look.roughness = 0.9
	Kit.real(mesh).surface_set_material(0, look)
	p.draw_pass_1 = mesh
	add_child(p)
	return p

func _rain() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 5200
	p.lifetime = 1.15
	# A drop falls a quarter of a metre in one step, and stops 0.35 m above what it hits, so none gets below a ceiling.
	p.fixed_fps = 60
	p.collision_base_size = 0.35
	p.emitting = false
	p.visibility_aabb = AABB(Vector3(-20, -18, -20), Vector3(40, 24, 40))
	p.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Y_TO_VELOCITY
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(15, 1.5, 15)
	m.direction = Vector3(0.12, -1, 0.08)
	m.spread = 1.5
	m.initial_velocity_min = 13.0
	m.initial_velocity_max = 16.0
	m.gravity = Vector3(0, -5, 0)
	m.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT
	m.sub_emitter_mode = ParticleProcessMaterial.SUB_EMITTER_AT_COLLISION
	m.sub_emitter_amount_at_collision = 1
	p.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2(0.010, 0.44)
	var look := StandardMaterial3D.new()
	look.albedo_color = Color(0.78, 0.86, 0.93, 0.34)
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	# A drop right before the eye goes by too fast to be seen. Without this it was a thick white stick.
	look.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	look.distance_fade_min_distance = 0.5
	look.distance_fade_max_distance = 2.6
	q.material = look
	p.draw_pass_1 = q
	add_child(p)
	var s := GPUParticles3D.new()
	s.amount = 1400
	s.lifetime = 0.22
	s.emitting = false
	s.visibility_aabb = p.visibility_aabb
	var sm := ParticleProcessMaterial.new()
	sm.direction = Vector3.UP
	sm.spread = 60
	sm.initial_velocity_min = 0.5
	sm.initial_velocity_max = 1.3
	sm.gravity = Vector3(0, -9, 0)
	s.process_material = sm
	var dot := QuadMesh.new()
	dot.size = Vector2(0.03, 0.03)
	var white := look.duplicate() as StandardMaterial3D
	white.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	white.albedo_color = Color(0.85, 0.92, 0.97, 0.5)
	dot.material = white
	s.draw_pass_1 = dot
	p.add_child(s)
	p.sub_emitter = NodePath(str(p.get_path_to(s)))
	return p

## Grass on every lawn and meadow. A picture of the whole city says where it grows and in which colour. Tiles of blades
## are laid out round the player only, and the shader hides those that would stand on a path or in a house.
func _grass() -> void:
	var shapes: Array = world.map_shapes.duplicate()
	shapes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["size"].x * a["size"].y > b["size"].x * b["size"].y)
	var all := Rect2(0, 0, 1, 1)
	for s: Dictionary in shapes:
		if GRASS.has(Color(s["color"], 1.0)):
			all = all.merge(Rect2(s["at"] - s["size"] / 2.0, s["size"]))
	lawn_area = all.grow(2.0)
	var im := Image.create(int(lawn_area.size.x / GRAIN), int(lawn_area.size.y / GRAIN), false, Image.FORMAT_RGBA8)
	for pass_no in 2:  # Walls last, whatever their size.
		for s: Dictionary in shapes:
			if (pass_no == 1) != bool(s["wall"]):
				continue
			var tint := Color(s["color"], 1.0)
			var green: bool = GRASS.has(tint)
			var r := Rect2(s["at"] - s["size"] / 2.0, s["size"]).grow(0.0 if green else 0.15)
			var from := ((r.position - lawn_area.position) / GRAIN).round()
			var to := ((r.end - lawn_area.position) / GRAIN).round()
			im.fill_rect(Rect2i(Vector2i(from), Vector2i(to - from)), tint if green else Color(0, 0, 0, 0))
			if green:
				for x in range(floori(r.position.x / TILE), floori(r.end.x / TILE) + 1):
					for z in range(floori(r.position.y / TILE), floori(r.end.y / TILE) + 1):
						lawn_tiles[Vector2i(x, z)] = true
	var pond := Vector2i((Vector2(-20, 66) - lawn_area.position) / GRAIN)
	var reach := int(9.6 / GRAIN)
	for x in range(-reach, reach + 1):
		for z in range(-reach, reach + 1):
			var p := pond + Vector2i(x, z)
			if x * x + z * z < reach * reach and Rect2i(Vector2i.ZERO, im.get_size()).has_point(p):
				im.set_pixelv(p, Color(0, 0, 0, 0))
	lawn = im
	Undergrowth.grow(world, self, grows)
	blades = ShaderMaterial.new()
	blades.shader = load("res://assets/shaders/blades.gdshader")
	blades.set_shader_parameter("lawns", ImageTexture.create_from_image(im))
	blades.set_shader_parameter("area", Vector4(lawn_area.position.x, lawn_area.position.y, lawn_area.size.x, lawn_area.size.y))
	if world.wide:
		blades.set_shader_parameter("hills", Outskirts.height_map())
		blades.set_shader_parameter("hills_at", Vector4(-94, 230, 188, 108))
	for form in 3:
		for lod in 2:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = Flora.meshes("grass")[form][lod]
			mm.instance_count = int(TILE * TILE * (7.5 if lod == 0 else 5.0))
			for i in mm.instance_count:
				mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1.0, rng.randf_range(0.65, 1.25), 1.0) * rng.randf_range(0.8, 1.3)), Vector3(rng.randf() - 0.5, 0, rng.randf() - 0.5) * TILE))
			mm.custom_aabb = AABB(Vector3(-TILE / 2.0, 0, -TILE / 2.0), Vector3(TILE, 1.0, TILE))
			lawn_forms.append(mm)

const Outskirts := preload("res://scripts/world/outskirts.gd")
const Flora := preload("res://scripts/world/flora.gd")
const Undergrowth := preload("res://scripts/world/undergrowth.gd")
const GRAIN := 0.5  # Metres per dot of the picture.
var lawn_area := Rect2()
var lawn: Image  # Where grass grows, one dot for each GRAIN.
var lawn_tiles := {}
var lawn_forms: Array[MultiMesh] = []
var blades: ShaderMaterial
var laid := {}  # Tile: its two nodes, for near and far.
var spare := []
var stood := Vector2i(99999, 0)

## Whether grass grows at this point (x, z).
func grows(p: Vector2) -> bool:
	var d := Vector2i(((p - lawn_area.position) / GRAIN).floor())
	return d.x >= 0 and d.y >= 0 and d.x < lawn.get_width() and d.y < lawn.get_height() and lawn.get_pixelv(d).a > 0.5

## Lays tiles where the camera is, and takes up those left behind.
func _lay(at: Vector3) -> void:
	var here := Vector2i(floori(at.x / TILE), floori(at.z / TILE))
	if here == stood:
		return
	stood = here
	const REACH := 5
	for key: Vector2i in laid.keys():
		if maxi(absi(key.x - here.x), absi(key.y - here.y)) > REACH:
			for n: Node3D in laid[key]:
				n.visible = false
			spare.append(laid[key])
			laid.erase(key)
	for x in range(-REACH, REACH + 1):
		for z in range(-REACH, REACH + 1):
			var key := here + Vector2i(x, z)
			if laid.has(key) or not lawn_tiles.has(key):
				continue
			var pair: Array = spare.pop_back() if spare.size() > 0 else [_tile(0.0, 26.0), _tile(26.0, 64.0), _wild()]
			var luck := absi(hash(key))
			var mid := (Vector2(key) + Vector2(0.5, 0.5)) * TILE
			var high := 0.0
			if world.wide and mid.y > 230.0:
				high = maxf(0.0, Outskirts.height(mid.x, mid.y))
			for lod in 2:
				var n: MultiMeshInstance3D = pair[lod]
				n.multimesh = lawn_forms[(luck % 3) * 2 + lod]
				n.transform = Transform3D(Basis(Vector3.UP, (luck / 3 % 4) * PI / 2.0), Vector3(mid.x, high, mid.y))
				n.extra_cull_margin = 6.0 if high > 0.0 or mid.y > 230.0 else 0.0
				n.visible = true
			_sow(pair[2], key, mid)
			laid[key] = pair

## Wild flowers and tall tufts between the blades of one tile.
func _wild() -> MultiMeshInstance3D:
	var n := MultiMeshInstance3D.new()
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.visibility_range_end = 50.0
	n.multimesh = MultiMesh.new()
	n.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	n.multimesh.custom_aabb = AABB(Vector3(-TILE / 2.0, 0, -TILE / 2.0), Vector3(TILE, 1.0, TILE))
	add_child(n)
	return n

func _sow(n: MultiMeshInstance3D, key: Vector2i, mid: Vector2) -> void:
	var luck := RandomNumberGenerator.new()
	luck.seed = hash(key) + 3
	var country := mid.y > 100.0
	var kind: String = (["tallgrass", "daisy", "tallgrass", "dandelion", "drygrass"] if country else ["daisy", "dandelion", "daisy", "weed"])[luck.randi() % (5 if country else 4)]
	var places := []
	for i in (16 if country else 7):
		var p := mid + (Vector2(luck.randf(), luck.randf()) - Vector2.ONE * 0.5) * (TILE - 1.0)
		if grows(p) and grows(p + Vector2(0.6, 0.6)) and grows(p - Vector2(0.6, 0.6)):
			var y := maxf(0.02, Outskirts.height(p.x, p.y)) if world.wide and p.y > 230.0 else 0.02
			places.append(Transform3D(Basis(Vector3.UP, luck.randf() * TAU).scaled(Vector3.ONE * luck.randf_range(0.7, 1.1)), Vector3(p.x - mid.x, y, p.y - mid.y)))
	n.visible = places.size() > 0
	n.multimesh.instance_count = 0
	n.multimesh.mesh = Flora.meshes(kind)[luck.randi() % 2][0]
	n.multimesh.instance_count = places.size()
	for i in places.size():
		n.multimesh.set_instance_transform(i, places[i])
	n.position = Vector3(mid.x, 0, mid.y)
	n.extra_cull_margin = 20.0 if mid.y > 230.0 else 0.0

func _tile(from: float, to: float) -> MultiMeshInstance3D:
	var n := MultiMeshInstance3D.new()
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.visibility_range_begin = from
	n.visibility_range_begin_margin = 5.0 if from > 0.0 else 0.0
	n.visibility_range_end = to
	n.visibility_range_end_margin = 5.0 if from == 0.0 else 12.0
	n.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	n.material_override = blades
	add_child(n)
	return n
