extends Node
## What happens where something meets water: splashes, rings and wakes, the current that takes swimmers along, wreckage that
## floats or sinks. How water carries a thing is in world/afloat.gd.

const Afloat := preload("res://scripts/world/afloat.gd")
const Ground := preload("res://scripts/world/ground.gd")
const RINGS := 14  # At one time. The oldest is used again.

var game: Node3D
var rings: Array[MeshInstance3D] = []
var next := 0
var stroke := 0.0
var foam: Array[CPUParticles3D] = []  # Behind the boat that is out: churned water, and a line of foam on either side.
var tidy := 5.0

func start() -> void:
	for i in RINGS:
		var m := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.orientation = PlaneMesh.FACE_Y
		m.mesh = q
		m.material_override = _ring_look()
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visible = false
		m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		game.world.add_child(m)
		rings.append(m)
	for b: RigidBody3D in game.world.loose:
		b.dipped.connect(func(force: float) -> void: splash(b.global_position, force))
	game.player.splashed.connect(func() -> void: splash(game.player.global_position + Vector3(0, 1, 0), clampf(-game.player.velocity.y * 6.0, 6.0, 40.0), false))
	for c: CharacterBody3D in game.rides.fleet:
		c.splashed.connect(func() -> void: splash(c.global_position, 90.0, false))

static var _look: GradientTexture2D

func _ring_look() -> StandardMaterial3D:
	if _look == null:
		_look = GradientTexture2D.new()
		_look.fill = GradientTexture2D.FILL_RADIAL
		_look.fill_from = Vector2(0.5, 0.5)
		_look.fill_to = Vector2(0.5, 0.0)
		_look.width = 128
		_look.height = 128
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.5, 0.66, 0.74, 0.84, 0.92, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 0.12), Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0.02), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0.1), Color(1, 1, 1, 0)])
		_look.gradient = g
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = _look
	m.roughness = 0.2
	m.render_priority = 2
	m.disable_receive_shadows = true
	return m

func ring(at: Vector3, wide: float, strong := 0.6, seconds := 1.6) -> void:
	var w: Dictionary = game.world.water_at(at)
	if w.is_empty() or at.distance_to(game.player.global_position) > 80.0:
		return
	var m := rings[next]
	next = (next + 1) % RINGS
	if m.has_meta("tween"):
		(m.get_meta("tween") as Tween).kill()
	m.visible = true
	m.global_position = Vector3(at.x, Afloat.height(w, at) + 0.05, at.z)
	m.scale = Vector3.ONE * wide * 0.25
	var look: StandardMaterial3D = m.material_override
	look.albedo_color = Color(0.92, 0.97, 1.0, strong)
	var t := create_tween().set_parallel()
	t.tween_property(m, "scale", Vector3.ONE * wide, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(m, "global_position", m.global_position + Afloat.current(w, at) * seconds, seconds)
	t.tween_property(look, "albedo_color:a", 0.0, seconds)
	t.chain().tween_callback(m.hide)
	m.set_meta("tween", t)

## `force` is about weight times speed: a ball 3, a crate 25, a person 40, a car 90 and more.
func splash(at: Vector3, force: float, loud := true) -> void:
	var w: Dictionary = game.world.water_at(at)
	if w.is_empty() or at.distance_to(game.player.global_position) > 80.0:
		return
	at.y = Afloat.height(w, at)
	var big := clampf(sqrt(force) / 5.0, 0.25, 2.4)
	ring(at, 2.4 * big + 0.8, 0.7, 1.2 + big * 0.5)
	if loud:
		game.sound.play("splash", at, clampf(-10.0 + 9.0 * big, -8.0, 6.0), clampf(1.4 - 0.3 * big, 0.7, 1.35))
	var p := CPUParticles3D.new()
	p.amount = int(16 + 34 * minf(big, 1.6))
	p.lifetime = 0.9
	p.one_shot = true
	p.explosiveness = 0.92
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.22 * big
	p.direction = Vector3.UP
	p.spread = 34.0
	p.initial_velocity_min = 1.2 * big
	p.initial_velocity_max = 3.6 * big + 0.6
	p.gravity = Vector3(0, -9.8, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.6
	var drop := SphereMesh.new()
	drop.radius = 0.028
	drop.height = 0.07
	drop.radial_segments = 6
	drop.rings = 3
	var look := StandardMaterial3D.new()
	look.albedo_color = Color(0.86, 0.94, 0.97, 0.75)
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.roughness = 0.1
	drop.material = look
	p.mesh = drop
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	game.world.add_child(p)
	p.global_position = at
	p.emitting = true
	get_tree().create_timer(1.4, false).timeout.connect(p.queue_free)

func _physics_process(delta: float) -> void:
	if not GameState.explore or rings.is_empty():
		return
	for w: Dictionary in game.world.waters:
		w["wind"] = game.nature.wind.y
	stroke -= delta
	tidy -= delta
	if tidy < 0.0:  # What the river has carried off comes back while nobody looks.
		tidy = 5.0
		for b: Variant in game.world.loose:
			if is_instance_valid(b) and b.wet and b.global_position.distance_to(b.start.origin) > 70.0 and b.global_position.distance_to(game.player.global_position) > 130.0 and b.start.origin.distance_to(game.player.global_position) > 60.0:
				b.reset()
	var p: CharacterBody3D = game.player
	if p.swimming:
		_swimmer(p, delta)
	var boat: Dictionary = game.city.boats.mine
	if boat.is_empty() != foam.is_empty():
		_foam(boat)
	for f in foam:
		f.emitting = absf(game.city.boats.speed) > 1.2
		var fast := absf(game.city.boats.speed) / 9.0
		f.initial_velocity_min = 0.35 + 0.45 * fast
		f.initial_velocity_max = 0.5 + 0.6 * fast
	for b: Variant in game.city.breakage.pieces:
		if is_instance_valid(b) and b.global_position.y < 0.0 and b.can_process():  # Not what has left the physics (heaps.gd).
			_piece(b, delta)

func _foam(boat: Dictionary) -> void:
	for f in foam:
		if is_instance_valid(f):
			f.emitting = false
			get_tree().create_timer(3.5, false).timeout.connect(f.queue_free)
	foam.clear()
	if boat.is_empty():
		return
	for side: float in [-1.0, 0.0, 1.0]:
		var f := CPUParticles3D.new()
		f.amount = 110 if side == 0.0 else 150
		f.lifetime = 2.2 if side == 0.0 else 3.0
		f.local_coords = false
		f.emitting = false
		f.position = Vector3(side * 0.62, 0.02, -1.75 if side == 0.0 else 0.9)
		f.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		f.emission_box_extents = Vector3(0.3, 0.0, 0.1) if side == 0.0 else Vector3(0.06, 0.0, 0.15)
		f.direction = Vector3(side, 0, -1.0 if side == 0.0 else 0.0)
		f.spread = 12.0
		f.flatness = 1.0
		f.gravity = Vector3.ZERO
		f.angle_min = -180.0
		f.angle_max = 180.0
		var q := QuadMesh.new()
		q.orientation = PlaneMesh.FACE_Y
		q.size = Vector2.ONE * (0.7 if side == 0.0 else 0.5)
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_texture = game.city.wreck._soft()
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.6
		m.render_priority = 2
		q.material = m
		f.mesh = q
		var grow := Curve.new()
		grow.max_value = 3.0
		grow.add_point(Vector2(0, 0.6))
		grow.add_point(Vector2(1, 2.4))
		f.scale_amount_curve = grow
		var fade := Gradient.new()
		fade.set_color(0, Color(0.93, 0.98, 1.0, 0.4 if side == 0.0 else 0.3))
		fade.set_color(1, Color(0.85, 0.94, 0.98, 0.0))
		f.color_ramp = fade
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		boat["node"].add_child(f)
		foam.append(f)

## The river takes a swimmer along, and a full bag is felt.
func _swimmer(p: CharacterBody3D, delta: float) -> void:
	var w: Dictionary = game.world.water_at(p.global_position)
	if w.is_empty():
		return
	var flow := Afloat.current(w, p.global_position)
	if flow != Vector3.ZERO and not p.frozen:
		p.move_and_collide(flow * delta)
	var load_: float = clampf(game.city.bag.weight() / maxf(1.0, game.city.bag.most()), 0.0, 1.0)
	var flat := Vector2(p.velocity.x, p.velocity.z).limit_length(2.4 * (1.0 - 0.3 * load_))
	p.velocity.x = flat.x
	p.velocity.z = flat.y
	if stroke <= 0.0:
		var speed := flat.length()
		stroke = 0.75 if speed > 0.4 else 1.5
		ring(p.global_position, 1.5 + speed * 0.5, 0.12 + 0.1 * speed, 1.7)

## Wood of a broken fence floats away, steel goes down.
func _piece(b: RigidBody3D, delta: float) -> void:
	var w: Dictionary = game.world.water_at(b.global_position)
	if w.is_empty():
		return
	var under := Afloat.carry(b, w, DENSITY / float(Ground.material(b.get_meta("of", "steel"))["density"]), 0.3, delta)
	if under > 0.0 and not b.has_meta("wet"):
		b.set_meta("wet", true)
		splash(b.global_position, b.mass * maxf(1.0, b.linear_velocity.length()) * 0.5)

const DENSITY := 1000.0
