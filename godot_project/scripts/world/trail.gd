extends CPUParticles3D
## What the wheels throw up behind a vehicle: dust, spray or the smoke of tyres. One small cloud for each vehicle that needs it.

const Smoke := preload("res://scripts/world/smoke.gd")
const Wreck := preload("res://scripts/systems/wreck.gd")

var shown := ""
var plain: Material

func _init() -> void:
	amount = 40
	lifetime = 0.9
	local_coords = false
	emitting = false
	emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	direction = Vector3(0, 0.5, -1)
	spread = 28.0
	angular_velocity_min = -50.0
	angular_velocity_max = 50.0
	var q := QuadMesh.new()
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = Wreck._soft()
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	q.material = m
	plain = m
	mesh = q
	var grow := Curve.new()
	grow.max_value = 3.0
	grow.add_point(Vector2(0, 0.5))
	grow.add_point(Vector2(1, 2.6))
	scale_amount_curve = grow
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func show_as(kind: String, tint: Color, on: bool, speed: float) -> void:
	emitting = on
	if not on:
		return
	Smoke.trails(self, global_basis.z.normalized() * speed)
	initial_velocity_min = speed * 0.08
	initial_velocity_max = speed * 0.22
	if shown == kind + tint.to_html():
		return
	shown = kind + tint.to_html()
	var spray := kind == "spray"
	(mesh as QuadMesh).material = plain if spray else Smoke.look("wisp")
	anim_offset_min = 0.0 if spray else 0.2
	anim_offset_max = 0.0 if spray else 0.4
	anim_speed_min = 0.0 if spray else 0.55
	anim_speed_max = 0.0 if spray else 0.6
	(mesh as QuadMesh).size = Vector2.ONE * (0.38 if spray else 0.95)
	gravity = Vector3(0, -3.5 if spray else 0.25, 0)
	lifetime = 0.55 if spray else 1.3
	var g := Gradient.new()
	var strong := 0.42 if spray else 0.55
	g.set_color(0, Color(tint if not spray else Color("cfd8de"), strong))
	g.set_color(1, Color(tint if not spray else Color("cfd8de"), 0.0))
	color_ramp = g
