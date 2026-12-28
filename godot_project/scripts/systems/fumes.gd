extends Node
## What comes out of the exhausts. A warm engine in order shows nothing. There is a puff when a cold one starts, white
## vapour in cool air until it is warm, one burst under a hard push (dark from heavy vehicles), and blue haze from worn ones. Only the vehicles close to the eye have any, never more than MOST.

const Smoke := preload("res://scripts/world/smoke.gd")
const Car := preload("res://scripts/world/car.gd")
const MOST := 8
const NEAR := 42.0
const HEAVY := ["truck", "bus", "van", "pickup"]

var game: Node3D
var pool: Array[CPUParticles3D] = []
var takes: Array[Array] = []  # For each of them: [vehicle, pipe, kind, traffic car or null]
var look := 0.0
var since := 0.0  # Seconds since the player's engine was started.
var engines := {}  # vehicle: {warm, load, worn, beat}
var rng := RandomNumberGenerator.new()
var before := {}  # vehicle: speed, to see who pulls away


func _ready() -> void:
	for i in MOST:
		var p := CPUParticles3D.new()
		p.amount = 60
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
		Smoke.dress(p, "wisp", 0.24)
		p.anim_offset_min = 0.3  # Never the round ball it begins with.
		p.anim_offset_max = 0.45
		p.anim_speed_min = 0.5
		p.anim_speed_max = 0.55
		var grow := Curve.new()
		grow.max_value = 6.0
		grow.add_point(Vector2(0, 0.6))
		grow.add_point(Vector2(0.35, 1.8))
		grow.add_point(Vector2(1, 3.6))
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
	for n: Variant in engines.keys():
		if not is_instance_valid(n):
			engines.erase(n)

func _blow(p: CPUParticles3D, t: Array, delta: float) -> void:
	var n: Node3D = t[0]
	var own: bool = t[3] == null
	var v: float = absf(n.speed) if own else float(t[3]["v"])
	p.global_transform = Transform3D(n.global_basis.orthonormalized(), n.global_transform * (Car.pipes(t[2])[t[1]] as Vector3))
	Smoke.trails(p, n.global_basis.z.normalized() * v)
	var gains := clampf((v - float(before.get(n, v))) / maxf(delta, 0.001) / 5.0, 0.0, 1.0)
	if t[1] == Car.pipes(t[2]).size() - 1 or not own:
		before[n] = v
	if not engines.has(n):  # Vehicles in traffic have been on the road for a while. Some are old.
		engines[n] = {"warm": 0.0 if own else rng.randf_range(0.8, 1.0), "load": 0.0, "worn": 0.6 if not own and rng.randf() < 0.06 else 0.0, "beat": rng.randf() * 9.0}
	var e: Dictionary = engines[n]
	var share := 1.0 / Car.pipes(t[2]).size() if own else 1.0
	e["beat"] += delta * share
	if own and since < delta * 1.5:  # It has cooled a little while it stood.
		e["warm"] = maxf(0.0, float(e["warm"]) - 0.5)
	e["warm"] = minf(1.0, float(e["warm"]) + delta * share * (0.012 + 0.002 * v))
	if own:
		e["worn"] = clampf((65.0 - float(n.state.get("engine", 100.0))) / 55.0, 0.0, 1.0)
		if since < 0.9:  # The starter still turns.
			p.emitting = false
			return
	# A hard push on the pedal makes one burst, and then the engine burns clean again.
	e["load"] = maxf(gains if gains > 0.45 else 0.0, move_toward(float(e["load"]), 0.0, delta * share * 1.6))
	var heavy: bool = t[2] in HEAVY
	var pulse := 0.75 + 0.3 * sin(e["beat"] * 5.3) * sin(e["beat"] * 1.7 + 0.6)
	var steam := 0.2 * _cold() * (1.0 - float(e["warm"])) * clampf(1.15 - v / 10.0, 0.0, 1.0)
	var soot := float(e["load"]) * (0.55 if heavy else 0.13) + (0.05 if heavy and v < 1.0 else 0.0)
	var oil := float(e["worn"]) * (0.22 + 0.4 * float(e["load"]))
	if own:  # The first turns of a cold engine.
		soot += 0.25 * clampf(2.2 - since, 0.0, 1.0) * (1.0 - 0.6 * float(e["warm"]))
	var all := steam + soot + oil
	var thick := all * pulse
	p.emitting = thick > 0.06  # A warm engine in order shows nothing.
	if not p.emitting:
		return
	p.color = Color((Color("c4c8cd") * steam + Color("4a4a4d" if heavy else "8b8d91") * soot + Color("77808f") * oil) / all, minf(thick * 0.5, 0.22) / (1.0 + v * 0.035))
	p.initial_velocity_min = 0.7 + 1.3 * gains
	p.initial_velocity_max = 1.2 + 2.2 * gains

## How well breath shows in the air: at night and in the morning, less in the rain, hardly at noon.
func _cold() -> float:
	var hour: float = PrayerClock.hour
	var by_hour := clampf(maxf((9.5 - hour) / 3.0, (hour - 20.0) / 3.0), 0.08, 1.0)
	return maxf(by_hour, 0.5) if game.weather.raining() else by_hour
