extends Node
## Small things that fall without a body of their own. They stay one of many in their drawing (Interiors.set_out): only their place
## changes, so a hundred apples cost less than two bodies. They fly, bounce, roll, and lie on a flat side in the end. What lies there can be taken,
## kicked and knocked like anything on a shelf (stock.gd), and then becomes a real body as far as the budget allows.

const Things := preload("res://scripts/world/things.gd")
const Interiors := preload("res://scripts/world/interiors.gd")
const MOST := 170  # In the air at one time. What is beyond that falls when others lie.
const LOOK := 5  # Steps from one look at what is in the way to the next.
const FAR := 7.0  # Metres that a drawing may reach beyond its shelf.

var game: Node3D
var flying: Array[Dictionary] = []
var moved := {}  # Drawings with something out of its place.
var turn := 0
var task := -1
var ready_ := {}
var leaving := false
static var _single := {}  # Goods: one of them alone, [mesh, box]

## Where one of them is, seen in the world, and the box of one of them.
static func box_of(s: Dictionary) -> AABB:
	return s["one"] if s.has("one") else Interiors.shelf_mesh(s["id"])[1]

## What the stalls sell is prepared beside the game, and the look of torn cloth is drawn once where nobody sees it.
func _ready() -> void:
	set_process(false)

func start() -> void:
	var ids := {}
	for f: Dictionary in game.world.frails:
		if not f.is_empty() and f["kind"] == "stall":
			for id: Variant in f["apart"].get_bound_arguments()[1]:
				ids[id] = true
	task = WorkerThreadPool.add_task(_prepare.bind(ids.keys()))
	set_process(true)
	var patch := MeshInstance3D.new()
	patch.mesh = QuadMesh.new()
	patch.mesh.size = Vector2.ONE * 0.01
	patch.material_override = preload("res://scripts/world/drape.gd").look()
	patch.position = Vector3(0, -0.3, 1.5)
	game.player.add_child(patch)
	get_tree().create_timer(4.0).timeout.connect(patch.queue_free)

func _prepare(ids: Array) -> void:
	for id: String in ids:
		if not leaving and not _single.has(id):
			ready_[id] = _make(id if Things.has(id) else "fruit")

func _process(_delta: float) -> void:
	if WorkerThreadPool.is_task_completed(task):
		_finish()

func _finish() -> void:
	WorkerThreadPool.wait_for_task_completion(task)  # Whoever starts one has to fetch it, or the game crashes when it is closed.
	_single.merge(ready_)
	task = -1
	set_process(false)

func _exit_tree() -> void:
	leaving = true
	if task >= 0:
		_finish()

static func _make(id: String) -> Array:
	var sets := Things.groups(id)
	var bare := Things.whole(id, Things.RAW, 1.0, [], [], (sets[0] as Dictionary).get("parts", []) if sets.size() > 0 else [])
	var mesh := bare.mesh
	bare.free()
	return [Things.plain(mesh, 260), mesh.get_aabb()]

## Number `i` of the drawing `n` comes loose and goes off with this speed.
func throw(n: MultiMeshInstance3D, i: int, v: Vector3, spin := Vector3.INF) -> void:
	for f in flying:
		if f["i"] == i and f["n"] == n:
			f["v"] = v
			f["calm"] = 0.0
			return
	if flying.size() >= MOST:
		return
	var s: Dictionary = n.get_meta("stock")
	if not s.has("home"):
		s["home"] = s["places"].duplicate()
		n.custom_aabb = (s["box"] as AABB).grow(FAR)
	moved[n] = true
	var place: Transform3D = n.global_transform * (s["places"][i] as Transform3D)
	var one := box_of(s)
	var size := place.basis.get_scale()
	var half := one.size * size * 0.5
	var small := half[half.min_axis_index()]
	flying.append({"n": n, "i": i, "at": place * one.get_center(), "turn": place.basis.get_rotation_quaternion(), "size": size, "mid": one.get_center(), "half": half,
		"round": half[half.max_axis_index()] / maxf(small, 0.001) < 1.4, "v": v, "spin": Vector3(randf_range(-6, 6), randf_range(-3, 3), randf_range(-6, 6)) if spin == Vector3.INF else spin,
		"floor": -INF, "hops": 0, "look": 0, "calm": 0.0, "age": 0.0})

func _physics_process(delta: float) -> void:
	if flying.is_empty() or not GameState.explore:
		return
	turn += 1
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var not_me: Array[RID] = [game.player.get_rid(), game.rides.car.get_rid()]
	for k in range(flying.size() - 1, -1, -1):
		var f := flying[k]
		if not is_instance_valid(f["n"]):
			flying.remove_at(k)
			continue
		var v: Vector3 = f["v"]
		var at: Vector3 = f["at"]
		f["age"] += delta
		if f["look"] <= 0:
			f["look"] = LOOK
			_look(space, f, at, v, delta, not_me)
			v = f["v"]
		f["look"] -= 1
		v.y -= 9.8 * delta
		at += v * delta
		var q: Quaternion = f["turn"]
		var spin: Vector3 = f["spin"]
		var fast := spin.length()
		if fast > 0.01:
			q = (Quaternion(spin / fast, fast * delta) * q).normalized()
		var half: Vector3 = f["half"]
		var low: float = (half.x + half.y + half.z) / 3.0
		if not f["round"]:
			var b := Basis(q)
			low = absf(b.x.y) * half.x + absf(b.y.y) * half.y + absf(b.z.y) * half.z
		var done := false
		if at.y - low <= f["floor"]:
			at.y = f["floor"] + low
			if v.y < -1.0 and f["hops"] < 3:
				f["hops"] += 1
				v = Vector3(v.x * 0.6, -v.y * 0.24, v.z * 0.6)
				spin *= 0.5
			else:
				v.y = 0.0
				var flat := Vector3(v.x, 0, v.z)
				var speed := flat.length()
				var slower := maxf(speed - (1.1 if f["round"] else 6.0) * delta, 0.0)
				v = flat * (slower / speed) if speed > 0.001 else Vector3.ZERO
				if f["round"]:
					spin = Vector3.UP.cross(v) / maxf(low, 0.01)
					done = slower < 0.08
				else:  # It tips onto the side that is nearly down already.
					spin = Vector3.ZERO
					f["calm"] += delta
					var goal := _flat_side(q, half)
					q = q.slerp(goal, minf(1.0, delta * 14.0))
					done = f["calm"] > 0.3
					if done:
						q = goal
						var b := Basis(q)
						at.y = f["floor"] + absf(b.x.y) * half.x + absf(b.y.y) * half.y + absf(b.z.y) * half.z
		elif at.y < -8.0 or f["age"] > 9.0:
			done = true
		f["v"] = v
		f["at"] = at
		f["turn"] = q
		f["spin"] = spin
		_show(f)
		if done:
			var n: MultiMeshInstance3D = f["n"]
			var s: Dictionary = n.get_meta("stock")
			s["box"] = (s["box"] as AABB).merge((s["places"][f["i"]] as Transform3D) * box_of(s))
			flying.remove_at(k)

## A floor below, or a wall ahead.
func _look(space: PhysicsDirectSpaceState3D, f: Dictionary, at: Vector3, v: Vector3, delta: float, not_me: Array[RID]) -> void:
	var step := v * delta * (LOOK + 2)
	var flat := Vector3(step.x, 0, step.z)
	if flat.length_squared() > 0.0025:
		var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + flat * 1.2, 1, not_me))
		if not wall.is_empty() and absf(wall["normal"].y) < 0.6 and not wall["collider"] is RigidBody3D:
			var away: Vector3 = wall["normal"]
			f["v"] = (v - away * v.dot(away) * 1.3) * 0.6
			flat = Vector3.ZERO
	var from := at + flat + Vector3(0, 0.05, 0)
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from - Vector3(0, 6.0, 0), 1, not_me))
	if not hit.is_empty() and hit["collider"] is RigidBody3D and not hit["collider"].sleeping and not hit["collider"].freeze:
		var under := not_me.duplicate()  # What is still moving is gone in a moment, and this would hang in the air.
		under.append(hit["rid"])
		hit = space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from - Vector3(0, 6.0, 0), 1, under))
	f["floor"] = hit["position"].y + 0.004 if not hit.is_empty() else -INF

## A hand puts it there, the way round it lies.
func lay(n: MultiMeshInstance3D, i: int, at: Vector3) -> void:
	for k in range(flying.size() - 1, -1, -1):
		if flying[k]["i"] == i and flying[k]["n"] == n:
			flying.remove_at(k)
	var s: Dictionary = n.get_meta("stock")
	var place: Transform3D = n.global_transform * (s["places"][i] as Transform3D)
	place.origin = at - place.basis * box_of(s).get_center()
	s["places"][i] = n.global_transform.affine_inverse() * place
	s["box"] = (s["box"] as AABB).merge((s["places"][i] as Transform3D) * box_of(s))
	n.multimesh.set_instance_transform(i, s["places"][i])

static func _flat_side(q: Quaternion, half: Vector3) -> Quaternion:
	var b := Basis(q)
	var best := Vector3.UP
	var score := -1.0
	for k in 3:
		var up: float = b[k].y
		var mark := absf(up) - half[k] / maxf(half[half.max_axis_index()], 0.001) * 0.45  # It hardly stands on its end.
		if mark > score:
			score = mark
			best = b[k] * signf(up if up != 0.0 else 1.0)
	return (Quaternion(best.normalized(), Vector3.UP) if best.normalized().dot(Vector3.UP) < 0.9999 else Quaternion.IDENTITY) * q

func _show(f: Dictionary) -> void:
	var n: MultiMeshInstance3D = f["n"]
	var turned := Basis(f["turn"] as Quaternion).scaled_local(f["size"])
	var local := n.global_transform.affine_inverse() * Transform3D(turned, f["at"] - turned * (f["mid"] as Vector3))
	n.get_meta("stock")["places"][f["i"]] = local
	n.multimesh.set_instance_transform(f["i"], local)

## A handful out of a tray that has burst: `many` of them fall from random places in `area`, one single apple each.
func scatter(id: String, place: Transform3D, area: AABB, many: int, tone: Color, way: Vector3, speed: float, shop: String) -> MultiMeshInstance3D:
	if not Things.has(id):
		id = "fruit"
	var sets := Things.groups(id)
	var group: Dictionary = sets[0] if sets.size() > 0 else {}
	if not _single.has(id):
		_single[id] = _make(id)
	var one: AABB = _single[id][1]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _single[id][0]
	mm.instance_count = many
	var places := []
	var tones := []
	for i in many:
		var turned := Basis(Vector3.UP, randf() * TAU)
		var at := area.position + area.size * Vector3(randf(), 0.7 + randf() * 0.7, randf())
		places.append(Transform3D(turned, at - turned * one.get_center()))
		tones.append(tone)
		mm.set_instance_transform(i, places[i])
		mm.set_instance_custom_data(i, tone)
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.set_meta("stock", {"id": id, "places": places, "tones": tones, "shop": shop, "box": area, "one": one, "group": group})
	n.add_to_group("stock")
	n.visibility_range_end = 60.0
	game.world.add_child(n)
	n.global_transform = place
	n.reset_physics_interpolation()
	game.city.stock.rows.append(n)
	game.city.stock.near[n] = true
	for i in many:
		throw(n, i, way * speed * randf_range(0.3, 0.9) + Vector3(randf_range(-1.4, 1.4), randf_range(0.8, 2.6), randf_range(-1.4, 1.4)))
	return n

## Everything stands in its place again.
func morning() -> void:
	flying.clear()
	for n: Variant in moved:
		if is_instance_valid(n) and n.get_meta("stock").has("home"):
			var s: Dictionary = n.get_meta("stock")
			s["places"] = s["home"]
			s.erase("home")
			var one := box_of(s)
			var all: AABB = (s["places"][0] as Transform3D) * one
			for at: Transform3D in s["places"]:
				all = all.merge(at * one)
			s["box"] = all
			n.custom_aabb = AABB()
			for i in s["places"].size():
				if not i in (n.get_meta("gone", []) as Array):
					n.multimesh.set_instance_transform(i, s["places"][i])
	moved.clear()
