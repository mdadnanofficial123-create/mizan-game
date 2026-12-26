extends Node
## Somebody is thrown off their feet: they fly, meet walls and ground, slide, lie still and get up again.
## Used for vehicles, slipping, blasts and hard falls. It moves any person, the player as well.

signal landed
signal up

const Postures := preload("res://scripts/world/postures.gd")

var who: Node3D
var model: Node3D
var v := Vector3.ZERO
var rest := 2.0
var forward := false
var touched := false
var lying := 0.0
var rising := -1.0
var age := 0.0
var sound: Callable

## `lie` is how many seconds they stay down. Below zero they stay down until get_up() is called.
static func fling(person: Node3D, push: Vector3, lie := 2.0, thud := Callable()) -> Node:
	var t: Node = load("res://scripts/world/tumble.gd").new()
	t.who = person
	t.model = person.model
	t.v = push
	t.rest = lie
	t.sound = thud
	person.add_child(t)
	return t

func _ready() -> void:
	var facing: Vector3 = model.global_basis.z
	forward = Vector3(v.x, 0, v.z).normalized().dot(facing) > 0.2
	Postures.apply(model, "flung_front" if forward else "flung_back", 0.16)
	process_physics_priority = 5

func _floor(at: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.9, 0), at - Vector3(0, 8, 0), 1, _self())
	var hit := who.get_world_3d().direct_space_state.intersect_ray(q)
	return hit["position"].y if hit else 0.0

func _self() -> Array[RID]:
	var out: Array[RID] = []
	if who is CollisionObject3D:
		out.append(who.get_rid())
	elif "body" in who and who.body:
		out.append(who.body.get_rid())
	return out

func _physics_process(delta: float) -> void:
	age += delta
	if rising >= 0.0:
		rising -= delta
		if rising < 0.0:
			up.emit()
			queue_free()
		return
	var flat := Vector3(v.x, 0, v.z)
	if flat.length() > 0.05:
		var from := who.global_position + Vector3(0, 0.35, 0)
		var q := PhysicsRayQueryParameters3D.create(from, from + flat * delta + flat.normalized() * 0.45, 1, _self())
		var hit := who.get_world_3d().direct_space_state.intersect_ray(q)
		if hit:
			var n: Vector3 = hit["normal"]
			n.y = 0.0
			if n.length() > 0.3:
				flat = flat.bounce(n.normalized()) * 0.3
				v = Vector3(flat.x, v.y, flat.z)
				if sound.is_valid() and flat.length() > 0.5:
					sound.call(flat.length())
	v.y -= 9.8 * delta
	var next := who.global_position + v * delta
	var ground := _floor(next)
	if next.y <= ground and v.y <= 0.0:
		next.y = ground
		var hard := -v.y + flat.length() * 0.5
		if not touched or hard > 3.0 and v.y < -1.5:
			if sound.is_valid():
				sound.call(hard)
			if not touched:
				touched = true
				Postures.apply(model, "prone" if forward else "lying", 0.24)
				landed.emit()
		v.y = -v.y * 0.22 if v.y < -1.6 else 0.0
		var slow := move_toward(flat.length(), 0.0, delta * 7.5)
		flat = flat.normalized() * slow if slow > 0.0 else Vector3.ZERO
		v = Vector3(flat.x, v.y, flat.z)
	who.global_position = next
	if touched and flat.length() < 0.2:
		lying += delta
		if rest >= 0.0 and lying > rest:
			get_up()
	elif age > 9.0 and rest >= 0.0:
		get_up()

func get_up() -> void:
	if rising >= 0.0:
		return
	var anim: AnimationPlayer = model.get_node("AnimationPlayer")
	Postures.apply(model, "sit_up", 0.55)
	await get_tree().create_timer(0.55).timeout
	if not is_instance_valid(model):
		return
	model.get_meta("alive").flow(0.2)
	anim.speed_scale = 1.0
	anim.play("rise", 0.0)
	rising = 1.05
