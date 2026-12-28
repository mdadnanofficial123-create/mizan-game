extends Node
## Goods on shelves, stalls, tables and by the road. They are drawn many at a time (Interiors.set_out). As soon as something touches
## one, it becomes a thing with weight of its own: it falls, rolls, is dented, or breaks by what it is made of. It can be picked up,
## eaten, thrown and put into the bag (lift.gd). At night, or when nobody is near for a while, everything stands in its place again.

const Kit := preload("res://scripts/world/kit.gd")
const Things := preload("res://scripts/world/things.gd")
const Loose := preload("res://scripts/world/loose.gd")
const Interiors := preload("res://scripts/world/interiors.gd")
const Rooms := preload("res://scripts/world/rooms.gd")
const Tumble := preload("res://scripts/systems/tumble.gd")
const NEAR := 14.0
const STALL := 10  # Small goods of one stall that get a body of their own. All others only fall. (User, 28 December 2026.)
const MOST := 90  # Goods out of their places at one time. What fell stays where it lies; only beyond this do some go that nobody sees.
const BAG := 0.5  # Metres. What is longer does not go into a bag.
const SOFT := {"steel": 0.55, "plastic": 0.35, "card": 0.9, "fruit": 0.35, "bread": 0.8, "meat": 0.3, "leather": 0.4}  # How deep a blow goes in.
const BURSTS := {"eggs": 2.4, "watermelon": 5.0, "melon": 5.5, "pumpkin": 6.0, "tomato": 8.5, "figs": 8.0}  # Metres a second that it does not survive.
const HARD := {"crate": 9.5, "plank": 13.0, "honey_crate": 6.0, "radio": 7.5, "toy_car": 14.0}

var game: Node3D
var rows: Array = []  # Those close by.
var all: Array = []
var near := {}  # The same, to look one up quickly.
var at_ := 0  # How far the search through all of them has come.
var turn := 0
var out := []  # [node, which, body, since when]
var broken := []  # Loose things of the street that lie in pieces until the morning.
var spills: Array = []
var time := 0.0
var look := 0.0
var bent_at := 0.0  # When something was dented last: one blow at a time.
var made_ := 0  # Bodies made in this step.
static var _data := {}  # Mesh: its surfaces. Reading them back from the graphics card is slow.
var told := {}  # Shop: the day on which its keeper saw it.
var before := Vector3.ZERO  # How the player moved before this step.

func start() -> void:
	_outside()

func _physics_process(delta: float) -> void:
	if not GameState.explore:
		return
	time += delta
	made_ = 0
	look -= delta
	var p: CharacterBody3D = game.player
	if look < 0.0:
		look = 0.3
		_tidy()
	_search(p.global_position)
	if rows.is_empty():
		before = p.velocity
		return
	if p.is_inside_tree() and not p.frozen:
		var ran := Vector2(before.x, before.z).length()
		if ran > 2.6:
			for i in p.get_slide_collision_count():  # Whoever runs into a shelf shakes it.
				var hit := p.get_slide_collision(i)
				var into := -hit.get_normal().dot(before)
				if into > 2.6 and absf(hit.get_normal().y) < 0.5 and not hit.get_collider() is RigidBody3D:
					jolt(hit.get_position() + Vector3(0, 0.55, 0), 0.62, hit.get_normal() * into * 0.32, 5, true)
					break
		if ran > 0.4:  # What stands on the ground is in the way of the feet.
			jolt(p.global_position + Vector3(before.x, 0, before.z) * 0.12 + Vector3(0, 0.12, 0), 0.42, Vector3.ZERO, 3, true)
	before = p.velocity
	var moves: CharacterBody3D = game.rides.under_way()
	if moves and absf(moves.speed) > 1.5:
		_driven(moves)
	turn = (turn + 1) % 3
	var flying: Array = game.city.footing.moving
	for i in range(turn, flying.size(), 3):  # Whatever flies takes along what it meets. Each is asked 20 times a second, and looks that much farther ahead.
		var b: Variant = flying[i]
		if is_instance_valid(b) and not b.sleeping and not b.freeze and b.linear_velocity.length_squared() > 4.0 and b.global_position.distance_squared_to(p.global_position) < 120.0:
			var size: float = b.get("tall") if b.get("tall") != null else 0.3
			jolt(b.global_position + b.linear_velocity * delta * 3.0, size * 0.55 + minf(b.linear_velocity.length() * delta, 0.2), Vector3.ZERO, 3)
	for n: Node in get_tree().get_nodes_in_group("limp"):  # And so does a body that falls.
		if not n.frozen and n.speed() > 1.2:
			for bone: String in ["chest", "hips"]:
				if n.bodies.has(bone):
					jolt(n.bodies[bone].global_position, 0.38, n.bodies[bone].linear_velocity * 0.4, 4)

## A few hundred each time, so that no single picture has to wait for it.
func _search(here: Vector3) -> void:
	if at_ >= all.size():
		at_ = 0
		all = get_tree().get_nodes_in_group("stock")
		rows = rows.filter(func(n: Variant) -> bool: return is_instance_valid(n))
		near.clear()
		for n: Node3D in rows:
			near[n] = true
	var last := mini(at_ + 260, all.size())
	for i in range(at_, last):
		var n: Variant = all[i]
		if is_instance_valid(n):
			var close: bool = n.is_inside_tree() and n.global_position.distance_squared_to(here) < NEAR * NEAR and n.is_visible_in_tree()
			if close != near.has(n):
				if close:
					rows.append(n)
					near[n] = true
				else:
					rows.erase(n)
					near.erase(n)
	at_ = last

## Everything within `reach` of a place comes loose and gets this push. Returns how many.
func jolt(at: Vector3, reach: float, push: Vector3, most := 8, by_player := false) -> int:
	var many := 0
	var shop := ""
	for n: Variant in rows:
		if not is_instance_valid(n) or many >= most or not n.is_visible_in_tree():  # The goods of a stall that is broken are no longer there.
			continue
		var s: Dictionary = n.get_meta("stock")
		var here: Vector3 = n.global_transform.affine_inverse() * at
		var box: AABB = Tumble.box_of(s)
		if not s["box"].grow(reach).has_point(here):
			continue
		for i in s["places"].size():
			if many >= most:
				break
			if _gone(n, i):
				continue
			var where: Transform3D = s["places"][i]
			var middle := where * box.get_center()
			var half := box.size * where.basis.get_scale() * 0.5
			if (here - here.clamp(middle - half, middle + half)).length() < reach and (not by_player or _open(_chest(), n.global_transform * middle)):
				many += 1
				shop = s["shop"]
				if not _worth(s["id"], n.global_transform * middle):
					game.city.tumble.throw(n, i, push * randf_range(0.6, 1.2) + Vector3(randf_range(-0.3, 0.3), push.length() * 0.15 + 0.2, randf_range(-0.3, 0.3)))
					continue
				for b: RigidBody3D in wake(n, i):
					b.linear_velocity = push * randf_range(0.6, 1.2) + Vector3(randf_range(-0.2, 0.2), push.length() * 0.12, randf_range(-0.2, 0.2))
					b.angular_velocity = Vector3(randf_range(-2, 2), randf_range(-1, 1), randf_range(-2, 2)) * minf(push.length(), 2.0)
	if many > 0 and by_player and push != Vector3.ZERO:
		_seen(shop)
	return many

## A body of its own, or does it only tumble? What breaks or is heavy gets one, of the small things only a few beside the
## player: they are all alike, and nobody picks up all of them. (User, 28 December 2026.)
func _worth(id: String, at: Vector3) -> bool:
	var busy: int = game.city.footing.awake + made_
	if Things.has(id) and (Things.kilos(id) > 2.0 or Things.brittle(id) > 0.25 or HARD.has(id) or BURSTS.has(id) and Things.groups(id).is_empty()):
		return busy < game.city.footing.BITS
	return busy < game.city.footing.GOODS and made_ < 3 and at.distance_squared_to(game.player.global_position) < 36.0 and _of_stall(at) < STALL

## So many goods of the stall round this place have a body already.
func _of_stall(at: Vector3) -> int:
	var many := 0
	for o: Array in out:
		if is_instance_valid(o[0]) and is_instance_valid(o[2]) and o[0].global_position.distance_squared_to(at) < 6.25:
			many += 1
	return many

## The bumper and the wheels send off what lies on the road.
func _driven(c: CharacterBody3D) -> void:
	var v: Vector3 = c.basis.z * c.speed
	var back: Transform3D = c.global_transform.affine_inverse()
	var half := Vector2(float(c.spec["wide"]) * 0.55, float(c.spec["half"]) + 0.2)
	for n: Variant in game.city.tumble.moved:
		if not is_instance_valid(n) or not n.is_visible_in_tree() or n.global_position.distance_squared_to(c.global_position) > 400.0:
			continue
		var s: Dictionary = n.get_meta("stock")
		var to_car: Transform3D = back * n.global_transform
		if not (to_car * (s["box"] as AABB)).intersects(AABB(Vector3(-half.x, -0.3, -half.y), Vector3(half.x * 2.0, 1.2, half.y * 2.0))):
			continue
		var kicked := 0
		for i in s["places"].size():
			var at: Vector3 = to_car * (s["places"][i] as Transform3D).origin
			if absf(at.x) < half.x and absf(at.z) < half.y and at.y < 0.7 and at.z * signf(c.speed) > half.y * 0.4 and not _gone(n, i):
				var side: Vector3 = c.basis.x * signf(at.x) * randf_range(0.4, 1.6)
				game.city.tumble.throw(n, i, v * randf_range(0.5, 1.0) + side + Vector3(0, randf_range(0.3, 1.4), 0))
				kicked += 1
				if kicked > 7:
					break

func _chest() -> Vector3:
	return (game.player as Node3D).global_position + Vector3(0, 1.3, 0)

## Whether nothing of the house is between: no wall, no closed door, no pane. Furniture and loose things do not count.
func _open(from: Vector3, to: Vector3) -> bool:
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var past: Array[RID] = [game.player.get_rid()]
	for turn in 8:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1, past))
		if hit.is_empty():
			return true
		if not _furniture(hit["collider"]):
			return (hit["position"] as Vector3).distance_to(to) < 0.04  # It hangs on this wall.
		past.append(hit["rid"])
	return true

func _furniture(c: Node) -> bool:
	if c is RigidBody3D or c is CharacterBody3D:
		return true
	var up := c
	while up != null and up != game.world:
		if up.has_meta("frail"):
			return false
		if up.has_meta("inside"):
			return true
		up = up.get_parent()
	return false

func _gone(n: Node3D, i: int) -> bool:
	return i in (n.get_meta("gone", []) as Array)

## One of the many becomes a body, or several: three apples do not hold together.
func wake(n: MultiMeshInstance3D, i: int, together := false) -> Array:
	var s: Dictionary = n.get_meta("stock")
	var id: String = s["id"]
	var place: Transform3D = n.global_transform * (s["places"][i] as Transform3D)
	var tone: Color = s["tones"][i] if s["tones"].size() > 0 else Color.WHITE
	n.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), (s["places"][i] as Transform3D).origin))
	if not n.has_meta("gone"):
		n.set_meta("gone", [])
	n.get_meta("gone").append(i)
	var made := []
	var sets: Array = [s["group"]] if s.has("group") else [] if together else Things.groups(id) if Things.has(id) else []
	for g: Dictionary in sets if sets.size() > 0 else [{}]:
		var b := Loose.good(game.world, id, place, tone, g)
		b.set_meta("good", id)
		b.set_meta("shop", s["shop"])
		b.set_meta("whole", g.is_empty())
		game.city.heft.listen(b)
		made.append(b)
		made_ += 1
		out.append([n, i, b, time])
	return made

func _put_back(n: Variant, i: int) -> void:
	if is_instance_valid(n):
		n.multimesh.set_instance_transform(i, n.get_meta("stock")["places"][i])
		n.get_meta("gone").erase(i)
	for o: Array in out:
		if is_same(o[0], n) and o[1] == i and is_instance_valid(o[2]):
			_drop(o[2])

func _drop(b: RigidBody3D) -> void:
	game.world.loose.erase(b)
	b.queue_free()

func _tidy() -> void:
	var held: RigidBody3D = game.city.lift.held
	for o: Array in out.duplicate():
		if not o in out or is_instance_valid(o[2]) and o[2] == held:
			continue
		if not is_instance_valid(o[0]):  # The shop itself went with its tile.
			if is_instance_valid(o[2]):
				_drop(o[2])
			out.erase(o)
	var bodies := out.filter(func(o: Array) -> bool: return is_instance_valid(o[2]) and o[2] != held and not o[2].is_queued_for_deletion()).map(func(o: Array) -> RigidBody3D: return o[2])
	for b: RigidBody3D in game.city.footing.spare(bodies, MOST):
		_drop(b)

func morning() -> void:
	for o: Array in out.duplicate():
		if is_instance_valid(o[2]) and o[2] == game.city.lift.held:
			continue
		_put_back(o[0], o[1])
	game.city.tumble.morning()
	out = out.filter(func(o: Array) -> bool: return is_instance_valid(o[2]) and o[2] == game.city.lift.held)
	for s: Variant in spills:
		if is_instance_valid(s):
			s.queue_free()
	spills.clear()
	for q: Array in broken:
		var b: RigidBody3D = q[0]
		if is_instance_valid(b):
			b.visible = true
			b.freeze = false
			b.collision_layer = q[1]
			b.reset()
			game.world.loose.append(b)
	broken.clear()

func _seen(shop: String) -> void:
	if shop == "" or told.get(shop, -1) == GameState.day:
		return
	told[shop] = GameState.day
	GameState.change_trust(owner_of(shop), -3.0)
	game.hud.comment("Something falls over. The family turns round." if _home(shop) else "Things come down from the shelf. The keeper looks up.", 3.0)

## Goods in the home of others carry "home:" and the name of that home, those of a shop its name. Whose trust it is.
func owner_of(shop: String) -> String:
	if _home(shop):
		var host: Node3D = game.city.homes.host(shop.trim_prefix("home:"))
		return game.actions.id_of(host) if host else shop
	return "shop_" + shop

func _home(shop: String) -> bool:
	return shop.begins_with("home:")

# --- Blows -------------------------------------------------------------------

## A fist, a foot or whatever is in the hand goes through the air in front of the player.
func swung(clip: String, longer: float) -> void:
	var p: CharacterBody3D = game.player
	var ahead: Vector3 = p.model.global_basis.z.normalized()
	var high := 0.75 if clip == "front_kick" else 1.25
	var at: Vector3 = p.global_position + Vector3(0, high * p.tall / 1.75, 0) + ahead * (0.7 + longer * 0.6)
	var weapon := longer > 0.0
	jolt(at, 0.36 + longer * 0.25, ahead * (3.4 if weapon else 2.6), 5, true)
	var landed := false
	for b: Variant in game.world.loose.duplicate():
		if not is_instance_valid(b) or b.freeze:
			continue
		var to: Vector3 = b.global_position - p.global_position
		var flat := Vector3(to.x, 0, to.z)
		var top: float = to.y + b.tall * 0.5
		if flat.length() > 1.15 + longer + b.tall * 0.3 or flat.normalized().dot(ahead) < 0.6 or top < (0.1 if clip == "front_kick" or weapon else 0.5) or to.y - b.tall * 0.5 > 1.8:
			continue
		var blow := (34.0 if weapon else 24.0) * clampf(game.city.physique.force(), 0.7, 1.4)
		var v := minf(blow / (b.mass + 1.5), 8.0)
		var where: Vector3 = b.global_position - flat.normalized() * b.tall * 0.4 + Vector3(0, clampf(high - to.y, -b.tall * 0.4, b.tall * 0.4), 0)
		b.sleeping = false
		b.apply_impulse(ahead * v * b.mass + Vector3(0, v * b.mass * 0.15, 0), where - b.global_position)
		var m: Dictionary = game.city.heft.Ground.material(b.of)
		game.sound.play(m["sound"], where, 0.0, m["pitch"])
		landed = true
		knocked(b, 9.0 if weapon else 6.0, where, ahead)
	if landed:
		game.city.body.shake(0.12)

## A loose thing met something: `change` is how many metres a second it lost, `way` where the blow goes.
func knocked(b: RigidBody3D, change: float, at: Vector3, way: Vector3) -> void:
	if change < 2.2 or b == game.city.lift.held or b.has_meta("smashed"):
		return
	var id: String = b.get_meta("good", b.get_meta("thing", ""))
	if id == "" or not Things.has(id):
		return
	var names: Array = b.get_meta("names", [])
	var last := INF
	if id != "eggs" or not "tray" in names or names.is_empty():
		last = float(BURSTS.get(id, INF))
	last = minf(last, float(HARD.get(id, INF)))
	if Things.brittle(id, names) > 0.25:
		last = minf(last, 3.3)
	if change > last * (1.0 if b.mass > 0.15 else 1.25):
		smash(b, at, way, change)
	elif change > 2.8:
		dent(b, at, way, change)

## In pieces: each part by its material, see breakage.gd.
func smash(b: RigidBody3D, at: Vector3, way: Vector3, speed: float) -> void:
	b.set_meta("smashed", true)
	var id: String = b.get_meta("good", b.get_meta("thing", ""))
	var names: Array = b.get_meta("names", [])
	var look_: Node3D = b.get_children().filter(func(c: Node) -> bool: return c is MeshInstance3D)[0]
	var size: float = look_.scale.x
	var made := Things.build(id, b.get_meta("own", Color.WHITE), size)
	for part: Node in made.get_children():
		if not names.is_empty() and not String(part.name) in names:
			part.free()
	game.city.breakage.add_child(made)
	made.global_transform = Transform3D(look_.global_basis.orthonormalized(), look_.global_position)
	var of := "glass" if Things.brittle(id, names) > 0.25 else Things.of(id)
	game.sound.play({"glass": "bottle", "wood": "chop"}.get(of, "splash" if of == "liquid" else "thud"), at, 3.0, randf_range(0.9, 1.2))
	for part: Node in made.get_children():
		part.set_meta("split", true)
	game.city.breakage._come_apart(made, at, way, minf(speed, 7.0) * 0.5, {"pieces": []})
	if b.has_meta("good"):
		_drop(b)
	else:
		game.world.loose.erase(b)
		broken.append([b, b.collision_layer])
		b.visible = false
		b.freeze = true
		b.collision_layer = 0
		b.remove_meta("smashed")

## The sheet gives way where it was hit: the corners round that place go in, and the solid with them.
func dent(b: RigidBody3D, at: Vector3, way: Vector3, change: float) -> void:
	if int(b.get_meta("dents", 0)) > 7:
		return
	var seen: MeshInstance3D = null
	for c: Node in b.get_children():
		if c is MeshInstance3D:
			seen = c
	if seen == null or seen.mesh == null or time - bent_at < 0.12 or b.global_position.distance_squared_to(game.player.global_position) > 144.0:
		return
	var box := seen.mesh.get_aabb()
	var back := seen.global_transform.affine_inverse()
	var spot := (back * at).clamp(box.position, box.end)
	var dir := (back.basis * way).normalized()
	var wide := box.size.length() * 0.38
	var least: float = box.size[box.size.min_axis_index()]
	var deep := clampf((change - 2.0) * 0.11, 0.08, 0.5) * minf(box.size.length() * 0.5, least * 1.2)
	var soft: float = SOFT.get(b.of, 0.0)  # Print and paint bend with what they are on.
	if soft == 0.0 or b.has_meta("bending"):
		return
	var layers := []
	var stuff := []
	var corners := 0
	var known: Array = b.get_meta("layers") if b.has_meta("layers") else _data.get(seen.mesh, [])
	if known.is_empty():
		for i in seen.mesh.get_surface_count():
			known.append(seen.mesh.surface_get_arrays(i))
		_data[seen.mesh] = known
	for i in known.size():
		layers.append((known[i] as Array).duplicate())
		stuff.append(seen.mesh.surface_get_material(i))
		corners += (layers[i][Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	if corners > 9000:
		return
	b.set_meta("bending", true)
	bent_at = time
	WorkerThreadPool.add_task(_bend.bind(b, layers, stuff, spot, dir, wide, deep * soft))
	b.set_meta("dents", int(b.get_meta("dents", 0)) + 1)
	var cs: CollisionShape3D = b.get_child(0)
	if cs.shape is ConvexPolygonShape3D:  # The same corners go in, so that it lies on its dent.
		var points: PackedVector3Array = cs.shape.points
		var to_seen := seen.transform.affine_inverse()
		for k in points.size():
			var q := to_seen * points[k]
			var off := q - spot
			off -= dir * off.dot(dir) * 0.45
			var u := off.length() / wide
			if u < 1.0:
				points[k] = seen.transform * (q + dir * deep * 0.5 * (1.0 - u * u) * (1.0 - u * u))
		var shape := ConvexPolygonShape3D.new()
		shape.points = points
		cs.shape = shape

## On a second thread.
func _bend(b: Variant, layers: Array, stuff: Array, spot: Vector3, dir: Vector3, wide: float, deep: float) -> void:
	for i in layers.size():
		var data := _finer(layers[i], spot, wide)
		var v: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
		var wave := 6.5 / wide
		for k in v.size():
			var off := v[k] - spot
			off -= dir * off.dot(dir) * 0.45  # The far side hardly feels it.
			var u := off.length() / wide
			if u < 1.0:
				var fold := 0.94 + 0.12 * sin(off.x * wave + spot.y * 90.0) * sin(off.y * wave * 0.8 + off.z * wave + spot.x * 70.0)
				v[k] += dir * deep * (1.0 - u * u) * (1.0 - u * u) * fold
				normals[k] = (normals[k] - off.normalized() * deep / wide * 4.6 * u * (1.0 - u * u)).normalized()
		data[Mesh.ARRAY_VERTEX] = v
		data[Mesh.ARRAY_NORMAL] = normals
		layers[i] = data
	_bent.call_deferred(b, layers, stuff)

func _bent(b: Variant, layers: Array, stuff: Array) -> void:
	if not is_instance_valid(b):
		return
	b.remove_meta("bending")
	var fresh := ArrayMesh.new()
	for i in layers.size():
		fresh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, layers[i])
		fresh.surface_set_material(i, stuff[i])
	for c: Node in b.get_children():
		if c is MeshInstance3D:
			c.mesh = fresh
	b.set_meta("layers", layers)

## A flat side has corners only at its rim. Round the blow it gets more of them, so that it can bend: every long edge near the
## place is halved, for both triangles that share it, so no gap opens.
func _finer(data: Array, spot: Vector3, wide: float) -> Array:
	var v := (data[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()  # What comes in belongs to all things of this kind.
	var n := (data[Mesh.ARRAY_NORMAL] as PackedVector3Array).duplicate()
	var c := (data[Mesh.ARRAY_COLOR] as PackedColorArray).duplicate() if data[Mesh.ARRAY_COLOR] != null else PackedColorArray()
	var index: PackedInt32Array = data[Mesh.ARRAY_INDEX] if data[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
	if c.size() != v.size():
		c.resize(v.size())
		c.fill(Color.WHITE)
	var longest := wide * 0.15
	for turn in 5:
		if index.size() > 40000:
			break
		var next := PackedInt32Array()
		var halves := {}
		var half := func(a: int, b: int) -> int:
			var from := v[a]
			var along := v[b] - from
			if along.length_squared() < longest * longest or (from + along * clampf((spot - from).dot(along) / along.length_squared(), 0.0, 1.0)).distance_squared_to(spot) > wide * wide * 1.7:
				return -1
			var key := Vector2i(mini(a, b), maxi(a, b))
			if not halves.has(key):
				halves[key] = v.size()
				v.append(from + along * 0.5)
				n.append((n[a] + n[b]).normalized())
				c.append(Color(c[a].lerp(c[b], 0.5), c[a].a))
			return halves[key]
		for t in range(0, index.size(), 3):
			var q := [index[t], index[t + 1], index[t + 2]]
			var m := [half.call(q[0], q[1]), half.call(q[1], q[2]), half.call(q[2], q[0])]
			var cut: int = m.filter(func(k: int) -> bool: return k >= 0).size()
			if cut == 0:
				next.append_array(PackedInt32Array(q))
			elif cut == 3:
				next.append_array(PackedInt32Array([q[0], m[0], m[2], m[0], q[1], m[1], m[2], m[1], q[2], m[0], m[1], m[2]]))
			else:
				var first := 0  # Turned so that the first edge is cut and, with two, the second as well.
				while m[first] < 0 or cut == 2 and m[(first + 1) % 3] < 0:
					first += 1
				var a: int = q[first]
				var b: int = q[(first + 1) % 3]
				var d: int = q[(first + 2) % 3]
				var ab: int = m[first]
				if cut == 1:
					next.append_array(PackedInt32Array([a, ab, d, ab, b, d]))
				else:
					var bd: int = m[(first + 1) % 3]
					next.append_array(PackedInt32Array([a, ab, bd, a, bd, d, ab, b, bd]))
		index = next
		if halves.is_empty():
			break
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = v
	out[Mesh.ARRAY_NORMAL] = n
	out[Mesh.ARRAY_COLOR] = c
	out[Mesh.ARRAY_INDEX] = index
	return out

# --- In the hand -------------------------------------------------------------

## The nearest thing on a shelf that the hands reach: [node, which], or nothing.
func reachable() -> Array:
	var p: CharacterBody3D = game.player
	var ahead: Vector3 = p.model.global_basis.z.normalized()
	var from: Vector3 = p.global_position + Vector3(0, 1.0, 0)
	var best := []
	var score := 1.15
	for n: Variant in rows:
		if not is_instance_valid(n) or n.global_position.distance_to(from) > 4.0:
			continue
		var s: Dictionary = n.get_meta("stock")
		if not (s["box"] as AABB).grow(1.15).has_point(n.global_transform.affine_inverse() * from):
			continue
		var mid: Vector3 = Tumble.box_of(s).get_center()
		for i in s["places"].size():
			if _gone(n, i):
				continue
			var to: Vector3 = n.global_transform * ((s["places"][i] as Transform3D) * mid) - from
			var flat := Vector2(to.x, to.z).length()
			if flat > 1.1 or to.y > 1.1 or flat > 0.3 and Vector3(to.x, 0, to.z).normalized().dot(ahead) < 0.55:
				continue
			var far := flat + absf(to.y) * 0.35
			if far < score:
				score = far
				best = [n, i]
	if best.size() > 0:  # Not through a window or a wall. The shelf that it stands on may be in between.
		var to: Vector3 = best[0].global_transform * ((best[0].get_meta("stock")["places"][best[1]] as Transform3D) * Tumble.box_of(best[0].get_meta("stock")).get_center())
		var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from + Vector3(0, 0.3, 0), to, 1, [p.get_rid()]))
		if not hit.is_empty() and (hit["position"] as Vector3).distance_to(to) > 0.5:
			return []
		if not _open(from + Vector3(0, 0.3, 0), to) or _busy(best[0].get_meta("stock")["shop"], to - from):
			return []
	return best

## In a home there is much that can be used beside what lies about. The stove or the desk is offered first, unless one turns to the thing.
func _busy(shop: String, to: Vector3) -> bool:
	if game.city.books.case_:  # Before a bookcase one reads.
		return true
	var p: CharacterBody3D = game.player
	if shop != "" and not _home(shop) or not game.world.is_indoors(p.global_position):
		return false
	var ahead: Vector3 = p.model.global_basis.z.normalized()
	var straight := Vector3(to.x, 0, to.z).normalized().dot(ahead)
	for spot: Node3D in get_tree().get_nodes_in_group("interactable"):
		if spot == game.city.lift.spot:
			continue
		var way := spot.global_position - p.global_position
		way.y = 0.0
		if way.length() < float(spot.get("radius")) and (way.length() < 0.45 or way.normalized().dot(ahead) > straight) and str(spot.call("prompt")) != "":
			return true
	return false

func item(b: RigidBody3D) -> Dictionary:
	return game.city.bag.items.get(b.get_meta("good", b.get_meta("item", "")), {})

func edible(b: RigidBody3D) -> bool:
	var d := item(b)
	return b.get_meta("whole", true) and not d.is_empty() and d["kind"] == "food" and not d.get("raw", false)

## A bag takes what is not too long and not too heavy.
func fits(b: RigidBody3D) -> bool:
	var d := item(b)
	if d.is_empty() or not b.get_meta("whole", true):
		return false
	var box := AABB()
	for c: Node in b.get_children():
		if c is MeshInstance3D:
			box = c.mesh.get_aabb()
	return box.size[box.size.max_axis_index()] <= BAG and game.city.bag.weight() + float(d["weight"]) <= game.city.bag.most()

func words(b: RigidBody3D) -> String:
	var d := item(b)
	var paid := "" if b.get_meta("shop", "") == "" else ("not yours" if _home(b.get_meta("shop")) else "not paid for")
	var book: bool = game.city.books.is_book(b)
	var first := "Read it" if book else "Throw it" if not edible(b) else ("Drink it" if float(d.get("water", 0)) > float(d.get("food", 0)) else "Eat it")
	var more := []
	if edible(b) or book:
		more.append("%s throws" % game.city.lift.Controls.named("throw"))
	if fits(b):
		more.append("%s puts it in your bag" % game.city.lift.Controls.named("bag"))
	if paid != "":
		more.append(paid)
	return first + (" (%s)" % ", ".join(more) if more.size() > 0 else "")

func eat(b: RigidBody3D) -> void:
	var id: String = b.get_meta("good")
	taken(b, "Ate %s without paying")
	_drop(b)
	await game.city.meals.have(id, game.city.bag.items[id])
	game.city.needs.eat(game.city.bag.items[id], id)
	game.hud.comment("%s. Alhamdulillah." % game.city.bag.name_of(id), 2.0)

## It leaves its shop, and nobody was asked.
func taken(b: RigidBody3D, text: String) -> void:
	var shop: String = b.get_meta("shop", "")
	if shop == "":
		return
	var id: String = b.get_meta("good")
	var whose := owner_of(shop)
	if _home(shop):
		text = text.replace("from a shop", "from the %s home" % game.world.homes[shop.trim_prefix("home:")]["family"]).replace("without paying", "without asking")
	GameState.deed("people", "shoplift", text % game.city.bag.name_of(id).to_lower(), -5.0, {"choice": id, "barakah": -4.0, "harmed": whose, "who": [whose]})
	GameState.change_trust(whose, -8.0)
	game.city.theft.report("theft", 0.0)

# --- Things by the road ------------------------------------------------------

func _outside() -> void:
	var table: Dictionary = Rooms.shelves
	var luck := RandomNumberGenerator.new()
	luck.seed = 41
	for id: String in table["outside"]:
		if not game.world.venues.has(id):
			continue
		var v: Dictionary = game.world.venues[id]
		var away: Vector3 = ((v["door"] - v["at"]) * Vector3(1, 0, 1)).normalized()
		var along: Vector3 = away.cross(Vector3.UP)
		var side := 1.35
		for good: String in table["outside"][id]:
			for turn: float in [1.0, -1.0]:
				_stand(good, v["door"] + along * side * turn - away * luck.randf_range(0.5, 0.75), atan2(away.x, away.z) + luck.randf_range(-0.4, 0.4), id)
			side += 0.62
	for s: Dictionary in game.world.seats:
		if s.get("high", 0.0) == 0.45 and luck.randf() < 0.34 and not game.world.is_indoors(s["pos"]):
			var aside: Vector3 = Vector3(1.0 if luck.randf() < 0.5 else -1.0, 0, 0.1).rotated(Vector3.UP, s["yaw"])
			_stand(table["benches"][luck.randi() % table["benches"].size()], s["pos"] + aside * 1.25, luck.randf() * TAU, "")
	for f: Dictionary in game.world.frails:
		if not f.is_empty() and f["kind"] in ["bin", "lamp"] and luck.randf() < (0.9 if f["kind"] == "bin" else 0.16):
			for k in luck.randi_range(1, 2):
				var at: Vector3 = f["node"].global_position + Vector3(0.62, 0, 0).rotated(Vector3.UP, luck.randf() * TAU)
				_stand(table["bins"][luck.randi() % table["bins"].size()], at, luck.randf() * TAU, "")

## On the ground there, if there is room for it.
func _stand(id: String, at: Vector3, yaw: float, shop: String) -> void:
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 1.6, 0), at - Vector3(0, 0.6, 0)))
	if hit.is_empty() or hit["position"].y > 0.5 or hit["normal"].y < 0.98 or not game.world.water_at(hit["position"]).is_empty():
		return
	var box: AABB = Interiors.shelf_mesh(id)[1]
	var room := PhysicsShapeQueryParameters3D.new()
	room.shape = BoxShape3D.new()
	room.shape.size = box.size + Vector3(0.06, 0, 0.06)
	room.transform = Transform3D(Basis(Vector3.UP, yaw), hit["position"] + Vector3(0, box.size.y * 0.5 + 0.04, 0))
	if not space.intersect_shape(room, 1).is_empty():
		return
	Kit.shop = shop
	var turn := Basis(Vector3.UP, yaw)
	if box.size.y > 0.9 and box.size.y > box.size.x * 2.0:  # A broom does not stand by itself: it leans on the wall, or it is not there.
		var back := turn * Vector3(0, 0, -1)
		var high: Vector3 = hit["position"] + Vector3(0, box.size.y * 0.93, 0)
		var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(high, high + back * 1.2))
		if wall.is_empty():
			return
		var off := maxf(high.distance_to(wall["position"]) - 0.03, 0.0)
		if off > box.size.y * 0.5:
			return
		turn = Basis(turn.x.normalized(), -asin(off / box.size.y)) * turn
	Interiors.single(game.world, id, Transform3D(turn, hit["position"]), 45.0)
	Kit.shop = ""

func _exit_tree() -> void:
	Kit.shop = ""
