extends Node
## What comes out of the exhausts: thin when an engine idles, a puff when it starts or pulls away, blue and thick from a worn one,
## darker from heavy ones, and whiter in the cool of the morning. Only the vehicles close to the eye have any, never more than MOST.

const Car := preload("res://scripts/world/car.gd")
const MOST := 8
const NEAR := 42.0
const HEAVY := ["truck", "bus", "van", "pickup"]

var game: Node3D
var pool: Array[CPUParticles3D] = []
var takes: Array[Array] = []  # For each of them: [vehicle, pipe, kind, traffic car or null]
var look := 0.0
var since := 0.0  # Seconds since the player's engine was started.
var before := {}  # vehicle: speed, to see who pulls away

static var _mesh: QuadMesh

func _ready() -> void:
	for i in MOST:
		var p := CPUParticles3D.new()
		p.amount = 48
		p.lifetime = 1.5
		p.local_coords = false
		p.emitting = false
		p.direction = Vector3(0, 0.12, -1)
		p.spread = 9.0
		p.gravity = Vector3(0, 0.55, 0)
		p.damping_min = 0.8
		p.damping_max = 1.6
		p.angle_max = 360.0
		p.angular_velocity_min = -40.0
		p.angular_velocity_max = 40.0
		p.mesh = _quad()
		var grow := Curve.new()
		grow.max_value = 6.0
		grow.add_point(Vector2(0, 0.6))
		grow.add_point(Vector2(0.35, 2.3))
		grow.add_point(Vector2(1, 5.0))
		p.scale_amount_curve = grow
		p.scale_amount_min = 0.7
		p.scale_amount_max = 1.3
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 0.9))
		g.set_color(1, Color(1, 1, 1, 0.0))
		g.add_point(0.3, Color(1, 1, 1, 0.6))
		p.color_ramp = g
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(p)
		pool.append(p)
		takes.append([])

## A ragged wisp instead of a round ball, so that many of them run together into one cloud.
static func _wisp() -> Texture2D:
	var n := FastNoiseLite.new()
	n.seed = 7
	n.frequency = 0.045
	n.fractal_octaves = 3
	var im := Image.create(64, 64, true, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var far := Vector2(x - 31.5, y - 31.5).length() / 31.5
			var soft := pow(clampf(1.0 - far, 0.0, 1.0), 1.6)
			im.set_pixel(x, y, Color(1, 1, 1, clampf(soft * (0.75 + 1.1 * n.get_noise_2d(x, y)), 0.0, 1.0)))
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)

static func _quad() -> QuadMesh:
	if _mesh == null:
		_mesh = QuadMesh.new()
		_mesh.size = Vector2.ONE * 0.26
		var m := StandardMaterial3D.new()
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.vertex_color_use_as_albedo = true
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_texture = _wisp()
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_mesh.material = m
	return _mesh

func _physics_process(delta: float) -> void:
	var own: CharacterBody3D = game.rides.car if game.rides.mode == "drive" else null
	since = since + delta if own else 0.0
	look -= delta
	if look <= 0.0 or (own and takes.all(func(t: Array) -> bool: return t.is_empty() or t[0] != own)):
		look = 0.4
		_choose(own)
	for i in MOST:
		var t := takes[i]
		if t.is_empty() or not is_instance_valid(t[0]):
			takes[i] = []
			pool[i].emitting = false
			continue
		_blow(pool[i], t, delta)

## The nearest engines that run. Whoever has a cloud already keeps it.
func _choose(own: CharacterBody3D) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var want: Array[Array] = []
	if own and own.flood <= 0.0 and not (own.state.has("fuel") and float(own.state["fuel"]) <= 0.0):
		for i in Car.pipes(own.spec["model"]).size():
			want.append([-1.0 + i * 0.1, own, i, own.spec["model"], null])
	for c: Dictionary in game.world.traffic.cars:
		var far: float = c["node"].global_position.distance_to(cam.global_position)
		if far < NEAR and c["node"].visible and not Car.pipes(c["kind"]).is_empty():
			want.append([far, c["node"], 0, c["kind"], c])
	want.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	want = want.slice(0, MOST)
	for i in MOST:  # Let go of those that are not among them, and strike out those that are served.
		var t := takes[i]
		if t.is_empty():
			continue
		var stays := false
		for w in want:
			if is_instance_valid(t[0]) and w[1] == t[0] and w[2] == t[1]:
				want.erase(w)
				stays = true
				break
		if not stays:
			takes[i] = []
			pool[i].emitting = false
	for w in want:
		var free := takes.find([])
		if free < 0:
			break
		takes[free] = [w[1], w[2], w[3], w[4]]
	for n: Variant in before.keys():
		if not is_instance_valid(n) or not takes.any(func(t: Array) -> bool: return not t.is_empty() and t[0] == n):
			before.erase(n)

func _blow(p: CPUParticles3D, t: Array, delta: float) -> void:
	var n: Node3D = t[0]
	var own: bool = t[3] == null
	var v: float = absf(n.speed) if own else float(t[3]["v"])
	p.global_transform = Transform3D(n.global_basis.orthonormalized(), n.global_transform * (Car.pipes(t[2])[t[1]] as Vector3))
	var gains := clampf((v - float(before.get(n, v))) / maxf(delta, 0.001) / 5.0, 0.0, 1.0)
	if t[1] == Car.pipes(t[2]).size() - 1 or not own:
		before[n] = v
	var thick := 0.15 + 0.2 * gains * clampf(1.4 - v / 14.0, 0.35, 1.0)
	var tint := Color("a9adb2")
	if t[2] in HEAVY:
		thick *= 1.35
		tint = Color("77787c")
	var hour: float = PrayerClock.hour
	if hour < 8.0 or hour > 21.0:  # Cool air shows the breath of an engine.
		thick *= 1.3
		tint = tint.lerp(Color("dfe3e8"), 0.5)
	if own:
		if since < 0.9:  # The starter still turns.
			p.emitting = false
			return
		thick += 0.25 * clampf(1.9 - since, 0.0, 1.0)
		var worn := clampf((70.0 - float(n.state.get("engine", 100.0))) / 60.0, 0.0, 1.0)
		thick += 0.3 * worn
		tint = tint.lerp(Color("6f7683"), worn * 0.8)
	p.color = Color(tint, minf(thick, 0.7))
	p.initial_velocity_min = 0.7 + 1.3 * gains
	p.initial_velocity_max = 1.2 + 2.2 * gains
	p.emitting = true
