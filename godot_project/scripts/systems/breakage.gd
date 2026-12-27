extends Node
## Lamps, poles, signs, traffic lights, fences and glass give way to a vehicle that is fast and heavy enough. A slow touch is stopped,
## a harder knock leaves them leaning, and a hard one tears them off. The wreckage is real bodies. What is broken is not saved:
## it is mended while nobody looks, or by the next morning. The city lists what can break in `world.frails`.

const Kit := preload("res://scripts/world/kit.gd")
const Ground := preload("res://scripts/world/ground.gd")
## of: its material in data/materials.json. hold: the energy it takes to break it, in joules. mass: of all its pieces. how: "whole" falls in one piece, "halves" tears
## apart where it was hit, "splinters" is every beam for itself, "shatters" is glass. sound: name, loudness, pitch.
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
	"arm": {"of": "wood", "hold": 3000.0, "mass": 25.0, "how": "halves", "sound": [["chop", 4.0, 0.8], ["tool", 0.0, 1.0]]},
}
## Kilos on the road, with whoever sits inside.
const WEIGHT := {"car": 1300.0, "sport": 1350.0, "pickup": 1800.0, "van": 1900.0, "truck": 5500.0, "bus": 9000.0, "tuktuk": 450.0, "quad": 350.0, "motorbike": 270.0, "scooter": 190.0}
const SLOW := 2.5  # Metres a second. Below this nothing gives way.
const FRAIL := 1 << 19  # An extra layer of everything that can break, so that looking for it costs next to nothing.
const PIECES := 1 << 5  # Wreckage lies on the ground and is thrown about by vehicles, but never holds one up.
const EDGE := 1 << 20  # A broken shop window: things fly through, but the player does not climb through.
const MOST := 36  # Loose pieces at one time.
const MEND := 180.0  # Seconds until something is mended, when nobody is near.
const FAR := 130.0

var game: Node3D
var hurt := {}  # Thing: {broken, taken (energy), at (time), pieces, stand (what is shown while it leans)}
var pieces: Array[RigidBody3D] = []
var time := 0.0
var look := 0.0
var probe := BoxShape3D.new()

func start() -> void:
	for i in game.world.frails.size():
		if game.world.frails[i].is_empty():  # Went with a tile of the island.
			continue
		var body: StaticBody3D = game.world.frails[i]["body"]
		body.collision_layer |= FRAIL
		body.set_meta("frail_id", i)
	game.player.collision_mask |= EDGE

func _physics_process(delta: float) -> void:
	if not GameState.explore:
		return
	time += delta
	if game.rides.mode == "drive":
		var c: CharacterBody3D = game.rides.car
		if absf(c.speed) > SLOW and c.flood <= 0.0:
			_ahead(c, delta)
	for b: Variant in game.world.loose:
		if is_instance_valid(b) and not b.sleeping and not b.freeze and b.linear_velocity.length_squared() > 6.0:
			_flies(b, b.of, delta)
	for b: Variant in pieces.duplicate():
		if is_instance_valid(b) and not b.sleeping and not b.has_meta("shard") and b.linear_velocity.length_squared() > 6.0:
			_flies(b, b.get_meta("of"), delta)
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
		game.hud.show_toast("That was somebody's window.", 4.0)

## What the vehicle will touch in this step or the next.
func _ahead(c: CharacterBody3D, delta: float) -> void:
	var box: BoxShape3D = c.shape.shape
	var reach := absf(c.speed) * delta * 2.0 + 0.12
	probe.size = box.size + Vector3(absf(c.slip) * delta * 4.0, 0, reach)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = probe
	q.collision_mask = FRAIL
	q.transform = c.global_transform * Transform3D(Basis.IDENTITY, c.shape.position + Vector3(0, 0, signf(c.speed) * reach / 2.0))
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
	c.take(force, c.to_local(at))
	if force > 1.0:
		c.crashed.emit(force)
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
	var parts := _wreckage(f, from, at)
	for list: Array in parts:
		_loose(list, float(kind["mass"]) / parts.size(), from, way, speed, state)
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

## The thing built once more and sorted into pieces: a list for every body, of [mesh, its place]. Boards with writing go along.
func _wreckage(f: Dictionary, from: Transform3D, at: Vector3) -> Array:
	var made := Node3D.new()
	add_child(made)
	f["make"].call(made)
	made.global_transform = from
	var how: String = KINDS[f["kind"]]["how"]
	var size: Vector3 = f["size"]
	var axis := Vector3.RIGHT if size.x > size.z else Vector3.BACK
	var half := maxf(size.x, size.z) / 2.0
	var middle: float = f["middle"].dot(axis)
	# Never quite at the end, so that both halves are worth looking at.
	var cut := clampf((from.affine_inverse() * at).dot(axis), middle - half * 0.6, middle + half * 0.6)
	var out := [[]] if how == "whole" else ([[], []] if how == "halves" else [])
	for m: Node in made.find_children("*", "GeometryInstance3D", true, false):
		var place := (m as Node3D).global_transform
		m.get_parent().remove_child(m)
		m.owner = null
		if how == "whole":
			out[0].append([m, place])
			continue
		var box: AABB = (from.affine_inverse() * place) * (m as GeometryInstance3D).get_aabb()
		var a := box.position.dot(axis)
		var b := box.end.dot(axis)
		if b - a < 0.4 or cut < a + 0.1 or cut > b - 0.1:
			if how == "splinters":
				out.append([[m, place]])
			else:
				out[0 if (a + b) / 2.0 < cut else 1].append([m, place])
			continue
		for side in 2:
			var piece: Node3D = m if side == 0 else m.duplicate()
			var ends := Vector2(a, cut - 0.02) if side == 0 else Vector2(cut + 0.02, b)
			var share := (ends.y - ends.x) / (b - a)
			var squeeze := Transform3D(Basis.from_scale(Vector3.ONE + axis * (share - 1.0)), axis * ((ends.x + ends.y) / 2.0 - (a + b) / 2.0 * share))
			var there := from * squeeze * from.affine_inverse() * place
			if how == "splinters":
				out.append([[piece, there]])
			else:
				out[side].append([piece, there])
	made.queue_free()
	return out.filter(func(l: Array) -> bool: return l.size() > 0)

## One body of wreckage. `list` holds meshes and where they are now.
func _loose(list: Array, kilos: float, from: Transform3D, way: Vector3, speed: float, state: Dictionary) -> void:
	var box := AABB()
	var first := true
	for e: Array in list:
		var b: AABB = (e[1] as Transform3D) * (e[0] as GeometryInstance3D).get_aabb()
		box = b if first else box.merge(b)
		first = false
	var body := RigidBody3D.new()
	body.mass = maxf(0.4, kilos)
	body.set_meta("of", KINDS[game.world.frails[state["i"]]["kind"]]["of"])
	body.collision_layer = PIECES
	body.collision_mask = 1 | PIECES
	body.continuous_cd = true
	body.angular_damp = 0.6
	body.physics_material_override = Ground.physics(KINDS[game.world.frails[state["i"]]["kind"]]["of"])
	var stand := Transform3D(from.basis.orthonormalized(), box.get_center())
	body.transform = stand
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
			if real[real.max_axis_index()] < 0.25:
				continue
			var cs := CollisionShape3D.new()
			cs.shape = BoxShape3D.new()
			(cs.shape as BoxShape3D).size = real.max(Vector3.ONE * 0.06)
			cs.transform = Transform3D(m.transform.basis.orthonormalized(), m.transform * own.get_center())
			body.add_child(cs)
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
	while pieces.size() > MOST:
		pieces.pop_front().queue_free()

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
