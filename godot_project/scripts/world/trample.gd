extends Node
## Grass, flowers and crops that were run over lie flat and stand up again slowly. Wheels and feet leave their mark in one small
## picture that all plants read (assets/shaders/trample.gdshaderinc). Bushes break, and what grows high leaves bits behind.

const Car := preload("res://scripts/world/car.gd")
const Flora := preload("res://scripts/world/flora.gd")
const Kit := preload("res://scripts/world/kit.gd")
const DOTS := 256
const STEP := 0.2
const MEND := 180.0  # Seconds until a broken bush has grown again, when nobody is near.
## The colours of the bits.
const BITS := {"wheat": ["d9b95c", "b8923f"], "maize": ["7f9a45", "c9b45a"], "sunflower": ["e8b52c", "5f7d35"], "cabbage": ["8fae6b", "b9cf9a"], "tulip": ["c4413c", "6f9148"], "lavender": ["8a74b8", "7d9066"], "rose": ["b9354a", "4f7038"], "marigold": ["e8922c", "5f8038"], "petunia": ["c25a9a", "5f8038"], "drygrass": ["cdb577", "a98e52"]}
const LEAF := ["58793a", "7a9a4c"]

var game: Node3D
var clock := 1.0
var image := Image.create_empty(DOTS, DOTS, false, Image.FORMAT_RGBAF)
var picture: ImageTexture
var stale := false
var wait := 0.0
var last := {}  # Who: where the last mark was made.
var broken: Array[Dictionary] = []
var bits_wait := 0.0
var marks := 0
var bare := false  # On a road nothing lies flat, so no picture goes to the graphics card.

func _ready() -> void:
	picture = ImageTexture.create_from_image(image)
	RenderingServer.global_shader_parameter_set("trample", picture)

func _physics_process(delta: float) -> void:
	clock += delta
	bits_wait -= delta
	RenderingServer.global_shader_parameter_set("trample_now", clock)
	var mode: String = game.rides.mode
	var c: CharacterBody3D = game.rides.under_way()
	if c:
		if c.fall <= 0.0 and c.flood <= 0.0:
			bare = c.under in ["asphalt", "paving"]
			_vehicle(c, c.spec["model"], c.velocity, c)
			bare = false
	elif mode in ["", "bike"] and game.player.is_on_floor():
		_foot(game.player, 0.62 if mode == "" else 0.8)
	for other: Dictionary in game.world.traffic.cars:
		if other.has("chase") and not other.has("wreck") and other["node"].global_position.distance_squared_to(game.player.global_position) < 3600.0:
			_vehicle(other["node"], other["kind"], other["node"].global_basis.z * float(other["v"]), null)
	wait -= delta
	if stale and wait <= 0.0:
		wait = 0.1
		stale = false
		picture.update(image)
	for i in range(broken.size() - 1, -1, -1):
		_mend(i)

func _foot(n: Node3D, hard: float) -> void:
	var at := n.global_position
	var way: Vector3 = at - last.get(n, at + Vector3(9, 0, 0))
	way.y = 0.0
	if way.length() < 0.25:
		return
	if way.length() < 3.0:
		press(at, atan2(way.x, way.z), 0.24, hard)
	last[n] = at

func _vehicle(n: Node3D, kind: String, v: Vector3, mine: CharacterBody3D) -> void:
	var at := n.global_position
	var was: Vector3 = last.get(n, Vector3(1e6, 0, 0))
	var far := at.distance_to(was)
	if far < STEP:
		return
	last[n] = at
	if far > 4.0:
		return
	var way := atan2(v.x, v.z)
	var turn := Basis(Vector3.UP, n.global_rotation.y)
	var all := Car.parts(kind)
	var steps := ceili(far / STEP)
	for i in steps:
		var back := (was - at) * (float(i) / steps)
		for id: String in all:
			if id.begins_with("wheel"):
				var w: Vector3 = all[id][1].origin
				press(at + back + turn * Vector3(w.x, 0, w.z), way, 0.22, 1.0)
	# What is higher than the floor of the car bends under it, but not as far as under the wheels.
	var size: Vector3 = Car.SIZE[kind]
	var nose := at + turn * Vector3(0, 0, size.z / 2.0 * signf(v.dot(turn.z) + 0.001))
	if size.x > 1.0:
		for k in 5:
			press(nose + turn * Vector3((k - 2) * size.x * 0.2, 0, 0), way, 0.2, 0.55)
	_run_over(nose, turn, size, v, mine)

## Presses down whatever grows here. A light touch never lifts what was pressed hard just before.
func press(at: Vector3, way: float, r: float, hard: float) -> void:
	if bare:
		return
	var from := Vector2i(floori((at.x - r) * 4.0), floori((at.z - r) * 4.0))
	var to := Vector2i(floori((at.x + r) * 4.0), floori((at.z + r) * 4.0))
	for x in range(from.x, to.x + 1):
		for z in range(from.y, to.y + 1):
			var id := float((((x >> 8) * 7 + (z >> 8) * 13) & 63) + 1)
			var old := image.get_pixel(x & 255, z & 255)
			if old.a == id and old.b > hard and clock - old.r < 20.0:
				continue
			# Already down: it does not start again from standing.
			var since := clock - (0.12 if old.a == id and clock - old.r < 5.0 else 0.0)
			image.set_pixel(x & 255, z & 255, Color(since, way, hard, id))
	marks += 1
	stale = true

func flat_at(at: Vector3) -> float:
	var x := floori(at.x * 4.0)
	var z := floori(at.z * 4.0)
	var c := image.get_pixel(x & 255, z & 255)
	return c.b if c.a == float((((x >> 8) * 7 + (z >> 8) * 13) & 63) + 1) else 0.0

func _run_over(nose: Vector3, turn: Basis, size: Vector3, v: Vector3, mine: CharacterBody3D) -> void:
	if v.length() < 1.5:
		return
	for k in 3:
		var p := nose + turn * Vector3((k - 1) * size.x * 0.35, 0, 0)
		var kind: String = Flora.grown.get(Vector2i(floori(p.x), floori(p.z)), "")
		if kind != "":
			if bits_wait <= 0.0:
				bits_wait = 0.13
				bits(p + Vector3(0, 0.35, 0), BITS.get(kind, LEAF), 9, v)
				if marks % 3 == 0:
					game.sound.play("step_grass", p, 2.0, randf_range(0.85, 1.15))
			if mine and kind in ["maize", "wheat", "sunflower"]:  # A field holds it back.
				mine.speed = move_toward(mine.speed, signf(mine.speed) * 5.0, 0.06) if absf(mine.speed) > 5.0 else mine.speed
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for b: Dictionary in Flora.bushes.get(Vector2i(floori(nose.x / 4.0) + dx, floori(nose.z / 4.0) + dz), []):
				if b.has("broken") or not is_instance_valid(b["node"]):
					continue
				var n: Node3D = b["node"]
				if not n.is_inside_tree() or absf(n.global_position.y - nose.y) > 0.8:
					continue
				var to := turn.inverse() * (n.global_position - nose)
				if absf(to.x) < size.x / 2.0 + float(b["wide"]) * 0.35 and absf(to.z) < 0.5 + float(b["wide"]) * 0.3:
					crush(b, v)
					if mine:
						mine.speed *= 0.86

## A bush under the wheels: branches break, leaves fly, and a flat heap is left.
func crush(b: Dictionary, v: Vector3) -> void:
	var n: Node3D = b["node"]
	b["broken"] = clock
	b["rest"] = n.transform
	broken.append(b)
	bits(n.global_position + Vector3(0, float(b["high"]) * 0.5, 0), LEAF + ["6b5138"], 34, v)
	game.sound.play("chop", n.global_position, -4.0, 1.25)
	game.sound.play("step_grass", n.global_position, 4.0, 0.8)
	var way := v.normalized()
	var axis := Vector3.UP.cross(way).normalized()
	var lies: Basis = Basis.from_scale(Vector3(1.2, 0.26, 1.2)) * Basis(axis, 0.5) * (b["rest"] as Transform3D).basis
	n.create_tween().tween_property(n, "transform", Transform3D(lies, n.position + n.get_parent_node_3d().global_basis.inverse() * way * 0.25), 0.16)

func _mend(i: int) -> void:
	var b := broken[i]
	if not is_instance_valid(b["node"]):
		broken.remove_at(i)
	elif clock - float(b["broken"]) > MEND and (b["node"] as Node3D).global_position.distance_to(game.player.global_position) > 90.0:
		b["node"].transform = b["rest"]
		b.erase("broken")
		broken.remove_at(i)

func morning() -> void:
	for b in broken:
		if is_instance_valid(b["node"]):
			b["node"].transform = b["rest"]
		b.erase("broken")
	broken.clear()

static var _scrap: ArrayMesh

## Bits of leaves and stalks that fly up and come down.
func bits(at: Vector3, colors: Array, amount: int, push: Vector3) -> void:
	if _scrap == null:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-0.018, -0.05, 0), Vector3(0.022, -0.01, 0.008), Vector3(0.0, 0.06, 0), Vector3(-0.018, -0.05, 0), Vector3(0.0, 0.06, 0), Vector3(-0.024, 0.01, 0.008)])
		a[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
		_scrap = ArrayMesh.new()
		_scrap.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 0.9
		_scrap.surface_set_material(0, m)
	var p := CPUParticles3D.new()
	p.mesh = _scrap
	p.amount = amount
	p.lifetime = 1.5
	p.one_shot = true
	p.explosiveness = 0.92
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.45, 0.2, 0.45)
	p.direction = (push.normalized() + Vector3(0, 1.1, 0)).normalized()
	p.spread = 48.0
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 1.8 + minf(push.length() * 0.28, 3.5)
	p.gravity = Vector3(0, -5.5, 0)
	p.damping_min = 0.6
	p.damping_max = 1.8
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.angular_velocity_min = -400.0
	p.angular_velocity_max = 400.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.6
	var g := Gradient.new()
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	g.set_color(0, Color(colors[0]))
	g.set_color(1, Color(colors[-1]))
	for i in range(1, colors.size()):
		g.add_point(float(i) / colors.size(), Color(colors[i]))
	p.color_initial_ramp = g
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	game.add_child(p)
	p.global_position = at
	p.emitting = true
	get_tree().create_timer(2.0, false).timeout.connect(p.queue_free)
