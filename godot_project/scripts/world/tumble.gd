extends Node
## Somebody is thrown off their feet: they fly, meet walls and ground, slide, lie still and get up again.
## Used for vehicles, slipping, blasts and hard falls. It moves any person, the player as well.
## The body is loose (ragdoll.gd) until it lies still. Then the person gets up from where they lie.

signal landed
signal up

const Recorded := preload("res://scripts/world/recorded.gd")
const Ragdoll := preload("res://scripts/world/ragdoll.gd")
const Postures := preload("res://scripts/world/postures.gd")

var who: Node3D
var model: Node3D
var v := Vector3.ZERO
var eager := 1.0  # How fast they come up. Slower when the one who helps cannot carry any of the weight.
var rest := 2.0
var forward := false
var touched := false
var lying := 0.0
var rising := -1.0
var age := 0.0
var sound: Callable
var loose: Node3D
var alive: Node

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

## The fall somebody is in, or null.
static func of(person: Node3D) -> Node:
	for c in person.get_children():
		if c.get_script() == load("res://scripts/world/tumble.gd") and not c.is_queued_for_deletion():
			return c
	return null

## Lets somebody who lies there get up now, and waits for it. False when they are not in a fall.
static func lift(person: Node3D, pace := 1.0) -> bool:
	var t := of(person)
	if t == null:
		return false
	t.rest = 0.0
	t.eager = pace
	await t.up
	return true

func _ready() -> void:
	var facing: Vector3 = model.global_basis.z
	forward = Vector3(v.x, 0, v.z).normalized().dot(facing) > 0.2
	process_physics_priority = 5
	alive = model.get_meta("alive")
	if Ragdoll.room() and model.is_visible_in_tree():
		(model.get_node("AnimationPlayer") as AnimationPlayer).pause()
		loose = Ragdoll.new()
		add_child(loose)
		loose.setup(model.get_meta("skeleton"), v, _self())
		alive.limp = loose
		return
	Postures.apply(model, "flung_front" if forward else "flung_back", 0.16)

func _exit_tree() -> void:
	if alive and loose and alive.limp == loose:
		alive.limp = null

## The person goes along with the loose body, so that everything that asks where they are finds them.
func _go_loose(delta: float) -> void:
	var at: Vector3 = loose.middle()
	var ground := _floor(at)
	v = (loose.bodies["hips"] as RigidBody3D).linear_velocity
	who.global_position = Vector3(at.x, maxf(ground, at.y - 0.95), at.z)
	if at.y < ground - 1.5:  # Through the ground: that must never last.
		for b: RigidBody3D in loose.bodies.values():
			b.global_position.y += ground - at.y + 0.4
			b.linear_velocity = Vector3.ZERO
	if not loose.hits.is_empty():
		var hard: float = loose.hits.max()
		loose.hits.clear()
		if sound.is_valid() and hard > 2.0:
			sound.call(hard + 2.0)
		if not touched and at.y - ground < 0.6:
			touched = true
			forward = loose.prone()
			landed.emit()
	if not touched and age > 0.6 and at.y - ground < 0.3:
		touched = true
		landed.emit()
	if touched and (loose.still > 0.3 or loose.speed() < 0.25):
		lying += delta
		if rest >= 0.0 and lying > rest:
			get_up()
		elif rest < 0.0 and lying > 4.0 and not loose.frozen:
			loose.freeze()
	elif age > 9.0 + maxf(rest, 0.0) and rest >= 0.0:
		get_up()

## Up again from where the body lies: turned over on the back or pushed up from the front.
func _up_from_ground() -> void:
	rising = 9.0
	var anim: AnimationPlayer = model.get_node("AnimationPlayer")
	var down: bool = loose.prone()
	var clip := "get_up_front" if down else "get_up"
	if not anim.has_animation(clip):
		clip = "rise"
	var way: Vector3 = loose.along()
	var at: Vector3 = loose.middle()
	# The clip begins with somebody who lies there too. The person is put so that the two lie on top of each other.
	var sk: Skeleton3D = model.get_meta("skeleton")
	anim.speed_scale = eager
	anim.play(clip, 0.0)
	anim.seek(0.0, true)
	var hips := sk.get_bone_global_pose(sk.find_bone("hips")).origin
	var lies := (sk.get_bone_global_pose(sk.find_bone("chest")).origin - hips).slide(Vector3.UP)
	var yaw := atan2(way.x, way.z) - (atan2(lies.x, lies.z) if lies.length() > 0.1 else 0.0)
	if who.has_method("face"):
		model.global_rotation = Vector3(0, yaw, 0)
	else:
		who.global_rotation = Vector3(0, yaw, 0)
		model.rotation = Vector3.ZERO
	var spot := at - Basis(Vector3.UP, yaw) * Vector3(hips.x, 0, hips.z)
	who.global_position = Vector3(spot.x, _floor(at), spot.z)
	who.reset_physics_interpolation()
	alive.settle(loose)
	loose.queue_free()
	loose = null
	alive.limp = null
	rising = anim.get_animation(clip).length * 0.96 / eager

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
	if loose:
		_go_loose(delta)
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
	if loose:
		_up_from_ground()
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
