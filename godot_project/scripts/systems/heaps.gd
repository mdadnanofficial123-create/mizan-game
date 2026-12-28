extends RefCounted
## What came apart and lies still leaves the physics, heap by heap, and stays where it is as something one only sees. When somebody
## comes near, or a vehicle, a flying thing or a strong wind (gusts.gd), the whole heap is solid again before they reach it.
## breakage.gd asks it several times a second.

const CALM := 1.5  # Seconds that all of it has to lie still.
const NEAR := 4.0  # Metres from the edge of the heap: whoever is on foot. It goes to rest only somewhat farther out.
const WIDE := 9.0  # Metres from the middle.
const ROUND := 6.0  # The same for vehicles, and as far as they get in a second and a half.

var game: Node3D
var heaps := {}  # Number of the broken thing: {bodies, middle, reach, calm (seconds), age (seconds since it broke or woke), out}

func step(delta: float, hurt: Dictionary) -> void:
	var movers := _movers()
	var held: Variant = game.city.lift.held
	for i: int in heaps.keys():
		if not hurt.has(i):
			_put(heaps[i], false)  # Or what is left of it could never be touched again.
			heaps.erase(i)
	for i: int in hurt:
		var h: Dictionary = heaps.get_or_add(i, {"bodies": [], "middle": Vector3.ZERO, "reach": 0.0, "calm": 0.0, "age": 0.0, "out": false})
		if h["out"]:
			if _met(h, movers, 0.0):
				rouse(h["middle"], h["reach"])
			continue
		var still := true
		h["age"] += delta
		var late: bool = h["age"] > 4.0  # A board that is wedged in could tremble for ever.
		h["bodies"] = hurt[i]["pieces"].filter(func(b: Variant) -> bool: return is_instance_valid(b) and b is RigidBody3D and not b.is_queued_for_deletion() and b.is_inside_tree())
		h["bodies"] = _together(h["bodies"])
		for b: RigidBody3D in h["bodies"]:
			still = still and not b.freeze and b != held and (b.sleeping or b.linear_velocity.length_squared() < (0.2 if late else 0.03) and b.angular_velocity.length_squared() < (6.0 if late else 0.6))
		h["calm"] = h["calm"] + delta if still and not h["bodies"].is_empty() else 0.0
		if h["calm"] <= CALM:
			continue
		var box := AABB(h["bodies"][0].global_position, Vector3.ZERO)
		for b: RigidBody3D in h["bodies"]:
			box = box.expand(b.global_position)
		for b: RigidBody3D in h["bodies"]:  # All at once: one that is awake would wake the others again.
			b.sleeping = true
		h["middle"] = box.get_center()
		h["reach"] = box.size.length() / 2.0 + 1.0
	for i: int in heaps:
		if heaps[i]["calm"] > CALM and not heaps[i]["out"]:
			var all := _touching(i)  # What may lie on each other goes together or not at all.
			if all.all(func(h: Dictionary) -> bool: return h["out"] or h["calm"] > CALM and not _met(h, movers, 2.0)):
				for h: Dictionary in all:
					_put(h, true)

## Without the few that flew far off: they would make the heap as wide as the street.
func _together(all: Array) -> Array:
	if all.size() < 3:
		return all
	var x := all.map(func(b: Node3D) -> float: return b.global_position.x)
	var z := all.map(func(b: Node3D) -> float: return b.global_position.z)
	x.sort()
	z.sort()
	var mid := Vector2(x[x.size() / 2], z[z.size() / 2])
	return all.filter(func(b: Node3D) -> bool: return Vector2(b.global_position.x, b.global_position.z).distance_to(mid) < WIDE)

## Everything within reach of this place is solid again, and whatever may lie on it.
func rouse(at: Vector3, reach: float) -> void:
	for i: int in heaps:
		if heaps[i]["out"] and at.distance_to(heaps[i]["middle"]) < reach + float(heaps[i]["reach"]):
			for h: Dictionary in _touching(i):
				_put(h, false)

func _put(h: Dictionary, out: bool) -> void:
	if h["out"] == out:
		return
	h["out"] = out
	h["calm"] = 0.0
	h["age"] = 0.0
	for b: Variant in h["bodies"]:
		if is_instance_valid(b):
			b.disable_mode = CollisionObject3D.DISABLE_MODE_REMOVE
			b.process_mode = Node.PROCESS_MODE_DISABLED if out else Node.PROCESS_MODE_INHERIT
			b.sleeping = true

func _touching(i: int) -> Array:
	var ids := [i]
	var k := 0
	while k < ids.size():
		for q: int in heaps:
			if not q in ids and not heaps[q]["bodies"].is_empty() and heaps[q]["middle"].distance_to(heaps[ids[k]]["middle"]) < float(heaps[q]["reach"]) + float(heaps[ids[k]]["reach"]):
				ids.append(q)
		k += 1
	return ids.map(func(q: int) -> Dictionary: return heaps[q])

func _met(h: Dictionary, movers: Array, more: float) -> bool:
	for m: Array in movers:
		if (h["middle"] as Vector3).distance_to(m[0]) < float(h["reach"]) + float(m[1]) + more:
			return true
	return false

## Whoever could touch something: [place, how near].
func _movers() -> Array:
	var out := [[game.city.breakage._here(), NEAR]]
	for c: CharacterBody3D in game.rides.fleet:
		if c.visible and absf(c.speed) > 0.2:
			out.append([c.global_position, ROUND + absf(c.speed) * 1.5])
	var c: CharacterBody3D = game.rides.under_way()
	if c:
		out.append([c.global_position, ROUND + absf(c.speed) * 1.5])
	for car: Dictionary in game.world.traffic.cars:
		out.append([car["node"].global_position, ROUND + 8.0])
	for b: Variant in game.city.footing.moving:
		if is_instance_valid(b) and b.is_inside_tree() and not b.sleeping and b.linear_velocity.length_squared() > 0.1:
			out.append([b.global_position, 1.0 + b.linear_velocity.length() * 0.5])
	return out
