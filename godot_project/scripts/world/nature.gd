extends Node3D
## Wind, grass, falling leaves, rain and its splashes. The weather decides how strong each of them is.

const Kit := preload("res://scripts/world/kit.gd")
const TILE := 16.0
const GRASS := [Color("6f9150"), Color("8f9a62")]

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
	roofs.size = Vector3(48, 40, 48)
	roofs.resolution = GPUParticlesCollisionHeightField3D.RESOLUTION_512
	roofs.update_mode = GPUParticlesCollisionHeightField3D.UPDATE_MODE_WHEN_MOVED
	roofs.visible = false
	add_child(roofs)

func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set("wet", 0.0)
	RenderingServer.global_shader_parameter_set("rain_now", 0.0)

func _process(delta: float) -> void:
	wet = move_toward(wet, 1.0 if rain > 0.1 else 0.0, delta * (0.06 if rain > 0.1 else 0.012))
	RenderingServer.global_shader_parameter_set("wind", wind)
	RenderingServer.global_shader_parameter_set("wet", wet)
	RenderingServer.global_shader_parameter_set("rain_now", rain)
	if world and world.has_meta("sails"):
		(world.get_meta("sails") as Node3D).rotate_object_local(Vector3.BACK, delta * wind.y * 0.9)
	if follow == null:
		return
	var at := follow.global_position
	RenderingServer.global_shader_parameter_set("walker_at", at)
	drops.emitting = rain > 0.02
	drops.amount_ratio = clampf(rain, 0.05, 1.0)
	roofs.visible = drops.emitting
	drops.global_position = at + Vector3(-wind.x * wind.y * 3.0, 13.0, -wind.z * wind.y * 3.0)
	if Vector2(roofs.global_position.x - at.x, roofs.global_position.z - at.z).length() > 9.0:
		roofs.global_position = Vector3(roundf(at.x / 4.0) * 4.0, 18.0, roundf(at.z / 4.0) * 4.0)
	_leaves_near(at)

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
	mesh.surface_set_material(0, look)
	p.draw_pass_1 = mesh
	add_child(p)
	return p

func _rain() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 5200
	p.lifetime = 1.15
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
	q.size = Vector2(0.011, 0.42)
	var look := StandardMaterial3D.new()
	look.albedo_color = Color(0.78, 0.86, 0.93, 0.34)
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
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

## Blades on every lawn, in tiles that are only drawn close by. Paths, houses and pitches stay clear.
func _grass() -> void:
	var tris := PackedVector3Array()
	for i in 5:
		var a := TAU * i / 5.0 + 0.4
		var root := Vector3(cos(a * 2.3), 0, sin(a * 2.3)) * 0.09
		var side := Vector3(cos(a), 0, sin(a)) * 0.017
		var tip := root + Vector3(cos(a + 1.2) * 0.07, 0.2 + 0.05 * (i % 3), sin(a + 1.2) * 0.07)
		tris.append_array([root - side, root + side, tip])
	var mesh := Kit.faceted(tris)
	var tiles := {}
	for s: Dictionary in world.map_shapes:
		var tint := Color(s["color"], 1.0)
		if not GRASS.has(tint) or s["wall"]:
			continue
		var area := Rect2(s["at"] - s["size"] / 2.0, s["size"])
		var over: Array[Rect2] = []
		for o: Dictionary in world.map_shapes:
			var r := Rect2(o["at"] - o["size"] / 2.0, o["size"]).grow(0.1)
			if o != s and Color(o["color"], 1.0) != tint and r.intersects(area) and o["size"].x * o["size"].y < s["size"].x * s["size"].y + 30.0:
				over.append(r)
		for i in mini(int(area.get_area() * 5.0), 16000):
			var p := area.position + Vector2(rng.randf(), rng.randf()) * area.size
			if p.distance_to(Vector2(-20, 66)) < 9.6 or over.any(func(r: Rect2) -> bool: return r.has_point(p)):
				continue
			var key := [Vector2i((p / TILE).floor()), tint]
			(tiles.get_or_add(key, []) as Array).append(p)
	for key: Array in tiles:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = tiles[key].size()
		var mid := (Vector2(key[0]) + Vector2(0.5, 0.5)) * TILE
		for i in mm.instance_count:
			var p: Vector2 = tiles[key][i]
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.35)), Vector3(p.x - mid.x, 0.02, p.y - mid.y)))
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.position = Vector3(mid.x, 0, mid.y)
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.visibility_range_end = 48.0
		n.visibility_range_end_margin = 8.0
		n.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/blades.gdshader")
		m.set_shader_parameter("tint", key[1])
		n.material_override = m
		add_child(n)
