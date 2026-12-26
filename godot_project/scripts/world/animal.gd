extends Node3D
## Camel, sheep or goat: built from the kit, grazes and wanders inside a radius.

const Kit := preload("res://scripts/world/kit.gd")

@export_enum("camel", "sheep", "goat") var kind := "sheep"
@export var roam := 2.5

var legs: Array[Node3D] = []
var head: Node3D
var home: Vector3
var target: Vector3
var pause := 0.0
var t := randf() * 10.0
var speed := 0.5

func _ready() -> void:
	home = position
	target = position
	pause = randf_range(0.5, 5.0)
	rotation.y = randf() * TAU
	head = Node3D.new()
	add_child(head)
	match kind:
		"camel": _camel()
		"goat": _goat()
		_: _sheep()

func _leg(pos: Vector3, h: float, r: float, m: Material, hoof: Material) -> void:
	var pivot := Node3D.new()
	pivot.position = pos
	add_child(pivot)
	Kit.limb(pivot, Vector3.ZERO, Vector3(0, -h * 0.5, 0.02), r * 1.35, r, m, 6)
	Kit.limb(pivot, Vector3(0, -h * 0.5, 0.02), Vector3(0, -h + 0.05, 0), r, r * 0.75, m, 6)
	Kit.blob(pivot, Vector3(0, -h + 0.035, r * 0.5), Vector3(r * 1.25, 0.05, r * 1.7), hoof, 7)
	legs.append(pivot)

func _camel() -> void:
	speed = 0.45
	var c := Kit.mat(Color("b98550"))
	var d := Kit.mat(Color("8f6238"))
	var k := Kit.mat(Color("2c1c14"))
	Kit.blob(self, Vector3(0, 1.45, 0), Vector3(0.42, 0.44, 0.88), c, 12)
	Kit.blob(self, Vector3(0, 1.95, -0.05), Vector3(0.26, 0.42, 0.4), d, 10)
	Kit.blob(self, Vector3(0, 1.4, 0.62), Vector3(0.33, 0.42, 0.4), c, 10)
	Kit.box(self, Vector3(0.92, 0.05, 0.72), Vector3(0, 1.84, -0.05), Kit.mat(Color("a3263b"))).scale = Vector3(0.72, 1, 1)
	for s in [-1, 1]:
		var cloth := Kit.box(self, Vector3(0.03, 0.55, 0.7), Vector3(0.43 * s, 1.56, -0.05), Kit.mat(Color("a3263b")))
		cloth.rotation.z = 0.12 * s
		Kit.box(cloth, Vector3(0.035, 0.07, 0.71), Vector3(0, -0.2, 0), Kit.mat(Color("e9b44c")))
		Kit.box(cloth, Vector3(0.035, 0.05, 0.71), Vector3(0, 0.02, 0), Kit.mat(Color("1f7a78")))
	for z in [0.6, -0.58]:
		for s in [-1, 1]:
			_leg(Vector3(0.23 * s, 1.25, z), 1.25, 0.085, c, d)
	head.position = Vector3(0, 1.5, 0.85)
	Kit.limb(head, Vector3(0, -0.05, -0.05), Vector3(0, 0.05, 0.4), 0.21, 0.15, c)
	Kit.limb(head, Vector3(0, 0.05, 0.4), Vector3(0, 0.8, 0.62), 0.15, 0.11, c)
	Kit.blob(head, Vector3(0, 0.88, 0.72), Vector3(0.13, 0.14, 0.2), c)
	Kit.blob(head, Vector3(0, 0.82, 0.93), Vector3(0.095, 0.095, 0.17), c)
	Kit.blob(head, Vector3(0, 0.79, 1.07), Vector3(0.08, 0.06, 0.05), d)
	for s in [-1, 1]:
		Kit.blob(head, Vector3(0.115 * s, 0.93, 0.8), Vector3(0.025, 0.03, 0.03), k, 6)
		Kit.limb(head, Vector3(0.09 * s, 1.0, 0.63), Vector3(0.14 * s, 1.1, 0.6), 0.03, 0.012, d, 5)
	Kit.limb(self, Vector3(0, 1.55, -0.82), Vector3(0, 0.95, -1.0), 0.04, 0.02, d, 5)
	Kit.blob(self, Vector3(0, 0.9, -1.01), Vector3(0.05, 0.1, 0.05), k, 6)
	Kit.block(self, Vector3(0.8, 2.0, 1.9), Vector3(0, 1.0, 0.1))

func _sheep() -> void:
	var wool := Kit.mat(Color("efe6d2"))
	var f := Kit.mat(Color("3a2a22"))
	Kit.blob(self, Vector3(0, 0.6, 0), Vector3(0.29, 0.28, 0.44), wool, 14, 0.1)
	Kit.blob(self, Vector3(0, 0.66, 0.26), Vector3(0.24, 0.24, 0.24), wool, 11, 0.1)
	Kit.blob(self, Vector3(0, 0.58, -0.44), Vector3(0.1, 0.13, 0.08), wool, 8, 0.1)
	for z in [0.24, -0.25]:
		for s in [-1, 1]:
			_leg(Vector3(0.14 * s, 0.4, z), 0.4, 0.035, f, f)
	head.position = Vector3(0, 0.78, 0.42)
	Kit.blob(head, Vector3(0, 0.03, 0.1), Vector3(0.09, 0.1, 0.16), f)
	Kit.blob(head, Vector3(0, 0.11, 0.0), Vector3(0.11, 0.08, 0.1), wool, 9, 0.1)
	for s in [-1, 1]:
		Kit.limb(head, Vector3(0.07 * s, 0.07, 0.03), Vector3(0.18 * s, 0.02, 0.02), 0.03, 0.015, f, 5)
		Kit.blob(head, Vector3(0.075 * s, 0.06, 0.15), Vector3(0.014, 0.018, 0.018), Kit.mat(Color("e8c67a")), 6)

func _goat() -> void:
	speed = 0.7
	var c := Kit.mat(Color("6e4a30") if randf() < 0.5 else Color("d9cbb2"))
	var d := Kit.mat(Color("2f2019"))
	Kit.blob(self, Vector3(0, 0.62, 0), Vector3(0.19, 0.21, 0.42), c, 10)
	for z in [0.27, -0.27]:
		for s in [-1, 1]:
			_leg(Vector3(0.11 * s, 0.46, z), 0.46, 0.034, c, d)
	head.position = Vector3(0, 0.74, 0.36)
	Kit.limb(head, Vector3(0, -0.08, -0.06), Vector3(0, 0.18, 0.12), 0.12, 0.075, c)
	Kit.blob(head, Vector3(0, 0.23, 0.2), Vector3(0.075, 0.08, 0.15), c)
	Kit.limb(head, Vector3(0, 0.15, 0.27), Vector3(0, 0.02, 0.27), 0.025, 0.006, d, 5)
	Kit.limb(self, Vector3(0, 0.75, -0.4), Vector3(0, 0.88, -0.5), 0.035, 0.015, d, 5)
	for s in [-1, 1]:
		Kit.limb(head, Vector3(0.04 * s, 0.29, 0.12), Vector3(0.07 * s, 0.45, 0.03), 0.024, 0.016, d, 5)
		Kit.limb(head, Vector3(0.07 * s, 0.45, 0.03), Vector3(0.09 * s, 0.48, -0.09), 0.016, 0.005, d, 5)
		Kit.limb(head, Vector3(0.06 * s, 0.25, 0.12), Vector3(0.17 * s, 0.18, 0.1), 0.028, 0.01, c, 5)
		Kit.blob(head, Vector3(0.07 * s, 0.25, 0.24), Vector3(0.012, 0.016, 0.016), Kit.mat(Color("e8c67a")), 6)

func _process(delta: float) -> void:
	t += delta
	var flat := Vector3(target.x - position.x, 0, target.z - position.z)
	var walking := pause <= 0.0 and flat.length() > 0.15
	if walking:
		rotation.y = lerp_angle(rotation.y, atan2(flat.x, flat.z), delta * 1.6)
		var ahead := basis.z.dot(flat.normalized())
		position += basis.z * speed * maxf(ahead, 0.0) * delta
	elif pause <= 0.0:
		pause = randf_range(3.0, 9.0)
		target = home + Vector3(randf_range(-roam, roam), 0, randf_range(-roam, roam))
	else:
		pause -= delta
	for i in legs.size():
		var phase := 0.0 if i in [0, 3] else PI
		var swing := sin(t * speed * 9.0 + phase) * 0.4 if walking else 0.0
		legs[i].rotation.x = lerpf(legs[i].rotation.x, swing, delta * 8.0)
	var graze := 0.0
	if not walking and kind != "camel" and sin(t * 0.5) > 0.0:
		graze = 0.95 + sin(t * 6.0) * 0.06
	head.rotation.x = lerpf(head.rotation.x, graze + sin(t * 0.8) * 0.05, delta * 3.0)
	head.rotation.y = lerpf(head.rotation.y, sin(t * 0.35) * 0.35 if graze == 0.0 else 0.0, delta * 2.0)
