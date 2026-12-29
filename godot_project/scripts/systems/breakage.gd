extends Node
## Lamps, poles, signs, traffic lights, fences and glass give way to a vehicle that is fast and heavy enough. A slow touch is stopped,
## a harder knock leaves them leaning, and a hard one tears them off. The wreckage is real bodies. What is broken is not saved:
## it is mended while nobody looks, or by the next morning. The city lists what can break in `world.frails`.

const Kit := preload("res://scripts/world/kit.gd")
const Ground := preload("res://scripts/world/ground.gd")
const Shards := preload("res://scripts/world/shards.gd")
const Things := preload("res://scripts/world/things.gd")
const Drape := preload("res://scripts/world/drape.gd")
## of: its material in data/materials.json. hold: the energy it takes to break it, in joules. mass: of all its pieces. how: "whole" falls in one piece, "halves" tears
## apart where it was hit, "splinters" is every beam for itself, "parts" comes apart where it was put together, each part as its material does, "shatters" is glass. sound: name, loudness, pitch.
const KINDS := {
	"lamp": {"of": "steel", "hold": 45000.0, "mass": 110.0, "how": "whole", "stump": 0.1, "sound": [["crash", 2.0, 0.8], ["tool", 4.0, 0.55]]},
	"signal": {"of": "steel", "hold": 28000.0, "mass": 70.0, "how": "whole", "stump": 0.06, "sound": [["crash", 0.0, 1.0], ["tool", 4.0, 0.7]]},
	"post": {"of": "steel", "hold": 36000.0, "mass": 80.0, "how": "whole", "stump": 0.07, "sound": [["crash", 0.0, 0.9], ["tool", 4.0, 0.6]]},
	"sign": {"of": "steel", "hold": 9000.0, "mass": 22.0, "how": "whole", "stump": 0.04, "sound": [["tool", 5.0, 0.8], ["hit", 0.0, 1.2]]},
	"wire": {"of": "steel", "hold": 26000.0, "mass": 60.0, "how": "halves", "sound": [["crash", 0.0, 1.2], ["tool", 3.0, 0.9]]},
	"rail": {"of": "steel", "hold": 32000.0, "mass": 55.0, "how": "halves", "sound": [["crash", 1.0, 1.0], ["tool", 4.0, 0.7]]},
	"wood": {"of": "wood", "hold": 6000.0, "mass": 40.0, "how": "splinters", "sound": [["chop", 5.0, 0.7], ["thud", 3.0, 1.1]]},
	"board": {"of": "wood", "hold": 1500.0, "mass": 12.0, "how": "halves", "sound": [["chop", 4.0, 0.9], ["thud", 2.0, 1.2]]},
	"pane": {"of": "glass", "hold": 35.0, "mass": 6.0, "how": "shatters", "sound": [["bottle", 9.0, 1.3], ["tool", 2.0, 1.7]]},
	"bench": {"of": "wood", "hold": 7000.0, "mass": 45.0, "how": "cracks", "sound": [["chop", 6.0, 0.75], ["tool", 3.0, 0.7]]},
	"bin": {"of": "steel", "hollow": true, "hold": 3000.0, "mass": 16.0, "how": "cracks", "sound": [["tool", 6.0, 0.65], ["crash", -4.0, 1.4]]},
	"stall": {"of": "wood", "hold": 5000.0, "mass": 180.0, "how": "parts", "sound": [["chop", 6.0, 0.7], ["thud", 4.0, 0.9]]},
	"arm": {"of": "wood", "hold": 3000.0, "mass": 25.0, "how": "halves", "sound": [["chop", 4.0, 0.8], ["tool", 0.0, 1.0]]},
}
## Kilos on the road, with whoever sits inside.
const WEIGHT := {"car": 1300.0, "sport": 1350.0, "pickup": 1800.0, "van": 1900.0, "truck": 5500.0, "bus": 9000.0, "tuktuk": 450.0, "quad": 350.0, "motorbike": 270.0, "scooter": 190.0}
const SLOW := 2.5  # Metres a second. Below this nothing gives way.
const FRAIL := 1 << 19  # An extra layer of everything that can break, so that looking for it costs next to nothing.
const PIECES := 1 << 5  # Wreckage lies on the ground and is thrown about by vehicles, but never holds one up.
const EDGE := 1 << 20  # A broken shop window: things fly through, but the player does not climb through.
const BITS := 45  # Small broken bits at one time: nobody can use them, so they may go, out of sight first.
const MOST := 120  # Larger broken parts. They stay where they landed; only beyond this do some go that nobody sees.
const CLOTHS := 24  # Pieces of torn cloth. They lie as plain folds and cost next to nothing.
const LARGE := 0.35  # Metres, the longest side of a part that has to stay.
const MEND := 180.0  # Seconds until something is mended, when nobody is near.
const FAR := 130.0

signal broke(i: int)  # Number of the thing in world.frails.

var game: Node3D
var hurt := {}  # Thing: {broken, taken (energy), at (time), pieces, stand (what is shown while it leans)}
var pieces: Array[RigidBody3D] = []
var time := 0.0
var look := 0.0
var beat := 0.0
var heaps := preload("res://scripts/systems/heaps.gd").new()  # What lies still leaves the physics.
var probe := BoxShape3D.new()
var ahead := preload("res://scripts/world/ahead.gd").new()  # Shapes of what breaks often, in the colour it has there, worked out while nothing happens.
var soon_ := []

func start() -> void:
	heaps.game = game
	for i in game.world.frails.size():
		if game.world.frails[i].is_empty():  # Went with a tile of the island.
			continue
		var body: StaticBody3D = game.world.frails[i]["body"]
		body.collision_layer |= FRAIL
		body.set_meta("frail_id", i)
		if game.world.frails[i]["kind"] == "stall":
			_soon("stall", game.world.frails[i]["apart"].get_bound_arguments()[0])
			for id: String in game.world.frails[i]["apart"].get_bound_arguments()[1]:
				_soon("tray%d" % game.world.frails[i]["apart"].get_bound_arguments()[1].size(), Things.kinds(id)[0])
	game.player.collision_mask |= EDGE

func _process(_delta: float) -> void:
	ahead.step()
	if not ahead.busy():
		_raw.clear()
		set_process(false)

func _exit_tree() -> void:
	ahead.finish()

## This thing in this colour breaks often: everything that takes long is worked out before.
func _soon(id: String, own: Color) -> void:
	for part: String in Things.parts(id):
		var mesh: Mesh = Things.parts(id)[part]
		var key := [mesh, own.to_html(false)]
		if key in soon_:
			continue
		soon_.append(key)
		ahead.add(_work_out.bind(mesh, own, Things.table()[id]["parts"][part]["of"] == "cloth"), _worked_out.bind(mesh, key))

static var _raw := {}  # Mesh: its arrays as they came. Of the second thread alone.

## On the second thread. Each mesh is read back from the graphics card once, for all its colours: every reading makes the card wait,
## and with it the picture.
static func _work_out(mesh: Mesh, own: Color, cloth: bool) -> Array:
	if not _raw.has(mesh):
		_raw[mesh] = range(mesh.get_surface_count()).map(func(s: int) -> Array: return mesh.surface_get_arrays(s))
	var sheets: Array = (_raw[mesh] as Array).map(func(a: Array) -> Array: return a.duplicate())
	var made := Things.paint(mesh, own, sheets[0])
	var points := PackedVector3Array()
	if not mesh.has_meta("corners"):
		var hull := made.create_convex_shape(true, false)
		if hull:
			points = Shards.corners(hull.points)
	return [made, points, Shards.fetch(made, sheets), Drape.lighter(made, sheets[0]) if cloth else null]

func _worked_out(r: Array, mesh: Mesh, key: Array) -> void:
	if not Things._paints.has(key):
		Things._paints[key] = r[0]
	var made: Mesh = Things._paints[key]
	if not mesh.has_meta("corners"):
		mesh.set_meta("corners", r[1])
	made.set_meta("corners", mesh.get_meta("corners"))
	Shards.keep(made, r[2])
	if r[3]:
		made.set_meta("light", r[3])

func _physics_process(delta: float) -> void:
	if not GameState.explore:
		return
	time += delta
	var c: CharacterBody3D = game.rides.under_way()
	if c and absf(c.speed) > SLOW and c.flood <= 0.0:
		_ahead(c, delta)
	for l: Dictionary in game.city.rollover.loose:
		if is_instance_valid(l.get("body")) and not l.has("rests") and l["body"].linear_velocity.length_squared() > SLOW * SLOW:
			_rolls(l, delta)
	for b: Variant in game.world.loose:
		if is_instance_valid(b) and not b.sleeping and not b.freeze and b.linear_velocity.length_squared() > 6.0:
			_flies(b, b.of, delta)
	for b: Variant in pieces.duplicate():
		if is_instance_valid(b) and not b.sleeping and not b.has_meta("shard") and b.linear_velocity.length_squared() > 6.0:
			_flies(b, b.get_meta("of"), delta)
	beat -= delta
	if beat < 0.0:
		beat += 0.2
		heaps.step(0.2, hurt)
	look -= delta
	if look < 0.0:
		look = 1.0
		_tidy()

## Whatever flies may meet glass. How hard it is decides how much of its energy the glass has to take.
func _flies(b: RigidBody3D, of: String, delta: float) -> void:
	var v := b.linear_velocity
	var reach := float(b.get("tall")) * 0.9 if b.get("tall") != null else 0.45  # As far as a corner that comes first.
	var q := PhysicsRayQueryParameters3D.create(b.global_position, b.global_position + v * delta * 2.0 + v.normalized() * reach, FRAIL)
	var hit: Dictionary = b.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return
	var i := int(hit["collider"].get_meta("frail_id"))
	var f: Dictionary = game.world.frails[i]
	if f.is_empty() or f["kind"] != "pane" or hurt.get(i, {}).get("broken", false):
		return
	var power := 0.5 * b.mass * v.length_squared() * float(Ground.material(of)["hard"])
	var state: Dictionary = hurt.get_or_add(i, {"broken": false, "taken": 0.0, "at": time, "pieces": [], "stand": null})
	state["at"] = time
	var hold := float(KINDS["pane"]["hold"]) - float(state["taken"])
	if power < hold:
		if time - float(state.get("bent", -9.0)) > 0.5:  # It rings, and the next one finds it weaker.
			state["bent"] = time
			state["taken"] = float(state["taken"]) + power * 0.4
			game.sound.play("bottle", hit["position"], 0.0, 0.8)
		return
	_break(i, f, state, v.normalized(), v.length() * 0.4, hit["position"])
	b.linear_velocity = v * sqrt(maxf(1.0 - hold / power, 0.15))
	if f.get("owner", "") != "" and game.city.lift.flying.get("body") == b:
		var whose: String = f["owner"]
		GameState.deed("people", "broke_window", "Broke a window with a throw", -4.0, {"choice": "broke_window", "barakah": -2.0, "harmed": whose, "who": [whose]})
		GameState.change_trust(whose, -8.0)
		game.hud.comment("That was somebody's window.", 4.0)

## A vehicle that rolls or slides without its wheels breaks what a driven one would, by the same energy.
func _rolls(l: Dictionary, delta: float) -> void:
	var b: RigidBody3D = l["body"]
	var v := b.linear_velocity
	var size: Vector3 = game.city.rollover.Car.SIZE[l["kind"]]
	probe.size = size
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = probe
	q.collision_mask = FRAIL
	q.transform = b.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, size.y / 2.0, 0))
	q.transform.origin += v * delta * 2.0
	for hit: Dictionary in b.get_world_3d().direct_space_state.intersect_shape(q, 6):
		var i := int(hit["collider"].get_meta("frail_id"))
		var f: Dictionary = game.world.frails[i]
		if f.is_empty() or hurt.get(i, {}).get("broken", false):
			continue
		var kind: Dictionary = KINDS[f["kind"]]
		var state: Dictionary = hurt.get_or_add(i, {"broken": false, "taken": 0.0, "at": time, "pieces": [], "stand": null})
		state["at"] = time
		var left: float = float(kind["hold"]) - float(state["taken"])
		var power := 0.5 * b.mass * v.length_squared()
		if power < left:
			continue  # It holds: the solid body stops there by itself.
		var at: Vector3 = hit["collider"].global_position
		at.y = clampf(b.global_position.y + 0.6, 0.3, 2.0)
		_break(i, f, state, (v * Vector3(1, 0, 1)).normalized(), v.length(), at)
		v *= sqrt(maxf(1.0 - left / power, 0.04)) * b.mass / (b.mass + float(kind["mass"]) * 0.6)
		b.linear_velocity = v

## What the vehicle will touch in this step or the next.
func _ahead(c: CharacterBody3D, delta: float) -> void:
	var bulk: Vector3 = c.bulk
	var reach := absf(c.speed) * delta * 2.0 + 0.12
	probe.size = bulk + Vector3(absf(c.slip) * delta * 4.0, 0, reach)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = probe
	q.collision_mask = FRAIL
	q.transform = c.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, 0.3 + bulk.y / 2.0, 0) + Vector3(0, 0, signf(c.speed) * reach / 2.0))
	for hit: Dictionary in c.get_world_3d().direct_space_state.intersect_shape(q, 8):
		knock(int(hit["collider"].get_meta("frail_id")), c)
		if absf(c.speed) <= SLOW:
			return

## A vehicle meets thing number `i`. True when it breaks.
func knock(i: int, c: CharacterBody3D) -> bool:
	var f: Dictionary = game.world.frails[i]
	if f.is_empty():  # Its tile is just going.
		return false
	var kind: Dictionary = KINDS[f["kind"]]
	if hurt.get(i, {}).get("broken", false):
		return false
	var way: Vector3 = c.basis.z * signf(c.speed)
	var speed := absf(c.speed)
	var size: Vector3 = f["size"]
	var stands: Transform3D = _stands(f)
	if maxf(size.x, size.z) > 1.0:
		# Along a fence one only scrapes, unless the vehicle meets its end squarely.
		var across: Vector3 = stands.basis * (Vector3.RIGHT if size.x < size.z else Vector3.BACK)
		if absf((c.global_position - stands * Vector3(f["middle"])).dot(across)) > float(c.spec["wide"]) * 0.7:
			speed *= absf(way.dot(across))
	if speed < SLOW:
		return false
	var weight: float = WEIGHT.get(c.spec["model"], 1300.0)
	var power := 0.5 * weight * speed * speed
	var state: Dictionary = hurt.get_or_add(i, {"broken": false, "taken": 0.0, "at": time, "pieces": [], "stand": null})
	state["at"] = time
	var left: float = float(kind["hold"]) - float(state["taken"])
	var at: Vector3 = _touch(f, stands, c)
	if power < left and kind["how"] == "shatters":
		return false
	if power < left:
		# It holds, and the vehicle stops as at any wall. But it leans, and the next knock finds it weaker.
		if power > left * 0.2 and time - float(state.get("bent", -9.0)) > 0.5:
			state["bent"] = time
			state["taken"] = float(state["taken"]) + power * 0.6
			_lean(f, state, way, float(state["taken"]) / float(kind["hold"]))
			game.sound.play(kind["sound"][0][0], at, float(kind["sound"][0][1]) - 4.0, float(kind["sound"][0][2]) * 1.15)
		return false
	var before := absf(c.speed)
	var after := sqrt(maxf(before * before - 2.0 * left / weight, before * before * 0.04))
	after *= weight / (weight + float(kind["mass"]) * 0.6)
	c.speed = after * signf(c.speed)
	c.last_speed = c.speed
	_break(i, f, state, way, before, at)
	# The vehicle pays for it: what it lost in speed, and a little for every blow.
	var force := before - after + (before * 0.12 if left > 5000.0 else 0.0)
	if c.two_wheels() and float(kind["hold"]) > 5000.0 and before > 6.0:
		force = maxf(force, 6.6)
	c.hit_at = at
	c.hit_on = f["body"]
	# What breaks takes most of the blow with it: a sign costs a scratch, a lamp post a dent.
	var share := clampf(left / 60000.0, 0.08, 0.4)
	c.take(force * share, c.to_local(at))
	if c.two_wheels() and force > 6.0:
		c.crashed.emit(force)
	elif force * share > 1.0:
		c.crashed.emit(force * share)
	return true

func _stands(f: Dictionary) -> Transform3D:
	return f["body"].global_transform * Transform3D(Basis.IDENTITY, -Vector3(f["middle"])) if f["kind"] == "arm" else f["node"].global_transform

## Where the bumper meets it.
func _touch(f: Dictionary, stands: Transform3D, c: CharacterBody3D) -> Vector3:
	var nose := c.global_position + c.basis.z * signf(c.speed) * float(c.spec["half"]) + Vector3(0, 0.55, 0)
	var half: Vector3 = f["size"] / 2.0
	var p := stands.affine_inverse() * nose - Vector3(f["middle"])
	return stands * (p.clamp(-half, half) + Vector3(f["middle"]))

# --- Leaning -----------------------------------------------------------------

## Takes the thing out of the big mesh of its street, or puts it back.
func _hide(f: Dictionary, gone: bool) -> void:
	for part: Dictionary in f["parts"]:
		if part.has("multi"):  # One of many alike, see street_kit.gd.
			var place: Transform3D = part["place"]
			part["multi"].set_instance_transform(part["at"], Transform3D(Basis.from_scale(Vector3.ZERO), place.origin) if gone else place)
			continue
		var mesh: ArrayMesh = part["mesh"]
		var points: PackedVector3Array = part["points"]
		var bytes := points.to_byte_array()
		if gone:
			bytes.fill(0)  # All corners in one place: nothing left to draw.
		mesh.surface_update_vertex_region(0, int(part["first"]) * 12, bytes)

func _lean(f: Dictionary, state: Dictionary, way: Vector3, amount: float) -> void:
	if f["kind"] == "arm":
		return
	var n: Node3D = f["node"]
	if state["stand"] == null:
		state["rest"] = n.transform
		var stand := Node3D.new()
		n.add_child(stand)
		if f["parts"].size() > 0:  # Those that were never joined with others are still there themselves.
			for old in n.get_children():
				if old is Node3D and not old is StaticBody3D:
					old.visible = false
			stand.visible = true
			f["make"].call(stand)
			_hide(f, true)
		state["stand"] = stand
	var rest: Transform3D = state["rest"]
	var axis: Vector3 = n.get_parent_node_3d().global_basis.inverse() * Vector3.UP.cross(way).normalized()
	var goal := Quaternion(axis.normalized(), deg_to_rad(4.0 + 24.0 * clampf(amount, 0.0, 1.0))) * rest.basis.get_rotation_quaternion()
	var t := create_tween().set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT).set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	t.tween_property(n, "quaternion", goal, 0.7)
	state["tween"] = t

# --- Breaking ----------------------------------------------------------------

func _break(i: int, f: Dictionary, state: Dictionary, way: Vector3, speed: float, at: Vector3) -> void:
	state["broken"] = true
	state["i"] = i
	broke.emit(i)
	if state.get("tween") and state["tween"].is_valid():
		state["tween"].kill()
	var kind: Dictionary = KINDS[f["kind"]]
	var n: Node3D = f["node"]
	var from := n.global_transform
	if state["stand"] == null:
		state["rest"] = n.transform
		_hide(f, true)
	n.visible = false
	f["body"].collision_layer = EDGE if f.get("sill", false) else 0
	if f.has("light"):
		f["light"].set_meta("power_was", f["light"].get_meta("power"))
		f["light"].set_meta("power", 0.0)
		f["light"].light_energy = 0.0
	for s: Array in kind["sound"]:
		game.sound.play(s[0], at, s[1], s[2])
	if kind["how"] == "shatters":
		_shatter(f, state, from, way, speed)
		return
	if kind["how"] == "parts":
		var made := Node3D.new()
		add_child(made)
		f["apart"].call(made)
		made.global_transform = from
		_come_apart(made, at, way, speed, state)
	else:
		_wreckage(f, from, at, way, speed, state)
	if kind["of"] == "wood":
		game.rides.trample.bits(at, ["8a6748", "b98d5c", "6b5138"], clampi(int(speed * 3.0), 10, 40), way * speed)
	if kind.has("stump"):
		var stump := Kit.put(game.world, Kit.lathe([Vector2(kind["stump"], 0), Vector2(kind["stump"] * 0.95, 0.09), Vector2(kind["stump"] * 0.5, 0.13), Vector2(0, 0.06)], 10), Kit.mat(Color("5a5f64"), 0.5), Vector3.ZERO)
		stump.global_position = from.origin
		state["stump"] = stump
	if kind["how"] == "whole" or f["kind"] in ["wire", "rail"]:
		var sparks: CPUParticles3D = game.city.wreck._puff(at, Color("ffc56a"), 14, 0.45, 4.0, 0.025)
		sparks.gravity = Vector3(0, -9, 0)
	if f.has("bears") and not hurt.get(f["bears"], {}).get("broken", false):
		var arm: Dictionary = game.world.frails[f["bears"]]
		hurt[f["bears"]] = {"broken": false, "taken": 0.0, "at": time, "pieces": [], "stand": null}
		_break(f["bears"], arm, hurt[f["bears"]], way, speed * 0.5, arm["node"].global_position)

## The thing built once more and cut into pieces: a list for every body, of [mesh, its place]. How many there are depends on how
## hard it was hit, and where they part on the place and the direction of the blow. Boards with writing go along.
## The cutting runs beside the game and takes a frame or two. Until then the thing stands there as it was.
func _wreckage(f: Dictionary, from: Transform3D, at: Vector3, way: Vector3, speed: float, state: Dictionary) -> void:
	var made := Node3D.new()
	add_child(made)
	f["make"].call(made)
	made.global_transform = from
	var how: String = KINDS[f["kind"]]["how"]
	var many := clampi(int(speed / 4.5) + randi() % 2, 1, 4)
	if how == "whole":  # A pole comes down in one piece. Only a very hard blow snaps it.
		many = 1 if speed > 12.0 and randf() < (speed - 10.0) / 10.0 else 0
	elif how == "halves":
		many = clampi(int(speed / 7.0) + randi() % 2, 1, 3)
	var box := AABB(Vector3(f["middle"]) - Vector3(f["size"]) / 2.0, f["size"])
	var back := from.affine_inverse()
	var planes: Array[Plane] = Shards.cracks(box, back * at + (Vector3(0, randf_range(0.2, 1.4), 0) if how == "whole" else Vector3.ZERO), (back.basis * way).normalized(), many)
	var hollow: bool = KINDS[f["kind"]].get("hollow", false)
	var inside: Material = null if hollow else Kit.mat(Color("c9a878") if KINDS[f["kind"]]["of"] == "wood" else Color("9a9ea2"), 0.8)
	var out := {}
	var work := []  # [mesh node, its place, its surfaces, the planes as it sees them]
	for m: Node in made.find_children("*", "GeometryInstance3D", true, false):
		var place := (m as Node3D).global_transform
		var to_mesh := place.affine_inverse() * from
		var own := (m as GeometryInstance3D).get_aabb()
		var mine: Array[Plane] = []
		var crossed := false
		var side := 0
		for k in planes.size():
			var pl: Plane = to_mesh * planes[k]
			mine.append(pl)
			crossed = crossed or own.intersects_plane(pl)
			side |= (1 << k) if pl.distance_to(own.get_center()) > 0.0 else 0
		if not crossed or not m is MeshInstance3D or (m as MeshInstance3D).mesh == null:
			(out.get_or_add(side, []) as Array).append([m, place])
			continue
		work.append([m, place, Shards.read((m as MeshInstance3D).mesh), mine])
	if work.size() > 0:
		var done := []
		done.resize(work.size())
		Shards._prepare()
		var task := WorkerThreadPool.add_group_task(func(k: int) -> void: done[k] = _cut(work[k][2], work[k][3], inside), work.size())
		while not WorkerThreadPool.is_group_task_completed(task):
			await get_tree().process_frame
		WorkerThreadPool.wait_for_group_task_completion(task)
		if not is_instance_valid(made):
			return
		for k in work.size():
			var m: MeshInstance3D = work[k][0]
			for id: int in done[k]:
				var piece := MeshInstance3D.new()
				piece.mesh = Shards.build(done[k][id][0])
				piece.mesh.set_meta("corners", done[k][id][1])
				piece.visibility_range_begin = m.visibility_range_begin
				piece.visibility_range_end = m.visibility_range_end
				if m.material_override:  # Only the outside wears it. The faces of the cut keep the colour of the raw material.
					for q in piece.mesh.get_surface_count():
						if piece.mesh.surface_get_material(q) != inside:
							piece.mesh.surface_set_material(q, m.material_override)
				if hollow:  # Thin metal: one looks into it.
					for q in piece.mesh.get_surface_count():
						var skin := piece.mesh.surface_get_material(q)
						if skin is BaseMaterial3D:
							skin = skin.duplicate()
							skin.cull_mode = BaseMaterial3D.CULL_DISABLED
							piece.mesh.surface_set_material(q, skin)
				(out.get_or_add(id, []) as Array).append([piece, work[k][1]])
	var stays: bool = is_same(hurt.get(state["i"]), state)  # Mended or gone meanwhile?
	for list: Array in out.values():
		for e: Array in list:
			var m: Node = e[0]
			if m.get_parent():
				m.get_parent().remove_child(m)
				m.owner = null
			if not stays:
				m.free()
		if stays:
			_loose(list, float(KINDS[f["kind"]]["mass"]) / out.size(), from, way, speed, state)
	made.queue_free()

## A thing made of parts, see things.gd. Close to the blow boards crack across and cloth tears; farther off the nails give way and
## the parts come down whole. Cloth falls as cloth, and what was for sale rolls off.
func _come_apart(made: Node3D, at: Vector3, way: Vector3, speed: float, state: Dictionary) -> void:
	var work := []  # [mesh node, its place, its surfaces, planes, how much of the blow it gets]
	var from := made.global_transform
	for m: MeshInstance3D in made.find_children("*", "MeshInstance3D", true, false):
		var place := m.global_transform
		var own := m.get_aabb()
		var hit := place.affine_inverse() * at
		var gap := (hit - hit.clamp(own.position, own.end)).length() * place.basis.get_scale().x
		var share := exp(-gap / 0.9)
		var of: String = m.get_meta("of")
		var planes: Array[Plane] = []
		var hard := speed * share
		if of == "wood" and own.size[own.size.max_axis_index()] > 0.3 and hard > 3.0:
			planes = Shards.cracks(own, hit, (place.basis.inverse() * way).normalized(), clampi(int(hard / 7.0) + randi() % 2, 1, 2))
		elif of == "cloth" and hard > 6.0:
			planes = Shards.cracks(own, hit, (place.basis.inverse() * way).normalized(), 1)
		elif m.has_meta("split") and of in ["glass", "ceramic", "fruit"] and own.size.length() > 0.05:
			planes = Shards.cracks(own, hit, (place.basis.inverse() * way).normalized(), 2 if of == "fruit" else 3)
		work.append([m, place, Shards.read(m.mesh) if not planes.is_empty() else [], planes, share, of])
	var raw := Kit.mat(Color("c9a878"), 0.8)
	var done := []
	done.resize(work.size())
	Shards._prepare()
	var task := WorkerThreadPool.add_group_task(func(k: int) -> void:
		if not (work[k][3] as Array).is_empty():
			done[k] = _cut(work[k][2], work[k][3], raw if work[k][5] == "wood" else null), work.size())
	while not WorkerThreadPool.is_group_task_completed(task):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_group_task_completion(task)
	if not is_instance_valid(made):
		return
	if not state.has("i") or is_same(hurt.get(state["i"]), state):
		var began := Time.get_ticks_usec()
		for k in work.size():
			if Time.get_ticks_usec() - began > 2500:  # A few in every frame, so that nothing stutters. The others stand there until it is their turn.
				await get_tree().process_frame
				began = Time.get_ticks_usec()
				if not is_instance_valid(made) or state.has("i") and not is_same(hurt.get(state["i"]), state):
					break
			var m: MeshInstance3D = work[k][0]
			m.visible = false
			var place: Transform3D = work[k][1]
			var of: String = m.get_meta("of")
			var kilos: float = m.get_meta("kilos")
			var share: float = work[k][4]
			if of in ["liquid", "grain"]:
				_spill(m, place, kilos)
				continue
			if of == "fruit" and m.name == "heap":
				_roll(m, place, way, speed * share, state)
				continue
			var list := []  # [mesh, kilos]
			if done[k] == null:
				list.append([m.mesh, kilos])
			else:
				var meshes: Array = done[k].values().map(func(l: Array) -> ArrayMesh:
					var x := Shards.build(l[0])
					x.set_meta("corners", l[1])
					return x)
				var all := 0.0
				for x: Mesh in meshes:
					all += _bulk(x)
				for x: Mesh in meshes:
					list.append([x, kilos * _bulk(x) / maxf(all, 0.0001)])
			for e: Array in list:
				if of == "cloth" and Drape.live < 3:  # Of more at once the rest comes down stiff, under the others.
					_drape(e[0], place, float(e[1]), way * speed * share * 0.6, state)
					continue
				var piece := MeshInstance3D.new()
				piece.mesh = e[0]
				if done[k] == null:
					piece.material_override = m.material_override
				else:
					for q in piece.mesh.get_surface_count():
						if piece.mesh.surface_get_material(q) != raw:
							piece.mesh.surface_set_material(q, m.material_override)
				_loose([[piece, place]], maxf(0.05, float(e[1])), from, way, speed * (0.25 + 0.75 * share), state, of)
	if is_instance_valid(made):
		made.queue_free()

## The pieces and the corners of their solid shapes, on a second thread.
static func _cut(surfaces: Array, planes: Array[Plane], inside: Material) -> Dictionary:
	var out := Shards.cut(surfaces, planes, inside)
	for id: int in out:
		out[id] = [out[id], Shards.corners_of(out[id])]
	return out

## A little smaller all round: parts that were nailed together touch, and would push each other away as they come loose.
static func _slim(shape: ConvexPolygonShape3D) -> ConvexPolygonShape3D:
	var points := shape.points
	if points.is_empty():
		return shape
	var box := AABB(points[0], Vector3.ZERO)
	for p in points:
		box = box.expand(p)
	var mid := box.get_center()
	var k := Vector3.ONE - (Vector3.ONE * 0.012).min(box.size * 0.3) / box.size.max(Vector3.ONE * 0.001)
	for i in points.size():
		points[i] = mid + (points[i] - mid) * k
	shape.points = points
	return shape

static func _bulk(m: Mesh) -> float:
	var s := m.get_aabb().size
	return maxf(s.x, 0.01) * maxf(s.y, 0.01) * maxf(s.z, 0.01)

var cloths: Array[Node3D] = []  # See drape.gd.

## Cloth that nothing holds any more falls and lies there in its folds.
func _drape(mesh: Mesh, place: Transform3D, kilos: float, push: Vector3, state: Dictionary) -> void:
	cloths.assign(cloths.filter(func(c: Variant) -> bool: return is_instance_valid(c) and not c.is_queued_for_deletion()))
	var c: Node3D = Drape.fall(game.world, mesh, place, kilos, push, 1)
	cloths.append(c)
	state["pieces"].append(c)
	for old: Node3D in game.city.footing.spare(cloths, CLOTHS):
		cloths.erase(old)
		old.queue_free()

## What was in it lies on the ground: a pool of tea, a pile of rice.
func _spill(m: MeshInstance3D, place: Transform3D, kilos: float) -> void:
	var paint: Variant = m.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var tone: Color = Color(paint[0], 1.0) if paint != null else Color("8a6748")
	var from := place * m.get_aabb().get_center()
	var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from + Vector3(0, 0.1, 0), from - Vector3(0, 3, 0), 1, [game.player.get_rid()]))
	if hit.is_empty() or hit["normal"].y < 0.9:
		return
	var wet: bool = m.get_meta("of") == "liquid"
	var r := clampf((0.24 if wet else 0.15) * sqrt(kilos), 0.05, 0.5)
	var high := 0.003 if wet else r * 0.3
	var turn := randf() * TAU
	var t := PackedVector3Array()
	var normals := PackedVector3Array()
	var edge := func(k: int, u: float) -> Vector3:
		var a := TAU * k / 20.0
		return Vector3(cos(a), 0, sin(a)) * r * u * (1.0 + 0.16 * sin(a * 2.0 + turn) + 0.10 * sin(a * 5.0 + turn * 2.0)) + Vector3(0, high * (1.0 - u * u) + 0.002, 0)
	for k in 20:
		for q: Array in [[edge.call(k, 0.0), edge.call(k, 0.55), edge.call(k + 1, 0.55)], [edge.call(k, 0.55), edge.call(k, 1.0), edge.call(k + 1, 1.0)], [edge.call(k, 0.55), edge.call(k + 1, 1.0), edge.call(k + 1, 0.55)]]:
			for p: Vector3 in q:
				t.append(p)
				normals.append(Vector3(p.x * high * 2.0, r * r, p.z * high * 2.0).normalized())
	var pool := Kit.put(game.world, Kit.shaped(t, normals), Kit.mat(tone, 0.08 if wet else 0.95), hit["position"])
	(pool.material_override as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	game.city.stock.spills.append(pool)
	if game.city.stock.spills.size() > 14:
		var old: Variant = game.city.stock.spills.pop_front()
		if is_instance_valid(old):
			old.queue_free()

## A heap is spilled: its fruit rolls away and lies there until the stall is mended. See tumble.gd.
func _roll(heap: MeshInstance3D, place: Transform3D, way: Vector3, speed: float, state: Dictionary) -> void:
	state["pieces"].append(game.city.tumble.scatter(heap.get_meta("goods", "fruit"), place, heap.get_aabb(), 22, heap.get_meta("own", Color.WHITE), way, speed, "market"))

## The solid shape of a broken piece: tight round what is seen of it, sizes and turns already worked in.
static func piece_shape(mesh: Mesh, by := Transform3D.IDENTITY) -> ConvexPolygonShape3D:
	var points := PackedVector3Array()
	if not mesh.has_meta("corners"):  # Worked out once for every mesh.
		var hull := mesh.create_convex_shape(true, false)
		mesh.set_meta("corners", Shards.corners(hull.points) if hull else points)
	points = by * (mesh.get_meta("corners") as PackedVector3Array)
	var box := AABB(points[0], Vector3.ZERO) if points.size() > 0 else AABB()
	for p in points:
		box = box.expand(p)
	if points.size() < 4 or box.size[box.size.min_axis_index()] < 0.004:  # As flat as paper: a hull needs some depth.
		var thick := box.size.max(Vector3.ONE * 0.02)
		box = AABB(box.get_center() - thick / 2.0, thick)
		points.clear()
		for i in 8:
			points.append(box.get_endpoint(i))
	var s := ConvexPolygonShape3D.new()
	s.points = points
	return _slim(s)

## One body of wreckage. `list` holds meshes and where they are now.
func _loose(list: Array, kilos: float, from: Transform3D, way: Vector3, speed: float, state: Dictionary, of := "") -> void:
	var exact := of != ""
	if of == "":
		of = KINDS[game.world.frails[state["i"]]["kind"]]["of"]
	var box := AABB()
	var first := true
	for e: Array in list:
		var b: AABB = (e[1] as Transform3D) * (e[0] as GeometryInstance3D).get_aabb()
		box = b if first else box.merge(b)
		first = false
	if exact and game.city.footing.awake > game.city.footing.BITS and box.size[box.size.max_axis_index()] < LARGE:
		for e: Array in list:  # So much is falling already that nobody misses a splinter.
			if (e[0] as Node).get_parent() == null:
				e[0].free()
		return
	var body := RigidBody3D.new()
	body.mass = maxf(0.05 if exact else 0.4, kilos)
	body.set_meta("of", of)
	body.set_meta("large", box.size[box.size.max_axis_index()] >= LARGE)
	body.collision_layer = PIECES
	body.collision_mask = 1 | PIECES
	body.continuous_cd = body.get_meta("large")
	body.angular_damp = 0.6
	body.physics_material_override = Ground.physics(of)
	var stand := Transform3D(from.basis.orthonormalized(), box.get_center())
	body.transform = stand
	var largest: Array = []
	var most := -1.0
	for e: Array in list:
		var size := ((e[1] as Transform3D) * (e[0] as GeometryInstance3D).get_aabb()).size.length()
		if e[0] is MeshInstance3D and size > most:
			most = size
			largest = e
	for e: Array in list:
		var m: GeometryInstance3D = e[0]
		body.add_child(m)
		m.transform = stand.affine_inverse() * e[1]
		Kit.fade_far(m, 150.0, 20.0)
		if m is MeshInstance3D:
			if m.material_override == Kit.night_mat("street_lamp", Color.WHITE, Color.WHITE, 0.0):
				m.material_override = Kit.mat(Color("8f8d86"), 0.4)  # The light is out.
			var own: AABB = m.get_aabb()
			var real: Vector3 = own.size * m.transform.basis.get_scale()
			if real[real.max_axis_index()] < 0.25 and not exact and not is_same(e, largest):  # But never a body without any shape: it would fall through the ground.
				continue
			var cs := CollisionShape3D.new()
			cs.shape = piece_shape((m as MeshInstance3D).mesh, m.transform)
			body.add_child(cs)
	if body.find_children("*", "CollisionShape3D", false, false).is_empty():  # Many of a kind drawn as one.
		var whole := CollisionShape3D.new()
		whole.shape = BoxShape3D.new()
		(whole.shape as BoxShape3D).size = box.size.max(Vector3.ONE * 0.06)
		whole.transform = stand.affine_inverse() * Transform3D(Basis.IDENTITY, box.get_center())
		body.add_child(whole)
	game.world.add_child(body)
	body.reset_physics_interpolation()
	# The bumper takes the foot along, and the rest of it comes after: a pole falls back over the vehicle, a low fence flies ahead.
	var high := maxf(0.35, box.get_center().y - from.origin.y)
	var aside := (box.get_center() - from.origin).slide(Vector3.UP)
	aside = aside - way * aside.dot(way)
	body.linear_velocity = way * speed * (0.55 if high > 1.0 else 0.85) + aside.limit_length(1.0) * speed * 0.18 + Vector3(0, minf(1.0 + speed * 0.1, 2.6), 0)
	body.angular_velocity = (way.cross(Vector3.UP) * speed * 0.5 / high).limit_length(5.0) + Vector3(0, randf_range(-1.0, 1.0), 0)
	pieces.append(body)
	state["pieces"].append(body)
	make_room()

## What fell stays where it lies. Only when there is too much of it, pieces go that nobody sees.
func make_room() -> void:
	if pieces.size() <= BITS:
		return
	var bits := []
	var parts := []
	for b: Variant in pieces:
		if is_instance_valid(b) and not b.is_queued_for_deletion():
			(parts if b.get_meta("large", false) else bits).append(b)
	var go: Array = game.city.footing.spare(bits, BITS) + game.city.footing.spare(parts, MOST)
	pieces.assign((bits + parts).filter(func(b: RigidBody3D) -> bool: return not b in go))
	for old: RigidBody3D in go:
		old.queue_free()

# --- Glass -------------------------------------------------------------------

static var _clear: StandardMaterial3D

static func _splinter_look() -> StandardMaterial3D:
	if _clear == null:
		_clear = StandardMaterial3D.new()
		_clear.albedo_color = Color(0.78, 0.92, 0.93, 0.5)
		_clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_clear.cull_mode = BaseMaterial3D.CULL_DISABLED
		_clear.roughness = 0.06
		_clear.metallic_specular = 0.9
	return _clear

## Flat triangles as one mesh, three corners each.
static func _slivers(points: PackedVector3Array, normal: Vector3) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = points
	var n := PackedVector3Array()
	n.resize(points.size())
	n.fill(normal)
	a[Mesh.ARRAY_NORMAL] = n
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return mesh

## A shower of small splinters from a sheet of this size.
func burst(at: Transform3D, size: Vector3, push: Vector3, amount: int) -> void:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = 1.1
	p.one_shot = true
	p.explosiveness = 0.97
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = size / 2.0
	p.direction = at.basis.inverse() * (push + Vector3(0, 0.6, 0)).normalized()
	p.spread = 38.0
	p.initial_velocity_min = push.length() * 0.3 + 0.3
	p.initial_velocity_max = push.length() + 1.4
	p.gravity = Vector3(0, -9.8, 0)
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.5
	p.mesh = _slivers(PackedVector3Array([Vector3(-0.03, -0.02, 0), Vector3(0.035, -0.01, 0.01), Vector3(0.0, 0.045, 0)]), Vector3.BACK)
	p.mesh.surface_set_material(0, _splinter_look())
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	game.add_child(p)
	p.global_transform = at
	p.emitting = true
	get_tree().create_timer(1.6, false).timeout.connect(p.queue_free)

## Most of the sheet comes down as splinters, a few large pieces fall, and teeth stay in the frame.
func _shatter(f: Dictionary, state: Dictionary, from: Transform3D, way: Vector3, speed: float) -> void:
	var size: Vector3 = f["size"]
	var area := size.x * size.y
	var push := way * minf(speed, 9.0) * 0.5
	burst(from, size, push, int(clampf(area * 26.0, 24.0, 90.0)))
	for k in (3 if area < 2.0 else 5):
		var r := randf_range(0.16, 0.3)
		var turn := randf() * TAU
		var points := PackedVector3Array()
		for c in 3:
			points.append(Vector3.RIGHT.rotated(Vector3.BACK, turn + c * TAU / 3.0 + randf_range(-0.5, 0.5)) * r * randf_range(0.7, 1.2))
		var m := MeshInstance3D.new()
		m.mesh = _slivers(points, Vector3.BACK)
		m.material_override = _splinter_look()
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var at := from * Transform3D(Basis.IDENTITY, Vector3(randf_range(-0.4, 0.4) * size.x, randf_range(-0.35, 0.35) * size.y, 0) + from.basis.inverse() * way * 0.12)
		_loose([[m, at]], r * r * 1.3 * 0.006 * float(Ground.material("glass")["density"]), from, way, speed * 0.4, state)
		state["pieces"][-1].set_meta("shard", true)
	var left := Node3D.new()
	game.world.add_child(left)
	left.global_transform = from
	state["stump"] = left
	var teeth := PackedVector3Array()
	var half := Vector2(size.x, size.y) / 2.0
	for side: Array in [[Vector2(-half.x, -half.y), Vector2(half.x, -half.y), Vector2(0, 1)], [Vector2(-half.x, half.y), Vector2(half.x, half.y), Vector2(0, -1)], [Vector2(-half.x, -half.y), Vector2(-half.x, half.y), Vector2.RIGHT], [Vector2(half.x, -half.y), Vector2(half.x, half.y), Vector2.LEFT]]:
		var a: Vector2 = side[0]
		var b: Vector2 = side[1]
		var along := (b - a).normalized()
		var s := 0.0
		while s < a.distance_to(b) - 0.1:
			var broad := minf(randf_range(0.08, 0.3), a.distance_to(b) - s)
			if randf() < 0.75:
				var tip: Vector2 = a + along * (s + broad * randf_range(0.2, 0.8)) + side[2] * randf_range(0.05, 0.32) * minf(1.0, size.y)
				for q: Vector2 in [a + along * s, a + along * (s + broad), tip]:
					teeth.append(Vector3(q.x, q.y, 0))
			s += broad
	var inner := Kit.put(left, _slivers(teeth, Vector3.BACK), _splinter_look())
	inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Kit.fade_far(inner, 60.0, 10.0)
	# Splinters lie on the ground behind it.
	var down := PhysicsRayQueryParameters3D.create(from.origin + way * 0.7, from.origin + way * 0.7 + Vector3(0, -4.0, 0), 1)
	var floor_: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(down)
	if floor_.is_empty():
		return
	var litter := PackedVector3Array()
	for k in int(clampf(area * 12.0, 12.0, 50.0)):
		var mid := Vector3(randf_range(-0.5, 0.5) * size.x, 0.0, randf_range(-0.55, 0.75))
		var turn := randf() * TAU
		for c in 3:
			litter.append(mid + Vector3.RIGHT.rotated(Vector3.UP, turn + c * TAU / 3.0 + randf_range(-0.6, 0.6)) * randf_range(0.02, 0.09))
	var mess := Kit.put(left, _slivers(litter, Vector3.UP), _splinter_look())
	mess.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Kit.fade_far(mess, 45.0, 10.0)
	mess.global_transform = Transform3D(from.basis.orthonormalized(), floor_["position"] + Vector3(0, 0.025, 0))

# --- Mending -----------------------------------------------------------------

func _tidy() -> void:
	pieces = pieces.filter(func(b: Variant) -> bool: return is_instance_valid(b) and not b.is_queued_for_deletion())
	var here: Vector3 = _here()
	for b in pieces:
		if b.global_position.y < -8.0:
			b.queue_free()
	for i: int in hurt.keys():
		var s: Dictionary = hurt[i]
		if time - float(s["at"]) > MEND and here.distance_to(_stands(game.world.frails[i]).origin) > FAR:
			mend(i)

func _here() -> Vector3:
	return game.rides.car.global_position if game.rides.mode == "drive" else game.player.global_position

## Whole again, unless a vehicle has been left just there or the player stands in it.
func mend(i: int) -> bool:
	var f: Dictionary = game.world.frails[i]
	var s: Dictionary = hurt[i]
	var stands: Transform3D = _stands(f) if f["kind"] == "arm" else f["node"].get_parent_node_3d().global_transform * (s.get("rest", f["node"].transform) as Transform3D)
	var back := stands.affine_inverse()
	var half: Vector3 = f["size"] / 2.0
	var far := func(p: Vector3) -> float:
		var q := back * p - Vector3(f["middle"])
		return Vector2(maxf(absf(q.x) - half.x, 0.0), maxf(absf(q.z) - half.z, 0.0)).length()
	if far.call(_here()) < 1.0 or game.rides.fleet.any(func(c: CharacterBody3D) -> bool: return c.visible and far.call(c.global_position) < float(c.spec["half"]) + 0.3):
		return false
	if s.get("tween") and s["tween"].is_valid():
		s["tween"].kill()
	for b: Variant in s["pieces"]:
		if is_instance_valid(b):
			b.queue_free()
	if s.has("stump"):
		s["stump"].queue_free()
	var n: Node3D = f["node"]
	if s.has("rest"):
		if f["kind"] != "arm":  # The train moves that one.
			n.transform = s["rest"]
		if s["stand"] != null:
			s["stand"].queue_free()
			if f["parts"].size() > 0:
				for old in n.get_children():
					if old is Node3D:
						old.visible = true
		_hide(f, false)
	n.visible = true
	f["body"].collision_layer = 1 | FRAIL
	if f.has("light") and f["light"].has_meta("power_was"):
		var power: float = f["light"].get_meta("power_was")
		f["light"].set_meta("power", power)
		f["light"].light_energy = Kit.night * power
	hurt.erase(i)
	return true

## A tile of the island goes, and with it what stood there.
func forget(i: int) -> void:
	for b: Variant in hurt[i]["pieces"]:
		if is_instance_valid(b):
			b.queue_free()
	for id: String in ["stump", "stand"]:
		if is_instance_valid(hurt[i].get(id)):
			hurt[i][id].queue_free()
	hurt.erase(i)

## The city has been at work overnight.
func morning() -> void:
	for i: int in hurt.keys():
		mend(i)
