extends MultiMeshInstance3D
## The marks of the tyres on the road and the tracks on soft ground. All of them are one mesh drawn many times, and the oldest
## gives its place to the newest, so they cost next to nothing.

const Car := preload("res://scripts/world/car.gd")
const MOST := 1600
const STEP := 0.3  # Metres of each piece.
const LIFE := 90.0
const SMOKES := 4

var next := 0
var last := {}  # vehicle: {wheel: [place, strength]}
var smokes: Array[CPUParticles3D] = []  # Tyre smoke for traffic.
var wet := 0.0
var of: Node3D
var clock := 0.0
var tick := 0.0
var laid := 0

func _init() -> void:
	name = "TyreMarks"
	top_level = true
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/tyre_mark.gdshader")
	m.render_priority = -3  # On the ground, before glass and all else.
	m.set_shader_parameter("life", LIFE)
	plane.material = m
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = plane
	multimesh.instance_count = MOST
	multimesh.visible_instance_count = 0
	multimesh.custom_aabb = AABB(Vector3(-3000, -50, -3000), Vector3(6000, 200, 6000))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

func _process(delta: float) -> void:
	clock += delta
	tick -= delta
	if tick <= 0.0:
		tick = 0.25
		multimesh.mesh.material.set_shader_parameter("now", clock)

## How strongly the wheels in front and at the back rub now, and whether it is soft ground.
static func rub(car: CharacterBody3D) -> Vector3:
	var fast := absf(car.speed)
	if fast < 0.6 or car.fall > 0.0 or car.flood > 0.0:
		return Vector3.ZERO
	var soft: bool = car.under in ["grass", "mud", "sand", "gravel"]
	var slide := clampf((absf(car.slip) - 1.2) / 2.5, 0.0, 1.0)
	var front: float = slide * 0.8 + (0.0 if car.by_hand else car.locks * 0.85)
	var back: float = slide * 0.9 + (car.locks * 0.95 if car.by_hand else car.locks * 0.4)
	if soft:
		return Vector3(0.3 + front * 0.6, 0.3 + back * 0.6, 1.0)
	var dry: float = 1.0 - 0.75 * clampf(car.wet, 0.0, 1.0)
	return Vector3(front * dry, back * dry, 0.0)

## Called in each step for the vehicle that is driven.
func follow(car: CharacterBody3D) -> void:
	if car != of:
		last.erase(of)
		of = car
	_roll(car, car.spec["model"], rub(car), Vector2(car.slope.x, car.slope.y))

## The same for traffic near by: who brakes hard, is shoved about or takes a bend in anger leaves marks, and smoke if it is bad.
func of_traffic(cars: Array[Dictionary], eye: Vector3, delta: float) -> void:
	var worst: Array[Dictionary] = []
	for c in cars:
		var n: Node3D = c["node"]
		var hard: float = maxf(c["rub"], c.get("shove", 0.0))
		if hard < 0.06 and not last.has(n):
			continue
		if n.global_position.distance_squared_to(eye) > 4900.0:
			last.erase(n)
			continue
		var dry := 1.0 - 0.75 * wet
		_roll(n, c["kind"], Vector3(hard * dry, hard * dry * 0.8, 0.0), Vector2.ZERO)
		if hard > 0.35 and wet < 0.4:
			worst.append(c)
		if c.has("shove"):  # A shove lasts only a moment.
			c["shove"] = move_toward(c["shove"], 0.0, delta * 1.5)
	for i in SMOKES:
		var p: CPUParticles3D = null if i >= smokes.size() else smokes[i]
		if i >= worst.size():
			if p:
				p.emitting = false
			continue
		if p == null:
			p = load("res://scripts/world/trail.gd").new()
			p.top_level = true
			p.emission_box_extents = Vector3(0.7, 0.05, 0.15)
			add_child(p)
			smokes.append(p)
		var c := worst[i]
		p.global_transform = Transform3D(c["node"].global_basis.orthonormalized(), c["node"].global_position + Vector3(0, 0.12, 0) - c["node"].global_basis.z * float(c["half"]) * 0.7)
		p.show_as("smoke", Color("d9dbdd"), true, maxf(float(c["v"]), 3.0))
	for n: Variant in last.keys():
		if not is_instance_valid(n):
			last.erase(n)

func _roll(n: Node3D, model: String, r: Vector3, slope: Vector2) -> void:
	var mine: Dictionary = last.get_or_add(n, {})
	var turn := Basis(Vector3.UP, n.global_rotation.y)
	var all: Dictionary = Car.parts(model)
	var two: bool = model in ["scooter", "motorbike"]
	for id: String in all:
		if not id.begins_with("wheel"):
			continue
		var w: Vector3 = all[id][1].origin
		var strong := minf(r.x if w.z > 0.0 else r.y, 1.0)
		if strong < 0.06:
			mine.erase(id)
			continue
		var at := n.global_position + turn * Vector3(w.x, 0, w.z)
		at.y += 0.02 - tan(slope.x) * w.z + tan(slope.y) * w.x
		if not mine.has(id):
			mine[id] = [at, 0.0]
			continue
		var way: Vector3 = at - mine[id][0]
		if way.length() < STEP:
			continue
		if way.length() < 3.0:
			_lay(mine[id][0], at, mine[id][1], strong, 0.12 if two else 0.19, r.z)
		mine[id] = [at, strong]
	if mine.is_empty():
		last.erase(n)

func _lay(a: Vector3, b: Vector3, from: float, to: float, wide: float, soft: float) -> void:
	var z := b - a
	var x := Vector3.UP.cross(z).normalized() * wide
	multimesh.set_instance_transform(next, Transform3D(Basis(x, z.cross(x).normalized(), z * 1.06), (a + b) / 2.0))
	multimesh.set_instance_custom_data(next, Color(from, to, clock, soft))
	next = (next + 1) % MOST
	laid += 1
	multimesh.visible_instance_count = mini(laid, MOST)
