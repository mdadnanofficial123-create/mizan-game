extends Node
## The keeper of a stall that was broken. He jumps clear, calls out, and gathers what can be saved, on his knees and by hand. One can
## help him, pay for it, or go away; he remembers which. Nothing here runs while no stall is broken and nothing is left open.
## What was not made good stands in GameState.city["stalls"]: {keeper: {day, cost, left, night, sorry}}.

const Names := preload("res://scripts/names.gd")
const Moves := preload("res://scripts/world/moves.gd")
const Tumble := preload("res://scripts/systems/tumble.gd")
const HANDS := 2  # So many keepers work at once. The others stand and look.
const ROUNDS := 6  # So often he goes down on his knees; the rest is for the birds.
const HEARD := 32.0  # Metres.
const GONE := 45.0  # Whoever is farther than this has gone away.
const ASLEEP := 60.0  # Nobody sees him from there.
const APART := 1.6  # Metres between two who work at the same stall.
const CELL := 0.3
const WIDE := 7.5  # Metres round the stall in which he looks for his way.
const REACH := 0.60  # From the feet to the place where the hands of "kneel_work" are, for somebody of 1.78 m.
const LOW := Vector2(0.85, 4.15)  # The seconds of that clip in which the hands are down.
const TAKE := [0.32, 0.42, 0.30]  # Reaching for a thing, moving it, letting go.
const SHOUTS := ["My stall! Ya Allah, my stall!", "Ya Latif! All of it, on the ground!", "La hawla wa la quwwata illa billah! My stall!"]
const MURMURS := ["This one is still good.", "Only bruised. Somebody will want it.", "Alhamdulillah, it is only boards and fruit.", "I tied that roof up myself this morning.", "Bismillah. One after the other."]
const SAVED := ["That is what can be saved. The rest is for the birds.", "Enough. What is left, the birds may have."]

var game: Node3D
var stalls := {}  # Number of the breakable thing: its keeper.
var jobs: Array[Dictionary] = []
var spot: Area3D
var by := {}  # Whom the spot stands at: {n, job} or {n, id}.
var tick := 0.0
var usual := Callable()  # What people say otherwise, see folk.gd.
var cost_us := 0  # For the tests: how long the last step took.

func _ready() -> void:
	set_physics_process(false)

func start() -> void:
	var posts: Array = game.crowd.strangers.filter(func(n: Node3D) -> bool: return n.has_meta("post") and not game.actions.is_child(n))
	for i: int in game.world.frails.size():
		var f: Dictionary = game.world.frails[i]
		if f.is_empty() or f["kind"] != "stall":
			continue
		var near := 1.7
		for n: Node3D in posts:
			var far := _post(n).distance_to(f["node"].global_position)
			if far < near:
				near = far
				stalls[i] = n
	spot = game.place("stall_keeper", Vector3(0, -60, 0), 2.1, _prompt, func() -> void: await _talk(), false)
	game.city.breakage.broke.connect(_broke)
	usual = game.crowd.voice
	game.crowd.voice = line
	set_physics_process(not _open().is_empty())

static func _open() -> Dictionary:
	return GameState.city.get_or_add("stalls", {})

static func _post(n: Node3D) -> Vector3:
	var at: Array = n.get_meta("post")["pos"]
	return Vector3(at[0], at[1], at[2])

static func _at_work(n: Node3D) -> bool:
	var p: Dictionary = n.get_meta("post")
	return PrayerClock.hour >= float(p.get("from", 6.0)) and PrayerClock.hour < float(p.get("to", 21.5))

func _name(n: Node3D) -> String:
	return Names.short(n)

## Boards, cloth, and what lay on them: more than a day's takings nobody asks.
func _fair(i: int) -> int:
	var sum := 6.0
	for id: String in game.world.frails[i]["apart"].get_bound_arguments()[1]:
		sum += 3.0 * maxf(1.0, float(game.city.bag.items.get(id, {}).get("price", 1.0)))
	return clampi(int(round(sum)), 8, 30)

## No trade where there is only a heap of boards.
func in_ruins(at: Vector3) -> bool:
	return stalls.keys().any(func(i: int) -> bool: return game.city.breakage.hurt.get(i, {}).get("broken", false) and game.world.frails[i]["node"].global_position.distance_to(at) < 3.0)

# --- It breaks ---------------------------------------------------------------

func _broke(i: int) -> void:
	var n: Node3D = stalls.get(i)
	if not is_instance_valid(n) or n.has_meta("dead"):
		return
	for j in jobs.duplicate():
		if j["n"] == n:
			_let_go(j)
			jobs.erase(j)
	var at: Vector3 = game.world.frails[i]["node"].global_position
	var c: CharacterBody3D = game.rides.under_way()
	var mine: bool = c != null and c.global_position.distance_to(at) < 9.0
	var here: bool = n.visible and _at_work(n)
	if mine:
		_open()[game.actions.id_of(n)] = {"day": GameState.day, "cost": _fair(i), "left": false, "night": not here}
	if here:
		jobs.append({"i": i, "n": n, "state": game.city.breakage.hurt[i], "at": at, "stage": "start", "left": 0.06, "mine": mine, "cost": _fair(i), "paid": false, "helped": false, "bare": false,
			"taken": {}, "rounds": 0, "saved": 0, "failed": 0, "grid": null, "todo": [], "under": {}, "places": {}, "face": null, "work": {}, "jumped": float(game.city.impact.recent.get(n, -9.0)), "wind": 0.0, "talks": false})
	set_physics_process(true)

func _physics_process(delta: float) -> void:
	if not GameState.explore:
		return
	var began := Time.get_ticks_usec()
	for j: Dictionary in jobs.duplicate():
		_step(j, delta)
	tick -= delta
	if tick <= 0.0:
		tick = 0.25
		_place_spot()
		if jobs.is_empty() and _open().is_empty():
			set_physics_process(false)
	cost_us = Time.get_ticks_usec() - began

## Something else has got hold of him: he lies hurt, or somebody fights with him.
func _elsewhere(n: Node3D) -> bool:
	return n.has_meta("down") or n.has_meta("dying") or n.has_meta("dead") or game.fight.foe == n or game.city.pursuit.who == n or game.actions.fallen == n or not n.visible

func _step(j: Dictionary, delta: float) -> void:
	var n: Node3D = j["n"]
	if not is_instance_valid(n):
		jobs.erase(j)
		return
	if not is_same(game.city.breakage.hurt.get(j["i"]), j["state"]):
		_back_to_work(j)
		return
	var far: float = game.city.breakage._here().distance_to(j["at"])
	if j["mine"] and far > GONE:
		_walked_off(j)
	if j["stage"] == "night":  # He goes when nobody looks, see crowd.gd, and stands at his place in the morning.
		if not n.visible or _at_work(n):
			_back_to_work(j)
		return
	if _elsewhere(n):
		if j["stage"] != "away":
			_let_go(j)
			j["stage"] = "away"
		j["left"] = 2.0
		return
	j["left"] -= delta
	if j["stage"] == "away":
		if j["left"] <= 0.0 and not n.busy:
			_hold(n)
			_go_to(j, "look", 1.0)
		return
	if not _at_work(n) and not j["talks"] and (far > ASLEEP or j["stage"] in ["look", "walk", "done"]):
		_let_go(j)
		n.busy = false
		n.settle_down()
		j["stage"] = "night"
		return
	var leapt: float = game.city.impact.recent.get(n, -9.0)
	if leapt > float(j["jumped"]) and j["stage"] != "start":  # A vehicle came at him once more.
		j["jumped"] = leapt
		_drop_work(j)
		n.route = []
		_go_to(j, "look", 1.4)
		return
	if j["face"] != null:
		var to: Vector3 = (j["face"] as Vector3) - n.global_position
		n.rotation.y = lerp_angle(n.rotation.y, atan2(to.x, to.z), minf(1.0, delta * 6.0))
	match j["stage"]:
		"start":
			if j["left"] <= 0.0:
				_jump(j)
		"jumped":
			if j["left"] <= 0.0:
				_cry(j, far)
		"cry":
			if j["left"] <= 0.0:
				n.play("idle")
				j["face"] = j["at"]
				_go_to(j, "look", 0.8)
		"look":
			if j["left"] <= 0.0 and far < ASLEEP and not j["talks"]:
				j["left"] = 0.5
				if n.anim.current_animation != "idle":
					n.play("idle")
				if _may_work(j) and not _rolling(j):
					_plan(j)
		"walk":
			_walk(j)
		"turn":
			if j["left"] <= 0.0:
				_kneel(j)
		"kneel":
			if not work(j["work"], delta):
				j["saved"] += int(j["work"]["moved"])
				j["rounds"] += 1
				j["face"] = null
				n.play("idle")
				_go_to(j, "look", 0.7)

func _go_to(j: Dictionary, stage: String, seconds: float) -> void:
	j["stage"] = stage
	j["left"] = seconds

## From now on he is ours: nobody chats with him, and the evening does not take him away in the middle of it.
func _hold(n: Node3D) -> void:
	game.city.banter.stop_for(n)
	if n.rest_pose != "":
		game.Postures.release(n.model)
		n.rest_pose = ""
	n.route = []
	n.busy = true
	n.set_meta("scene", true)
	n.anim.speed_scale = 1.0

func _drop_work(j: Dictionary) -> void:
	if not (j["work"] as Dictionary).is_empty():
		_end_work(j["work"])
		j["work"] = {}

func _let_go(j: Dictionary) -> void:
	var n: Node3D = j["n"]
	_drop_work(j)
	n.anim.speed_scale = 1.0
	n.remove_meta("scene")
	j["face"] = null

func _back_to_work(j: Dictionary) -> void:
	var n: Node3D = j["n"]
	jobs.erase(j)
	_let_go(j)
	if n.has_meta("down") or n.has_meta("dead"):  # Whoever looks after him puts him back as well.
		return
	n.global_position = _post(n)
	n.rotation.y = n.home_yaw
	n.reset_physics_interpolation()
	n.busy = false
	n.settle_down(n.get_meta("post").get("pose", ""))

func _jump(j: Dictionary) -> void:
	var n: Node3D = j["n"]
	_hold(n)
	var leapt: float = game.city.impact.recent.get(n, -9.0)
	_go_to(j, "jumped", 0.95)
	if game.city.impact.time - leapt < 0.8:  # He has jumped out of the way of the bumper already.
		j["jumped"] = leapt
		return
	var way: Vector3 = (n.global_position - j["at"]).slide(Vector3.UP).normalized()
	n.anim.play("dodge", 0.08)
	if n._reach(way) > 1.3:
		create_tween().set_trans(Tween.TRANS_SINE).set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).tween_property(n, "global_position", n.global_position + way * 0.8, 0.3)

func _cry(j: Dictionary, far: float) -> void:
	var n: Node3D = j["n"]
	j["face"] = game.city.breakage._here() if j["mine"] and far < 14.0 else j["at"]
	n.play("talk_open")
	_go_to(j, "cry", 3.4)
	if far < HEARD:
		game.hud.show_toast("%s: \"%s\"" % [_name(n), SHOUTS.pick_random()], 3.5)

## Read along at the bottom by whoever stands close, as with other talk in the street.
func _murmur(j: Dictionary, text: String) -> void:
	var said := {"speaks": j["n"], "text": text}
	game.city.banter.alone.append(said)
	get_tree().create_timer(4.0, false).timeout.connect(func() -> void: game.city.banter.alone.erase(said))

func _may_work(j: Dictionary) -> bool:
	var here: Vector3 = game.city.breakage._here()
	var mine: float = here.distance_squared_to(j["at"])
	return jobs.filter(func(o: Dictionary) -> bool: return not is_same(o, j) and not o["stage"] in ["away", "night", "done"] and here.distance_squared_to(o["at"]) < mine).size() < HANDS

# --- Finding a place to work -------------------------------------------------

## The drawings in which his fallen goods are, see tumble.gd.
func _goods(j: Dictionary) -> Array:
	return j["state"]["pieces"].filter(func(b: Variant) -> bool: return is_instance_valid(b) and b is MultiMeshInstance3D and b.has_meta("stock"))

func _rolling(j: Dictionary) -> bool:
	var all := _goods(j)
	return game.city.tumble.flying.any(func(f: Dictionary) -> bool: return f["n"] in all)

static func _middle(n: MultiMeshInstance3D, i: int) -> Vector3:
	var s: Dictionary = n.get_meta("stock")
	return n.global_transform * ((s["places"][i] as Transform3D) * Tumble.box_of(s).get_center())

## Everything that lies open on the ground and is not in a pile yet: [drawing, which, where].
func _lying(j: Dictionary) -> Array:
	var out := []
	for n: MultiMeshInstance3D in _goods(j):
		var gone: Array = n.get_meta("gone", [])
		for i in n.get_meta("stock")["places"].size():
			if not i in gone and not j["taken"].has([n, i]):
				var at := _middle(n, i)
				if absf(at.y - j["at"].y) < 0.3 and not j["under"].has(_cell(j, at)):
					out.append([n, i, at])
	return out

func _cell(j: Dictionary, at: Vector3) -> Vector2i:
	return Vector2i(roundi((at.x - j["at"].x) / CELL), roundi((at.z - j["at"].z) / CELL))

func _spot(j: Dictionary, c: Vector2i) -> Vector3:
	return Vector3(j["at"].x + c.x * CELL, j["at"].y, j["at"].z + c.y * CELL)

## Where the wreckage lies: one goes round what is high, and does not step on boards and cloth if it can be helped. A few pieces in
## every step, so that no picture has to wait for it. True when all of it is known.
func _chart(j: Dictionary) -> bool:
	if j["grid"] == null:
		var g := AStarGrid2D.new()
		var half := int(WIDE / CELL)
		g.region = Rect2i(-half, -half, half * 2 + 1, half * 2 + 1)
		g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		g.update()
		j["grid"] = g
		j["under"] = {}
		j["todo"] = game.city.breakage.pieces + j["state"]["pieces"].filter(func(b: Variant) -> bool: return is_instance_valid(b) and not b is RigidBody3D)
		return false
	var began := Time.get_ticks_usec()
	while not j["todo"].is_empty():
		var b: Variant = j["todo"].pop_back()
		if is_instance_valid(b) and not b is MultiMeshInstance3D and b.global_position.distance_squared_to(j["at"]) < WIDE * WIDE * 1.5:
			_mark(j, b)
		if Time.get_ticks_usec() - began > 60:
			return false
	return true

func _mark(j: Dictionary, b: Node3D) -> void:
	var g: AStarGrid2D = j["grid"]
	var at: Vector3 = j["at"]
	var points := PackedVector2Array()
	var top := 0.0
	for m: Node in b.get_children() + [b]:
		if not m is MeshInstance3D or m.mesh == null:
			continue
		var place: Transform3D = m.global_transform
		var box: AABB = m.get_aabb()
		for k in 8:
			var p := place * box.get_endpoint(k) - at
			points.append(Vector2(p.x, p.z) / CELL)
			top = maxf(top, p.y)
	if points.size() < 3:
		return
	var high: bool = top > 0.16 and b is RigidBody3D
	var shut: bool = high and top > 0.45  # Over anything lower he steps when there is no other way out.
	var hull := Geometry2D.convex_hull(points)
	var grown := Geometry2D.offset_polygon(hull, 0.8 if high else 0.25)
	if grown.is_empty():
		return
	var own := hull
	hull = grown[0]
	var box := Rect2(hull[0], Vector2.ZERO)
	for p in hull:
		box = box.expand(p)
	for x in range(ceili(box.position.x), floori(box.end.x) + 1):
		for z in range(ceili(box.position.y), floori(box.end.y) + 1):
			var c := Vector2i(x, z)
			if g.region.has_point(c) and Geometry2D.is_point_in_polygon(Vector2(x, z), hull):
				if b is RigidBody3D and Geometry2D.is_point_in_polygon(Vector2(x, z), own):
					j["under"][c] = true  # What lies under a board cannot be taken. On cloth it can, and one can kneel there too.
				if shut:
					g.set_point_solid(c)
				else:
					g.set_point_weight_scale(c, maxf(g.get_point_weight_scale(c), 9.0 if high else (5.0 if b is RigidBody3D else 2.0)))

func _free(g: AStarGrid2D, c: Vector2i) -> bool:
	return g.region.has_point(c) and not g.is_point_solid(c) and g.get_point_weight_scale(c) < 4.0

## A place to kneel from which the hands reach as much as possible, and the way there: {stand, at, way}, or nothing.
## `who` looks for it: two never kneel within an arm's length of each other.
func _find(j: Dictionary, who: String, from: Vector3, tall: float, not_me: Array[RID]) -> Dictionary:
	var others: Array = j["places"].keys().filter(func(o: String) -> bool: return o != who).map(func(o: String) -> Vector3: return j["places"][o])
	if not _chart(j):
		return {"wait": true}
	var g: AStarGrid2D = j["grid"]
	var start_ := _cell(j, from)
	if not g.region.has_point(start_):
		return {}
	for x in range(-1, 2):  # Wherever one stands, one can step out of it.
		for z in range(-1, 2):
			if g.region.has_point(start_ + Vector2i(x, z)):
				g.set_point_solid(start_ + Vector2i(x, z), false)
	var cells := {}
	for o: Array in _lying(j):
		if g.region.has_point(_cell(j, o[2])):
			(cells.get_or_add(Vector2i(roundi(o[2].x / 0.4), roundi(o[2].z / 0.4)), []) as Array).append(o[2])
	var best := []  # [how good, middle of what lies close together]
	for c: Vector2i in cells:
		var sum := Vector3.ZERO
		var many := 0
		for x in 2:
			for z in 2:
				for at: Vector3 in cells.get(c + Vector2i(x, z), []):
					sum += at
					many += 1
		if others.any(func(o: Vector3) -> bool: return o.distance_to(sum / many) < APART):
			continue
		best.append([minf(many, 7.0) - 0.4 * from.distance_to(sum / many), sum / many])
	best.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for h: Array in best.slice(0, best.size() if who == "you" else (12 if j["failed"] > 0 else 4)):  # Whoever offers to help is not sent away for nothing.
		var at: Vector3 = h[1]
		at.y = j["at"].y
		var sides := range(8).map(func(k: int) -> Vector3: return at + Vector3.BACK.rotated(Vector3.UP, k * TAU / 8.0) * REACH * tall / 1.78)
		sides.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(from) < b.distance_squared_to(from))
		for stand: Vector3 in sides:
			var c := _cell(j, stand)
			var back: Vector3 = (stand - at).normalized()
			if not _free(g, c) or others.any(func(o: Vector3) -> bool: return o.distance_to(stand) < APART) or [back * 0.33 + back.cross(Vector3.UP) * 0.25, back * 0.33 - back.cross(Vector3.UP) * 0.25, back.cross(Vector3.UP) * 0.3, back.cross(Vector3.DOWN) * 0.3].any(func(off: Vector3) -> bool: return j["under"].has(_cell(j, stand + off))):
				continue  # No room for the knees and feet.
			var way := g.get_id_path(start_, c)
			if way.is_empty():
				continue
			if not _clear(j, way, not_me, others):  # The cells in the way are marked now: another way in a moment.
				return {"again": true}
			j["places"][who] = stand
			return {"stand": stand, "at": at, "way": _short(j, way, stand)}
	return {}

## Walls, other stalls, people and vehicles that stand there are looked for only along the way that is to be walked.
func _clear(j: Dictionary, way: Array[Vector2i], not_me: Array[RID], others: Array) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.44, 1.0, 0.44)
	q.shape = box
	q.collision_mask = 1
	q.exclude = not_me
	var free := true
	for c in way.slice(1):
		q.transform.origin = _spot(j, c) + Vector3(0, 0.8, 0)
		if others.any(func(o: Vector3) -> bool: return o.distance_to(_spot(j, c)) < 0.8) or not game.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
			j["grid"].set_point_solid(c)
			free = false
	return free

## Straight on where nothing lies in between.
func _short(j: Dictionary, way: Array[Vector2i], stand: Vector3) -> Array:
	var out := []
	var from := way[0]
	for k in range(1, way.size()):
		var steps := maxi(1, int(Vector2(way[k] - from).length() * 2.0))
		if range(1, steps).any(func(s: int) -> bool: return not _free(j["grid"], Vector2i((Vector2(from).lerp(Vector2(way[k]), float(s) / steps)).round()))):
			from = way[k - 1]
			out.append(_spot(j, from))
	out.append(stand)
	return out

func _plan(j: Dictionary) -> void:
	var n: Node3D = j["n"]
	if j["rounds"] >= ROUNDS or j["failed"] > 30:  # He does not give up because a board or somebody was in the way a few times.
		_done(j)
		return
	var not_me: Array[RID] = [n.body.get_rid()]
	var to := _find(j, "keeper", n.global_position, n.tall, not_me)
	if to.has("wait"):
		j["left"] = 0.0
		return
	if to.is_empty() or to.has("again"):
		j["failed"] += 1 if to.has("again") else 8
		j["grid"] = j["grid"] if to.has("again") else null  # What stood in the way may have left.
		return
	j["goal"] = to
	j["face"] = null
	_go_to(j, "walk", 14.0)
	var way: Array = to["way"]
	var before: Vector3 = way[-2] if way.size() > 1 else n.global_position
	if n.global_position.distance_to(to["stand"]) < 0.3:
		return
	# Walkers count as there 35 cm before the last point, so that one lies a little farther on.
	var points := way.map(func(p: Vector3) -> Array: return [p, null])
	points[-1] = [to["stand"] + (to["stand"] - before).slide(Vector3.UP).normalized() * 0.3, null]
	n.busy = false
	n.go(points)

func _walk(j: Dictionary) -> void:
	var n: Node3D = j["n"]
	if j["talks"] or game.crowd.nearby == n and n.busy and not n.route.is_empty():
		j["left"] = 14.0
		return
	if not n.route.is_empty() and j["left"] > 0.0:
		return
	var there: bool = n.global_position.distance_to(j["goal"]["stand"]) < 0.4
	n.route = []
	n.busy = true
	n.play("idle")
	n.anim.speed_scale = 1.0
	n.alive.feet_speed = 0.0
	n.alive.lean_goal = Vector2.ZERO
	if not there:
		j["failed"] += 1
		j["grid"] = null
		_go_to(j, "look", 0.5)
		return
	j["face"] = j["goal"]["at"]
	_go_to(j, "turn", 0.55)

func _kneel(j: Dictionary) -> void:
	var n: Node3D = j["n"]
	j["face"] = null
	j["work"] = begin_work(j, n.model, n.alive, n.anim, n.tall, 0.85 if str(n.model.get_meta("kind")) == "elder" else 1.0)
	_go_to(j, "kneel", 0.0)
	if j["rounds"] % 2 == 0:
		_murmur(j, MURMURS[(int(j["i"]) + int(j["rounds"])) % MURMURS.size()])

func _done(j: Dictionary) -> void:
	j["places"]["keeper"] = j["n"].global_position
	j["face"] = j["at"]
	j["n"].play("idle")
	_go_to(j, "done", 0.0)
	if j["saved"] > 0:
		_murmur(j, SAVED[int(j["i"]) % SAVED.size()])

# --- The hands ---------------------------------------------------------------

## On the knees: the recorded movement for the body, and the hands really go to what lies there and put it together in a pile.
## The keeper and the player do it alike.
func begin_work(j: Dictionary, model: Node3D, alive: Node, anim: AnimationPlayer, tall: float, pace: float) -> Dictionary:
	var ahead: Vector3 = model.global_basis.z.slide(Vector3.UP).normalized()
	var at: Vector3 = model.global_position + ahead * REACH * tall / 1.78
	var near := _lying(j).filter(func(o: Array) -> bool: return Vector2(o[2].x - at.x, o[2].z - at.z).length() < 0.42 * tall / 1.78)
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[2].distance_squared_to(at) < b[2].distance_squared_to(at))
	var w := {"job": j, "alive": alive, "anim": anim, "t": 0.0, "pace": pace, "long": anim.get_animation("kneel_work").length, "at": at, "side": ahead.cross(Vector3.DOWN), "near": near, "arm": 0.70 * tall / 1.78,
		"hands": {".L": {}, ".R": {}}, "since": 9.0, "slots": {}, "moved": 0}
	alive.palm = func(side: String, _wrist: Vector3) -> Array:
		var h: Dictionary = w["hands"][side]
		return [Vector3.ZERO, 0.0] if h.is_empty() else [h["at"], h["w"]]
	anim.speed_scale = pace
	anim.play("kneel_work", 0.2)
	return w

## One step of it. False when it is over. The clock is our own: the clip stands still while nobody looks.
func work(w: Dictionary, delta: float) -> bool:
	w["t"] += delta * float(w["pace"])
	w["since"] += delta
	w["alive"].lean_goal = Vector2(0.14 if w["t"] > LOW.x and w["t"] < LOW.y else 0.0, 0.0)
	for side: String in [".L", ".R"]:
		var h: Dictionary = w["hands"][side]
		if h.is_empty():
			if w["t"] > LOW.x and w["t"] < LOW.y - 0.75 and w["since"] > 0.42:
				_take(w, side)
			continue
		h["s"] += delta
		var o: Array = h["good"]
		if not is_instance_valid(o[0]) or o[1] in (o[0].get_meta("gone", []) as Array):  # Somebody else has it now.
			w["hands"][side] = {}
			continue
		var s: float = h["s"]
		var k := clampf((s - TAKE[0]) / TAKE[1], 0.0, 1.0)
		var where: Vector3 = (o[2] as Vector3).lerp(h["to"], smoothstep(0.0, 1.0, k)) + Vector3(0, sin(k * PI) * 0.07, 0)
		h["at"] = where + Vector3(0, h["high"], 0)
		h["w"] = smoothstep(0.0, TAKE[0], s) * (1.0 - smoothstep(0.0, TAKE[2], s - TAKE[0] - TAKE[1]))
		if s > TAKE[0] and not h["put"]:
			game.city.tumble.lay(o[0], o[1], where)
			if k >= 1.0:
				h["put"] = true
				w["moved"] += 1
		if s > TAKE[0] + TAKE[1] + TAKE[2]:
			w["hands"][side] = {}
	if w["t"] < float(w["long"]) - 0.08:
		return true
	_end_work(w)
	return false

## The next thing for this hand: one on its own side, or in the middle.
func _take(w: Dictionary, side: String) -> void:
	var own := 1.0 if side == ".L" else -1.0
	var sk: Skeleton3D = w["alive"].sk
	var shoulder := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("upper_arm" + side)).origin
	for o: Array in w["near"]:
		var off: float = (o[2] - w["at"]).dot(w["side"]) * own
		if off < -0.10 or w["alive"].active and shoulder.distance_to(o[2]) > w["arm"]:
			continue
		w["near"].erase(o)
		if not is_instance_valid(o[0]) or w["job"]["taken"].has([o[0], o[1]]) or o[1] in (o[0].get_meta("gone", []) as Array):
			return
		w["job"]["taken"][[o[0], o[1]]] = true
		o[2] = _middle(o[0], o[1])
		var s: Dictionary = o[0].get_meta("stock")
		var half: Vector3 = Tumble.box_of(s).size * (o[0].global_transform.basis * (s["places"][o[1]] as Transform3D).basis).get_scale() * 0.5
		w["hands"][side] = {"good": o, "to": _slot(w, s["id"], half, o[2].y), "s": 0.0, "at": o[2], "w": 0.0, "put": false, "high": half[half.min_axis_index()] * 0.8}
		w["since"] = 0.0
		return

## Where it goes in the pile: round things in a small pyramid, flat ones on each other. Every kind has a pile of its own.
func _slot(w: Dictionary, id: String, half: Vector3, low: float) -> Vector3:
	var slots: Dictionary = w["slots"]
	if not slots.has(id):
		slots[id] = [0, slots.size()]
	var k: int = slots[id][0]
	slots[id][0] = k + 1
	var row: int = slots[id][1]
	var side: Vector3 = w["side"]
	var ahead := side.cross(Vector3.UP)
	var at: Vector3 = w["at"] + side * 0.27 * [0.0, 1.0, -1.0, 0.0][row % 4]
	at.y = low
	var least := half[half.min_axis_index()]
	var most := half[half.max_axis_index()]
	if least > most * 0.6:
		if k == 3:
			return at + Vector3(0, most * 1.6, 0)
		var a := k * TAU / 3.0 if k < 3 else (k - 4) * TAU / 6.0 + 0.5
		return at + (side * cos(a) + ahead * sin(a)) * most * (1.17 if k < 3 else 2.6)
	return at + side * (most if k % 2 == 0 else -most) * 0.9 + Vector3(0, least * 2.0 * int(k / 2.0), 0)

func _end_work(w: Dictionary) -> void:
	if is_instance_valid(w["alive"]):
		w["alive"].palm = Callable()
		w["alive"].lean_goal = Vector2.ZERO
		w["anim"].speed_scale = 1.0

# --- You ---------------------------------------------------------------------

func _place_spot() -> void:
	by = {}
	var here: Vector3 = game.player.global_position
	var near := 4.0
	for j in jobs:
		var far: float = j["n"].global_position.distance_to(here)
		if far < near and not j["stage"] in ["start", "jumped", "away", "night"]:
			near = far
			by = {"n": j["n"], "job": j}
	if by.is_empty() and not _open().is_empty():
		for n: Node3D in game.crowd.around(here):
			var id: String = game.actions.id_of(n)
			if _open().has(id) and n.has_meta("post") and not _elsewhere(n) and not n.busy and not jobs.any(func(j: Dictionary) -> bool: return j["n"] == n):
				by = {"n": n, "id": id}
	spot.global_position = by["n"].global_position if not by.is_empty() else Vector3(0, -60, 0)

func _prompt() -> String:
	if by.is_empty() or not is_instance_valid(by["n"]) or game.player.carrying:
		return ""
	if by.has("id"):
		return "Talk to %s about the stall" % Names.mid(by["n"])
	return "" if by["job"]["paid"] and not _to_help(by["job"]) else "Talk to %s" % Names.mid(by["n"])

## Something still lies there that a hand can reach, and one has not helped yet.
func _to_help(j: Dictionary) -> bool:
	return not j["helped"] and not j["bare"] and not _lying(j).is_empty()

func _talk() -> void:
	if by.is_empty() or not is_instance_valid(by["n"]):
		return
	if by.has("id"):
		await _old_matter(by["n"], by["id"])
	else:
		await _on_the_spot(by["job"])

func _on_the_spot(j: Dictionary) -> void:
	var n: Node3D = j["n"]
	var cost: int = j["cost"]
	var words: String
	if j["paid"]:
		words = "You have paid, and more than the coins it was the coming back. Leave the fruit, if you are in a hurry."
	elif j["helped"]:
		words = "Look, half of it is saved. The boards I will have to buy."
	elif j["mine"]:
		words = "Everything I had for today stood on those boards. Were you hurt? No? Alhamdulillah. Then look at this."
	else:
		words = "I only turned round for a moment. Now it lies in the dust."
	var rows := []
	if _to_help(j):
		rows.append("Help gather it")
	if not j["paid"] and GameState.coins >= cost:
		rows.append(("Pay %d coins for the damage" if j["mine"] else "Give %d coins towards a new one") % cost)
	rows.append("Walk away")
	j["talks"] = true
	if j["stage"] in ["walk", "look", "cry", "done", "turn"]:  # On his knees he only looks up.
		n.route = []
		n.busy = true
		n.anim.speed_scale = 1.0
		j["face"] = game.player.global_position
		n.play("talk")
		_go_to(j, "look", 0.5)
	var pick: int = await game.popup.ask(game.actions.name_of(n), "\"%s\"" % words, rows, game.popup.LAST)
	j["talks"] = false
	if not is_instance_valid(n) or not j in jobs:
		return
	j["face"] = null
	if j["stage"] == "look":
		n.play("idle")
	var what: String = rows[pick] if pick >= 0 and pick < rows.size() else ""
	if what.begins_with("Help"):
		await _help(j)
	elif what.begins_with("Pay") or what.begins_with("Give"):
		_pay(j)

func _pay(j: Dictionary) -> void:
	var id: String = game.actions.id_of(j["n"])
	if j["paid"] or not GameState.spend(j["cost"]):
		return
	j["paid"] = true
	game.player.act("give")
	if j["mine"]:
		_settle(id)
		GameState.deed("people", "stall_paid", "Paid for a stall you broke", 5.0, {"choice": "paid", "barakah": 2.0, "who": [id]})
		GameState.change_trust(id, 8.0)
		game.hud.show_toast("%s: \"You could have driven on. May Allah put barakah in what you have left.\"" % _name(j["n"]), 5.0)
	else:
		GameState.deed("people", "stall_gift", "Gave towards a broken stall that was not your doing", 7.0, {"choice": "gave", "barakah": 4.0, "who": [id]})
		GameState.change_trust(id, 10.0)
		game.hud.show_toast("%s: \"But you did nothing!\" The coins are held for a while before they go into the pocket." % _name(j["n"]), 5.0)

## You go down on your knees beside him, twice, unless you walk on after the first time.
func _help(j: Dictionary) -> void:
	var p: CharacterBody3D = game.player
	if not p.seat.is_empty() or p.carrying or p.swimming:
		return
	var moved := 0
	p.set_frozen(true)
	for turn in 2:
		var not_me: Array[RID] = [p.get_rid()]
		var to := {}
		var none := 0
		var waits := 0
		for k in 600:
			if waits > 0:  # The keeper kneels where one could: he moves on in a moment.
				waits -= 1
				await get_tree().physics_frame
				continue
			to = _find(j, "you", p.global_position, p.tall, not_me)
			if to.has("way"):
				break
			if not to.has("again") and not to.has("wait"):
				none += 1
				waits = 20
				j["grid"] = null  # What stood in the way may have left, as when he looks himself.
				# As long as the keeper himself is at work he only is in the way for the moment, and one waits for him. A step ends the waiting.
				var most := 36 if not j["stage"] in ["away", "night"] and not _lying(j).is_empty() else 12
				if none > (most if moved == 0 else 2) or Input.get_vector("move_left", "move_right", "move_forward", "move_back").length() > 0.1:
					if OS.has_environment("PLAN"):
						print("      gave up after %d looks: keeper %s, %d lie, moved %d" % [none, j["stage"], _lying(j).size(), moved])
					break
			await get_tree().physics_frame
		if not to.has("way") or not j in jobs:
			break
		await _stroll(p, to)
		if not j in jobs or p.down:
			break
		var w := begin_work(j, p.model, p.alive, p.anim, p.tall, 1.0)
		while work(w, get_physics_process_delta_time()) and not p.down:
			await get_tree().physics_frame
		_end_work(w)
		moved += int(w["moved"])
		if not p.down:
			p._play("idle")
		if Input.get_vector("move_left", "move_right", "move_forward", "move_back").length() > 0.1:
			break
	p.set_frozen(false)
	j["places"].erase("you")
	if moved == 0:
		j["bare"] = true
		game.hud.show_toast("What is left lies under the boards. There is nothing to gather by hand.", 4.0)
		return
	j["saved"] += moved
	if j["helped"]:
		return
	var id: String = game.actions.id_of(j["n"])
	j["helped"] = true
	if not j["paid"]:
		j["cost"] = maxi(4, int(j["cost"] / 2.0))  # What was saved need not be paid.
	if j["mine"]:
		_settle(id)
	GameState.deed("people", "stall_helped", "Helped gather what fell from a stall", 3.0 if j["mine"] else 5.0, {"choice": "helped", "barakah": 2.0, "who": [id]})
	GameState.change_trust(id, 6.0)
	game.hud.show_toast("%s: \"%s\"" % [_name(j["n"]), "Two pairs of hands. Nobody was ever ruined by that." if j["mine"] else "You had nothing to do with it, and you knelt down in the dust. May Allah lift you up."], 5.0)

## The player walks to the place, at the pace of everybody else, and turns to it.
func _stroll(p: CharacterBody3D, to: Dictionary) -> void:
	p.alive.tread = func(_side: String, ankle: Vector3) -> Vector3: return ankle  # Or the feet would be held as if one stood still.
	var speed := 0.0
	for goal: Vector3 in to["way"]:
		var late := 6.0
		while late > 0.0 and not p.down:
			var delta := get_physics_process_delta_time()
			late -= delta
			var off := (goal - p.global_position).slide(Vector3.UP)
			if off.length() < 0.04:
				break
			speed = minf(speed + delta * 5.0, 1.35 * p.tall / 1.75)
			p.global_position += off.limit_length(speed * delta)
			if off.length() > 0.15:
				p.model.rotation.y = lerp_angle(p.model.rotation.y, atan2(off.x, off.z), minf(1.0, delta * 8.0))
			var gait: Array = Moves.gait(p.tall, speed, false, false, p.anim.current_animation)
			Moves.stride(p.anim, gait[0], gait[1])
			await get_tree().physics_frame
	p.alive.tread = Callable()
	p.anim.speed_scale = 1.0
	if p.down:
		return
	p._play("idle")
	var way: Vector3 = to["at"] - p.global_position
	var t := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_trans(Tween.TRANS_SINE)
	var from: float = p.model.rotation.y
	var turn := angle_difference(from, atan2(way.x, way.z))
	t.tween_method(func(k: float) -> void: p.model.rotation.y = from + turn * k, 0.0, 1.0, 0.15 + 0.2 * absf(turn))
	await t.finished

# --- What he remembers -------------------------------------------------------

func _settle(id: String) -> void:
	_open().erase(id)
	if not GameState.wrongs(id).is_empty():
		GameState.forgiven(id)

func _walked_off(j: Dictionary) -> void:
	var id: String = game.actions.id_of(j["n"])
	if not _open().has(id) or _open()[id]["left"] or _open()[id]["night"]:
		return
	_open()[id]["left"] = true
	GameState.deed("people", "stall_left", "Broke a stall and left its keeper with it", -5.0, {"choice": "left", "barakah": -2.0, "harmed": id, "who": [id]})
	GameState.change_trust(id, -10.0)
	game.hud.comment("Behind you somebody picks fruit out of the dust, alone.", 5.0)

## Later, when the stall stands again.
func _old_matter(n: Node3D, id: String) -> void:
	var m: Dictionary = _open()[id]
	var cost := int(m["cost"])
	var words := "You drove through my stall, and you drove on. I gathered it alone."
	if m["night"]:
		words = "Somebody broke my stall in the night. I found it in the morning. Did you see anything?"
	elif m.get("sorry", false):
		words = "I have not forgotten that you said sorry. The boards are not paid yet."
	elif not m["left"]:
		words = "The stall stands again, alhamdulillah. We never spoke about the boards, you and I."
	var rows := []
	if GameState.coins >= cost:
		rows.append(("It was me. Pay %d coins" if m["night"] else "Pay %d coins for the damage") % cost)
	if not m.get("sorry", false):
		rows.append("It was me. I am sorry" if m["night"] else "Say that you are sorry")
	rows.append("Not now")
	n.busy = true
	n.play("talk")
	var pick: int = await game.popup.ask(game.actions.name_of(n), "\"%s\"" % words, rows, game.popup.LAST)
	if is_instance_valid(n) and not _elsewhere(n) and not n.has_meta("scene"):
		n.busy = false
		n.settle_down(n.get_meta("post").get("pose", ""))
	var what: String = rows[pick] if pick >= 0 and pick < rows.size() else ""
	if not _open().has(id):
		return
	if what.contains("Pay") and GameState.spend(cost):
		game.player.act("give")
		_settle(id)
		GameState.deed("people", "stall_paid", "Came back and paid for a stall you broke", 6.0, {"choice": "paid", "barakah": 3.0, "who": [id]})
		GameState.change_trust(id, 14.0)
		game.hud.show_toast("%s: \"You came back for that? Then we are friends again. Take a date, take two.\"" % _name(n), 5.0)
	elif what.contains("sorry"):
		if not GameState.wrongs(id).is_empty():
			GameState.forgiven(id)
		m["sorry"] = true
		m["night"] = false
		GameState.deed("people", "stall_sorry", "Said sorry for a broken stall", 2.0, {"choice": "sorry", "who": [id]})
		GameState.change_trust(id, 4.0)
		game.hud.show_toast("%s: \"Sorry does not buy boards. But it was not easy to say, and I heard it. Pay when you can.\"" % _name(n), 5.0)

## What he says to a greeting, before what everybody says.
func line(n: Node3D) -> String:
	if n in stalls.values():
		var id: String = game.actions.id_of(n)
		var m: Dictionary = _open().get(id, {})
		if m.get("left", false) and not m.get("sorry", false):
			return "I know your face. It was behind the wheel when my stall came down."
		for k in range(GameState.memory.size() - 1, -1, -1):
			var e: Dictionary = GameState.memory[k]
			if GameState.day - int(e["day"]) > 4:
				break
			if e["id"] in ["stall_paid", "stall_helped", "stall_gift"] and id in e["who"]:
				if game.actions.first_today("stall_thanks", n):
					return "Look, new boards! And every time I lean on them I think of who knelt here with me." if e["id"] == "stall_helped" else "The new boards are better than the old ones. May Allah reward you for them."
				break
	return str(usual.call(n)) if usual.is_valid() else ""
