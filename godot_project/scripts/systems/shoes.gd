extends Node
## Shoes stay at the door of the masjid and of the family's flat. Whoever just walks in steps out of them, and they stand beside the
## door; with E they are put on the rack, or taken off there. Outside they are put on again. Nothing of this holds the player up, and
## nothing is saved: whether somebody wears shoes follows from where they are, so no pair can ever be lost.

const Kit := preload("res://scripts/world/kit.gd")
const Things := preload("res://scripts/world/things.gd")
const Look := preload("res://scripts/world/character_look.gd")
const MIDDLE := 19.0  # Of the way into the masjid.
const SLOPE := 0.18  # Of the slats of the rack, as in tools/blender/indoor.py.
const SHELF := 0.45  # The height of the middle row, where one place in the middle is free.
const DOORS := {
	"masjid": {"in": Vector2(19, -17), "racks": [Vector3(16.5, 0.02, -10.95), Vector3(21.9, 0.02, -10.95)], "yaw": 0.0, "door": -11.3, "beside": [12.72, 15.45, 17.4, 20.72, 22.9, 25.28], "row": -11.12, "ground": 0.02, "toes": PI},
	"home": {"in": Vector2(-18, -14), "racks": [Vector3(-15.65, 0.03, -9.33)], "yaw": PI, "door": -9.45, "beside": [-13.05], "row": -9.4, "ground": 0.034, "toes": 0.0}}

var game: Node3D
var off := false
var place := {}  # The door where the pair stands.
var on_rack := false
var by_hand := false  # Taken off at the rack, before going in.
var pair: Node3D
var worn := {}  # The clothes that the pair was made for.
var spot: Area3D
var halls := {}  # Name of the door: the rooms behind it.
var was_at := Vector3.INF
var stoop := 0.0  # How long one may still stop to set them aside properly.
var turn := 0  # Whose feet are looked at next.
var tick := 0.0

func _physics_process(delta: float) -> void:
	tick -= delta
	if tick > 0.0 or game.crowd == null or game.rides == null or game.clothes == null:
		return
	tick = 0.1
	var p: CharacterBody3D = game.player
	if halls.is_empty():
		_ready_up()
	var here := p.global_position
	var walked := was_at.distance_to(here) < 1.5
	was_at = here
	var inside := _behind(here)
	if not inside.is_empty():
		if not off:
			_off(inside, walked)
		elif not is_same(inside, place):  # Home from the masjid in one step, as after a night.
			place = inside
			_put(_shelf(here), true)
		by_hand = false
	elif off:
		var far := here.distance_to(pair.global_position)
		if far > 5.0 or game.rides.mode != "":
			_on(false)
		elif far > (3.2 if on_rack and is_same(place, DOORS["masjid"]) else 1.3) and not p.frozen:
			_on(true)
	if off and not is_same(worn, p.model.get_meta("look")):
		_same_pair()
	_set_aside(p)
	_offer(here)
	_guests(here)

func _ready_up() -> void:
	for id: String in DOORS:
		var middle: Vector2 = DOORS[id]["in"]
		halls[id] = game.world.rooms.filter(func(r: Rect2) -> bool: return r.has_point(middle))
	halls["home"] = game.world.rooms.slice(0, game.clothes.HOME_ROOMS)
	spot = game.place("shoes", Vector3(0, -60, 0), 1.0, _words, _use, false)  # Before "Straighten the shoes", which is there too.

func _behind(at: Vector3, only := "") -> Dictionary:
	if at.y < 2.4 and at.y > -1.0:
		for id: String in halls:
			if (only == "" or only == id) and halls[id].any(func(r: Rect2) -> bool: return r.has_point(Vector2(at.x, at.z))):
				return DOORS[id]
	return {}

# --- The pair ----------------------------------------------------------------

func _off(at: Dictionary, walked: bool) -> void:
	var p: CharacterBody3D = game.player
	place = at
	_wear(false)
	_same_pair()
	if not walked or p.frozen:
		_put(_shelf(p.global_position), true)
		return
	# Stepped out of on the threshold.
	pair.global_transform = Transform3D(Basis(Vector3.UP, p.model.rotation.y), Vector3(p.global_position.x, at["ground"], at["door"]))
	on_rack = false
	stoop = 0.7
	game.sound.play("cloth", pair.global_position, -10.0)

## Whoever stops bends down and puts them aside. Whoever walks on pushes them there with the foot.
func _set_aside(p: CharacterBody3D) -> void:
	if stoop <= 0.0 or not off:
		return
	stoop -= 0.1
	var walks := Input.get_vector("move_left", "move_right", "move_forward", "move_back").length() > 0.1
	if stoop < 0.45 and not walks and not p.frozen and p.is_on_floor() and p.action_time <= 0.0 and not p.carrying:
		stoop = 0.0
		p.attend(pair.global_position)
		p.act("pick_up")
		await get_tree().create_timer(0.45, false).timeout
		_put(_beside())
	elif stoop <= 0.0:
		_put(_beside())

func _on(near: bool) -> void:
	var old := pair
	pair = null
	_wear(true)
	if not is_instance_valid(old):
		return
	if not near:
		old.queue_free()
		return
	game.sound.play("cloth", game.player.global_position, -10.0)
	var t := old.create_tween()
	t.tween_property(old, "transparency", 1.0, 0.25)
	t.tween_callback(old.queue_free)

func _wear(on: bool) -> void:
	off = not on
	by_hand = false
	stoop = 0.0
	var m: Node3D = game.player.model
	_mark(m, on)

func _mark(m: Node3D, on: bool) -> void:
	m.set_meta("unshod", not on)
	Look.shoes(m, on)

## The shoes that belong to the clothes one wears now.
func _same_pair() -> void:
	var p: CharacterBody3D = game.player
	worn = p.model.get_meta("look")
	var what := Look.footwear(p.model)
	var fresh := Things.whole(what[0], what[1], p.tall / 1.78)
	Kit.fade_far(fresh, 30.0, 6.0)
	game.world.add_child(fresh)
	if is_instance_valid(pair):
		fresh.global_transform = Transform3D(pair.global_basis.orthonormalized().scaled(fresh.scale), pair.global_position)
		pair.queue_free()
	pair = fresh

func _shelf(near: Vector3) -> Transform3D:
	var best: Vector3 = place["racks"][0]
	for r: Vector3 in place["racks"]:
		if r.distance_to(near) < best.distance_to(near):
			best = r
	on_rack = true
	return Transform3D(Basis(Vector3.UP, place["yaw"]) * Basis(Vector3.RIGHT, SLOPE), best + Vector3(0, SHELF, 0))

func _beside() -> Transform3D:
	var x: float = pair.global_position.x if is_instance_valid(pair) else game.player.global_position.x
	var best: float = place["beside"][0]
	for b: float in place["beside"]:
		if absf(b - x) < absf(best - x):
			best = b
	on_rack = false
	return Transform3D(Basis(Vector3.UP, place["toes"]), Vector3(best, place["ground"], place["row"]))

func _put(to: Transform3D, at_once := false) -> void:
	if not is_instance_valid(pair):
		return
	var size := pair.scale
	if at_once:
		pair.global_transform = Transform3D(to.basis.scaled_local(size), to.origin)
		return
	var t := pair.create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	t.tween_property(pair, "global_position", to.origin, 0.35)
	t.tween_property(pair, "quaternion", to.basis.get_rotation_quaternion(), 0.35)

# --- With E ------------------------------------------------------------------

func _able() -> bool:
	var p: CharacterBody3D = game.player
	return not p.carrying and not p.frozen and p.seat.is_empty() and game.rides.mode == ""

func _offer(here: Vector3) -> void:
	var at := Vector3(0, -60, 0)
	if off and not (on_rack and is_same(place, DOORS["masjid"])):
		at = pair.global_position
	else:  # At the end of the rack that is next to the way in. At the other end one can straighten the shoes of all.
		for r: Vector3 in DOORS["masjid"]["racks"]:
			if r.distance_to(here) < 1.9 and (not off or r.distance_to(pair.global_position) < 1.0):
				at = r + Vector3(signf(MIDDLE - r.x) * 0.7, 0, 0.35)
	spot.global_position = Vector3(at.x, here.y if at.y > -50.0 else at.y, at.z)

func _words() -> String:
	if not _able() or stoop > 0.0:
		return ""
	if not off:
		return "Take your shoes off"
	if _behind(game.player.global_position).is_empty():
		return "Put your shoes on"
	return "" if on_rack else "Put your shoes on the rack"

func _use() -> void:
	var p: CharacterBody3D = game.player
	var here := p.global_position
	var to := spot.global_position
	if on_rack or not off:
		to = here
		for r: Vector3 in DOORS["masjid"]["racks"]:
			to = r if r.distance_to(here) < 2.5 else to
	p.attend(to)
	p.act("pick_up")
	p.touch(to + Vector3(0, SHELF, 0))
	await get_tree().create_timer(0.5, false).timeout
	if p.global_position.distance_to(here) > 1.5:
		return  # Carried off meanwhile. What he wears follows from where he is.
	if not off:
		place = DOORS["masjid"]
		_wear(false)
		by_hand = true
		_same_pair()
		_put(_shelf(here), true)
	elif _behind(here).is_empty():
		_on(true)
	else:
		_put(_shelf(here))
	game.sound.play("cloth", here, -8.0)

# --- Everybody else ----------------------------------------------------------

## Visitors of the masjid and the family at home are barefoot too. A few people at a time, and one change of clothes at a time.
func _guests(here: Vector3) -> void:
	var all: Array = game.crowd.everyone()
	var family: Array = game.people.values()
	for i in mini(12, all.size()):
		turn = (turn + 1) % all.size()
		var n: Node3D = all[turn]
		var bare: bool = n.model.get_meta("unshod", false)
		if not bare and n.global_position.distance_squared_to(here) > 6400.0:
			continue
		var inside := not _behind(n.global_position, "" if n in family else "masjid").is_empty()
		if inside != bare:
			_mark(n.model, not inside)
			return
