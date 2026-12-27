extends Node
## Heavy loose things are dragged and pushed instead of carried: how fast depends on their weight, what they are made of and
## how strong you are. Loose things sound like their material when they hit something. Picking up and throwing is in lift.gd.

const Kit := preload("res://scripts/world/kit.gd")
const Loose := preload("res://scripts/world/loose.gd")
const Ground := preload("res://scripts/world/ground.gd")
const Moves := preload("res://scripts/world/moves.gd")
const STRONG := 330.0  # Newtons that a grown person of ordinary strength pulls with.
const REACH := 1.9  # Metres from the middle of a thing at which the hands lose it.
const EARS := 30.0
## More things with weight: what, near which venue, steps to the side, how many on top of each other.
const OUTSIDE := [["tyre", "tyres", 2.6, 3], ["tyre", "garage", 2.8, 2], ["barrel", "warehouse", -2.6, 1], ["barrel", "warehouse", -3.4, 1], ["barrel", "timber", 2.7, 1], ["chest", "warehouse", 4.2, 1], ["chest", "timber", -2.8, 1], ["barrel", "farm", -2.6, 1]]

var game: Node3D
var held: RigidBody3D
var near: RigidBody3D
var spot: Area3D
var aside := Vector3.ZERO  # Where the thing is, seen from the player, when the hands take hold.
var tick := 0.0
var time := 0.0

func _ready() -> void:
	process_physics_priority = 10  # After the player has moved.

func start() -> void:
	for o: Array in OUTSIDE:
		if game.world.venues.has(o[1]):
			_put_out(o[0], game.world.venues[o[1]], o[2], o[3])
	for b: RigidBody3D in game.world.loose:
		listen(b)
	spot = game.place("heft", Vector3(0, -60, 0), 1.6, func() -> String:
		if held:
			return "Let go"
		if near == null or game.busy or not _free():
			return ""
		return "Drag %s" % game.city.lift.name_of(near) if need(near) < strength() else "Too heavy to move", func() -> void: use())
	spot.minor = true

func _put_out(kind: String, v: Dictionary, side: float, count: int) -> void:
	var out: Vector3 = ((v["door"] - v["at"]) * Vector3(1, 0, 1)).normalized()
	var at: Vector3 = v["door"] + out.cross(Vector3.UP) * side - out * 0.45
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 1.6, 0), at - Vector3(0, 0.6, 0)))
	if hit.is_empty() or hit["position"].y > 0.5:
		return
	var room := PhysicsShapeQueryParameters3D.new()
	room.shape = BoxShape3D.new()
	room.shape.size = Vector3(0.9, 0.8, 0.9)
	room.transform.origin = hit["position"] + Vector3(0, 0.55, 0)
	if not space.intersect_shape(room, 1).is_empty():
		return
	for i in count:
		match kind:
			"tyre": Loose.tyre(game.world, hit["position"] + Vector3(0, i * 0.21, 0))
			"barrel": Loose.barrel(game.world, hit["position"])
			"chest": Loose.crate(game.world, hit["position"], 0.92, Color("d8c0a0")).set_meta("name", "the big crate")

# --- Sound -------------------------------------------------------------------

func listen(b: RigidBody3D) -> void:
	b.contact_monitor = true
	b.max_contacts_reported = 2
	b.body_entered.connect(func(_other: Node) -> void: _knock(b))

func _knock(b: RigidBody3D) -> void:
	if time < 3.0 or time - float(b.get_meta("rang", -1.0)) < 0.16 or b.global_position.distance_to(game.player.global_position) > EARS:
		return
	var change: float = (b.was - b.linear_velocity).length()
	if change < 1.0:
		return
	b.set_meta("rang", time)
	var way: Vector3 = -(b.was - b.linear_velocity).normalized()
	game.city.stock.knocked.call_deferred(b, change, b.global_position - way * b.tall * 0.5, way)
	var m := Ground.material(b.of)
	game.sound.play(m["sound"], b.global_position, clampf(-16.0 + 7.0 * log(change * sqrt(b.mass)), -16.0, 3.0), float(m["pitch"]) * clampf(1.35 - 0.1 * sqrt(b.mass), 0.75, 1.3))

# --- Dragging ----------------------------------------------------------------

func strength() -> float:
	return STRONG * (0.45 if game.actions.is_child(game.player) else 1.0) * clampf(game.city.physique.force(), 0.7, 1.4)

## What it takes to move it over the ground.
func need(b: RigidBody3D) -> float:
	return b.mass * 9.8 * float(Ground.material(b.of)["friction"])

func _free() -> bool:
	return game.city.lift.held == null and game.city.lift._free() and game.player.is_on_floor()

func use() -> void:
	if held:
		let_go()
	elif near and _free() and need(near) < strength():
		take(near)

func take(b: RigidBody3D) -> void:
	var p: CharacterBody3D = game.player
	game.city.arms.put_away()
	held = b
	p.carrying = true
	p.hauled = b
	aside = (b.global_position - p.global_position) * Vector3(1, 0, 1)
	var side := _touch(p, aside.normalized(), 0.0)
	if side != Vector3.INF:  # As far as the arms reach.
		var gap := ((side - p.global_position) * Vector3(1, 0, 1)).length()
		aside = aside.normalized() * (aside.length() + clampf(p.tall * 0.36, 0.4, 0.66) - gap)
	b.sleeping = false
	b.can_sleep = false
	b.angular_damp = 4.0
	game.sound.play("cloth", p.global_position, -6.0)

func let_go() -> void:
	game.player.carrying = false
	game.player.hauled = null
	game.player.alive.grips = {}
	game.player.alive.grip = 0.0
	if is_instance_valid(held):
		held.can_sleep = true
		held.angular_damp = 0.8 if held.of == "rubber" else 0.1
	held = null

func _physics_process(delta: float) -> void:
	if not GameState.explore or spot == null:
		return
	time += delta
	var p: CharacterBody3D = game.player
	if held:
		if not is_instance_valid(held) or not p.is_on_floor() and p.velocity.y < -2.0 or p.down or p.swimming or p.ride != null or not p.seat.is_empty() or not p.ladder.is_empty() or game.rides.mode != "" or held.global_position.distance_to(p.global_position) > REACH + held.tall * 0.5:
			let_go()
			return
		_drag(p)
		spot.global_position = p.global_position
		return
	tick -= delta
	if tick > 0.0:
		return
	tick = 0.15
	near = null
	var best := 1.5
	for b: RigidBody3D in game.world.loose:
		if is_instance_valid(b) and b.mass > game.city.lift.HEAVY and b.linear_velocity.length_squared() < 1.0:
			var d := b.global_position.distance_to(p.global_position + Vector3(0, 0.4, 0))
			if d < best:
				best = d
				near = b
	spot.global_position = near.global_position if near else Vector3(0, -60, 0)

## Where a hand meets the side of the thing, so far to the left or right.
func _touch(p: CharacterBody3D, ahead: Vector3, left: float) -> Vector3:
	var top: float = held.global_position.y + held.tall * 0.5 - p.global_position.y
	var high := clampf(minf(top - 0.09, p.tall * 0.66), 0.25, 1.3)
	var from: Vector3 = p.global_position + Vector3(0, high, 0) + ahead.cross(Vector3.UP) * -left - ahead * 0.1
	var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + ahead * 2.0, 0xFFFFFFFF, [p.get_rid()]))
	return hit["position"] - ahead * 0.02 if not hit.is_empty() and hit["collider"] == held else Vector3.INF

func _hands(p: CharacterBody3D, ahead: Vector3) -> void:
	var on := {}
	for side: String in [".L", ".R"]:
		var at := _touch(p, ahead, 0.17 if side == ".L" else -0.17)
		if at != Vector3.INF:
			on[side] = at
	p.alive.grips = on
	p.alive.grip = 1.0 if on.size() > 0 else 0.0

func _drag(p: CharacterBody3D) -> void:
	var strong := strength()
	var top: float = p.walk_speed * clampf(1.0 - need(held) / strong * 0.75, 0.15, 0.62)
	var flat := Vector2(p.velocity.x, p.velocity.z).limit_length(top)
	p.velocity.x = flat.x
	p.velocity.z = flat.y
	var gap: Vector3 = (p.global_position + aside - held.global_position) * Vector3(1, 0, 1)
	var moving := flat.length() > 0.1
	if moving or gap.length() > 0.12:
		var goal := Vector3(flat.x, 0, flat.y) + gap * 6.0
		var push: Vector3 = (goal - held.linear_velocity * Vector3(1, 0, 1)) * held.mass * 14.0
		if goal.length() > 0.05:
			push += goal.normalized() * need(held) * 0.9  # The hands feel how it sticks, and answer.
		held.apply_central_force(push.limit_length(strong * 1.3))
	game.city.body.spend(0.0006 * need(held) / strong if moving else 0.0)
	# The eyes stay on the thing, also when walking backwards.
	var to: Vector3 = held.global_position - p.global_position
	p.model.rotation.y = lerp_angle(p.model.rotation.y, atan2(to.x, to.z), 0.4)
	_hands(p, (to * Vector3(1, 0, 1)).normalized())
