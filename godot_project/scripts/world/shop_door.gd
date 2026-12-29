extends "res://scripts/interactable.gd"
## The front of a shop, in the opening of 2.2 x 2.4 m that rooms.gd leaves: one leaf between two panes, two leaves, or only a roller shutter.
## Models in tools/blender/indoor.py (shop_...). One walks against a leaf and it swings away, and falls shut by itself.
## The door owns its leaves, its shutter, its lock and the board. systems/closing.gd says what hour it is for the shop.

const Kit := preload("res://scripts/world/kit.gd")
const Indoor := preload("res://scripts/world/indoor.gd")
const Joinery := preload("res://scripts/world/joinery.gd")
const Hinged := preload("res://scripts/world/hinged.gd")

enum {OPEN, CLOSING, CLOSED, FORCED}

signal moved(leaf_opens: bool)
signal rolled(down: bool)
signal rattled

const UP := 2.42  # So high the parts of the shutter gather, inside the wall over the door.
const HOLE := Vector2(0.80, 1.70)
const DOUBLE := ["ward", "class", "station", "masjid", "hall", "gym", "madrasa"]
const ROLLER := ["store", "garage"]
const SHUTTERED := ["shop", "butcher", "tailor", "shoes", "flowers", "barber"]

var shop := ""
var title := ""
var hours: Array = [0, 24]
var room := Rect2()
var never := false  # Never locked: somebody may be in need.
var state := OPEN
var away := false  # The keeper prays: the board is turned, the door stays open.
var leaves: Array[Node3D] = []
var glass: Array[int] = []  # Numbers in world.frails.
var slats: Array[Node3D] = []
var bar: Node3D
var steel: AnimatableBody3D
var drop := 0.0  # The shutter: 0 rolled up, 1 on the ground.
var card: Array[Node3D] = []  # Open, closed.
var side := 0.0  # To which side the leaves stand open: 1 away from the street, -1 towards it, 0 shut.
var empty := 0.0  # Seconds since the last person stood in the way.
var lamp: OmniLight3D
var full := 1.7
var shades: MeshInstance3D  # What shines of the lamps on the ceiling, one piece for the whole room.
var bright: Material
var lit := true
var spill: OmniLight3D
var pool: Decal

static var _soft: GradientTexture2D

func setup(w: Node3D, at: Transform3D, info: Dictionary, wide: float, rect: Rect2, light: OmniLight3D, trim: Color) -> void:
	shop = info["id"]
	title = info["name"]
	place_id = "front_" + shop
	hours = info["hours"]
	never = info["kind"] in ["masjid", "station"] or (float(hours[0]) <= 0.0 and float(hours[1]) >= 24.0)
	room = rect
	lamp = light
	full = light.light_energy
	minor = true
	radius = 1.5
	transform = at
	w.add_child(self)
	var kind: String = info["kind"]
	var steel_tone := trim.lerp(Color("3a3f44"), 0.45)
	if not kind in ROLLER:
		var two: bool = kind in DOUBLE or wide >= 14.0
		var front := "shop_front2" if two else "shop_front"
		Joinery.stamp(w, "%s %s" % [front, steel_tone], at.origin + at.basis * Vector3(0, 0, -0.03) + Vector3(0, 0.301, 0), at.basis.get_euler().y, func(q: Node3D) -> void: Indoor.model(q, front, [steel_tone], Vector3(0, -0.301, 0)))
		for x: float in [-1.0, 1.0]:
			_post(w, at, Vector3(0.07, 2.36, 0.10), Vector3(x * (1.06 if two else 0.535), 1.18, -0.03))
			if not two:
				w.pane(at * Transform3D(Basis(), Vector3(x * 0.80, 1.18, -0.03)), Vector3(0.47, 2.19, 0.02), "shop_" + shop)
		for i in 2 if two else 1:
			_leaf(w, i, two, steel_tone)
	if kind in ROLLER or kind in SHUTTERED:
		_shutter(w, at, Color("a7adb0") if kind in ROLLER else steel_tone.lerp(Color("b9bdbf"), 0.6))
	_light(w, at, wide)
	_roll(0.0)

static func _post(w: Node3D, at: Transform3D, size: Vector3, middle: Vector3) -> void:
	var b := Kit.block(w, size)
	b.transform = at * Transform3D(Basis(), middle)

func _leaf(w: Node3D, i: int, two: bool, tone: Color) -> void:
	var s := -1.0 if i == 0 else 1.0  # The side on which it hangs.
	var leaf := Hinged.new()
	leaf.position = Vector3(s * (1.012 if two else 0.50), 0.0, -0.03)
	add_child(leaf)
	var mid := Vector3(-s * 0.5, 1.187, 0)
	var see := Joinery.stamp(leaf, "shop leaf %s %s" % [tone, s], mid, 0.0, func(q: Node3D) -> void:
		Indoor.model(q, "shop_leaf", [tone], Vector3.ZERO, 0.0, Vector3(-s, 1, 1))
		Indoor.model(q, "shop_closer", [tone], Vector3(0, 1.08, -0.022), PI, Vector3(s, 1, 1)))
	for mi: Node in see.get_children():
		Kit.fade_far(mi as GeometryInstance3D, 95.0, 12.0)
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	body.set_meta("door", true)
	body.position = mid
	for part: Array in [[Vector3(0.10, 2.28, 0.045), Vector3(-0.45, 0, 0)], [Vector3(0.10, 2.28, 0.045), Vector3(0.45, 0, 0)], [Vector3(0.80, 0.42, 0.045), Vector3(0, -0.93, 0)], [Vector3(0.80, 0.16, 0.045), Vector3(0, 1.06, 0)]]:
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = part[0]
		cs.shape = box
		cs.position = part[1]
		body.add_child(cs)
	leaf.add_child(body)
	glass.append(w.frails.size())
	w.pane(Transform3D(Basis(), mid + Vector3(0, 0.13, 0)), Vector3(HOLE.x, HOLE.y, 0.016), "shop_" + shop, leaf)
	w.frails[-1]["body"].set_meta("door", true)
	w.frails[-1]["leaf"] = true
	if i == 0:
		for k in 2:
			var n := Joinery.stamp(leaf, "shop card %d" % k, mid + Vector3(0, 0.62, 0.014), 0.0, func(q: Node3D) -> void: Indoor.model(q, "shop_card", [Color("2f7d4f") if k == 0 else Color("a8362c")]))
			var words := Label3D.new()
			words.text = "OPEN" if k == 0 else "CLOSED"
			words.font_size = 64
			words.pixel_size = 0.00105 if k == 0 else 0.00085
			words.modulate = Color("24523a") if k == 0 else Color("7c2620")
			words.outline_size = 0
			words.position = Vector3(0, -0.17, 0.006)
			n.add_child(words)
			for g: GeometryInstance3D in n.find_children("*", "GeometryInstance3D", true, false):
				Kit.fade_far(g, 22.0, 4.0)
			card.append(n)
	leaves.append(leaf)

func _shutter(w: Node3D, at: Transform3D, tone: Color) -> void:
	Joinery.stamp(w, "shop_rail %s" % tone, at.origin + at.basis * Vector3(0, 0, 0.085) + Vector3(0, 0.301, 0), at.basis.get_euler().y, func(q: Node3D) -> void: Indoor.model(q, "shop_rail", [tone], Vector3(0, -0.301, 0)))
	for k in 3:
		slats.append(Joinery.stamp(self, "shop_slats %s" % tone, Vector3(0, 1, 0.085), 0.0, func(q: Node3D) -> void: Indoor.model(q, "shop_slats", [tone])))
	bar = Joinery.stamp(self, "shop_bar %s" % tone, Vector3(0, 1, 0.085), 0.0, func(q: Node3D) -> void: Indoor.model(q, "shop_bar", [tone]))
	for n: Node3D in slats + [bar]:
		for mi: Node in n.get_children():
			Kit.fade_far(mi as GeometryInstance3D, 130.0, 15.0)
	steel = AnimatableBody3D.new()
	steel.sync_to_physics = false
	steel.set_meta("door", true)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.12, 2.34, 0.04)
	cs.shape = box
	steel.add_child(cs)
	add_child(steel)

## What falls out through the glass onto the pavement: one small lamp close by, and farther off only its picture on the ground.
func _light(w: Node3D, at: Transform3D, wide: float) -> void:
	spill = OmniLight3D.new()
	spill.position = Vector3(0, 1.9, 1.3)
	spill.light_color = Color("ffd9a0")
	spill.light_energy = 0.0
	spill.omni_range = 5.0
	spill.omni_attenuation = 1.4
	spill.light_specular = 0.6
	spill.distance_fade_enabled = true
	spill.distance_fade_begin = 26.0
	spill.distance_fade_length = 8.0
	spill.visible = false
	add_child(spill)
	if _soft == null:
		_soft = GradientTexture2D.new()
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(0.45, 0.45, 0.45, 0.45), Color(0, 0, 0, 0)])
		_soft.gradient = g
		_soft.fill = GradientTexture2D.FILL_RADIAL
		_soft.fill_from = Vector2(0.5, 0.0)
		_soft.fill_to = Vector2(0.5, 1.0)
	pool = Decal.new()
	pool.size = Vector3(minf(wide, 9.0) * 1.15, 1.2, 3.6)
	pool.texture_emission = _soft
	pool.albedo_mix = 0.0
	pool.modulate = Color("ffc27a")
	pool.position = Vector3(0, 0.0, 1.95)
	pool.normal_fade = 0.6  # On the ground only, not up the walls.
	pool.distance_fade_enabled = true
	pool.distance_fade_begin = 110.0
	pool.distance_fade_length = 20.0
	pool.visible = false
	add_child(pool)

# --- Said by closing.gd --------------------------------------------------------

func locked() -> bool:
	return state == CLOSED and not never

## The lamps of the room: out at night their shades are dull like any other thing.
func hang_lamps(all: Array[Node3D]) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array()
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array()
	for n in all:
		for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			var mat := m.material_override as StandardMaterial3D
			if mat == null or not mat.emission_enabled:
				continue
			bright = mat
			var a: Array = m.mesh.get_meta("plain") if m.mesh.has_meta("plain") else Kit.arrays(m.mesh, 0)
			var t := n.transform * m.transform
			arrays[Mesh.ARRAY_VERTEX].append_array(t * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array))
			arrays[Mesh.ARRAY_NORMAL].append_array(Transform3D(t.basis.inverse().transposed(), Vector3.ZERO) * (a[Mesh.ARRAY_NORMAL] as PackedVector3Array))
			m.free()
	if bright == null:
		return
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	shades = MeshInstance3D.new()
	shades.mesh = mesh
	shades.material_override = bright
	shades.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shades.set_meta("keep", true)  # Not melted into the room: it goes off at night.
	Kit.fade_far(shades, 48.0, 10.0)
	all[0].get_parent().add_child(shades)

## 0 to 1: how much of the shop's light is on, and how dark it is outside.
func shine(share: float, night: float) -> void:
	lamp.light_energy = full * share
	if lit != (share > 0.3):
		lit = not lit
		if shades:
			shades.material_override = bright if lit else Kit.mat(Color("cfcbc0"), 0.5)
	var out := share * night if share > 0.4 else 0.0
	spill.light_energy = 1.5 * out
	spill.visible = out > 0.02
	pool.visible = out > 0.02
	pool.emission_energy = 0.55 * out

func turn_board() -> void:
	for k in card.size():
		card[k].visible = (k == 1) == (state >= CLOSED or away)

func prompt() -> String:
	if not locked():
		return ""
	return "Reach in and turn the lock" if gap() else "%s is closed. Opens at %s" % [title, PrayerClock.clock_text(float(hours[0]))]

## Whether the glass of a leaf is out, so that a hand gets to the lock.
func gap() -> bool:
	var w := get_parent()
	return drop < 0.5 and glass.any(func(i: int) -> bool: return not (w.frails[i]["node"] as Node3D).visible)

func inside(p: Vector3) -> bool:
	return room.has_point(Vector2(p.x, p.z)) and p.y < 3.4

# --- Every step while somebody is near -------------------------------------------

## `people`: [place, speed over the ground] of each who is near. A locked door opens from the inside, not from the street.
func attend(people: Array, delta: float) -> void:
	var wants := 0.0
	var fast := 0.0
	var blocked := false
	var corner := false
	for who: Array in people:
		var p := to_local(who[0])
		if absf(p.x) > (1.25 if leaves.size() == 2 else 0.95) or absf(p.y) > 1.6 or absf(p.z) > 4.5:
			continue
		# In the corner behind the open leaf: it shuts at once and lets them out.
		if side != 0.0 and signf(p.z) == -side and (absf(p.x) > 1.05 if leaves.size() == 2 else p.x < -0.5) and absf(p.z) < 1.1:
			corner = true
			continue
		var v: Vector3 = global_basis.inverse() * (who[1] as Vector3)
		var toward := -v.z * signf(p.z)
		var close := absf(p.z) < 0.75
		if absf(p.z) < 0.6:
			blocked = true
		if not close and not (toward > 0.4 and absf(p.z) < 0.55 + toward * 0.38 and absf(v.x) < toward):
			continue
		if locked() and p.z > 0.0 and side == 0.0:
			continue
		wants = signf(p.z)
		fast = maxf(fast, toward)
	if corner and wants == 0.0:
		empty = 1.0
	_leaves_go(wants, fast, delta)
	if corner:
		for l: Node3D in leaves:
			l.pace = 1.0
	var down := locked() and wants == 0.0 and not blocked and side == 0.0 and (drop > 0.0 or _clear())
	_roll_to(1.0 if down else 0.0, delta)

## Nothing lies or stands where the shutter comes down.
func _clear() -> bool:
	if steel == null:
		return true
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.9, 1.9, 0.3)
	q.shape = box
	q.transform = global_transform * Transform3D(Basis(), Vector3(0, 1.1, 0.085))
	return not get_world_3d().direct_space_state.intersect_shape(q, 12).any(func(h: Dictionary) -> bool: return h["collider"] is RigidBody3D or h["collider"] is CharacterBody3D)

func _leaves_go(wants: float, fast: float, delta: float) -> void:
	if leaves.is_empty():
		return
	# On the side to which it stands open one would be pushed behind the leaf by opening it again: it shuts first, then opens the other way.
	if wants != 0.0 and side != 0.0 and wants != side and leaves[0].goal == 0.0 and absf(leaves[0].rotation.y) < 1.1:
		wants = 0.0
		empty = 1.0
	if wants != 0.0:
		empty = 0.0
		if drop > 0.25:  # First the shutter, then the leaf.
			return
		if side == 0.0:
			side = wants
			moved.emit(true)
			for i in leaves.size():
				leaves[i].wide = deg_to_rad(92.0) * side * (1.0 if i == 0 else -1.0)
				leaves[i].pace = clampf(fast * 0.55, 1.0, 3.0)
				leaves[i].swing(1.0)
		else:
			for l: Node3D in leaves:
				if l.goal != l.wide:
					l.pace = 1.0
					l.swing(1.0)
		return
	if side == 0.0:
		return
	empty += delta
	if empty > 0.45:
		var shut := true
		for l: Node3D in leaves:
			if absf(l.rotation.y) > 0.01:
				shut = false
				if l.goal != 0.0 or not l.is_physics_processing():
					l.pace = 0.42  # The closer lets it back slowly.
					l.swing(0.0)
		if shut:
			side = 0.0
			moved.emit(false)

func _roll_to(goal: float, delta: float) -> void:
	if steel == null or drop == goal:
		return
	if drop == 0.0 or drop == 1.0:
		rolled.emit(goal > drop)
	_roll(move_toward(drop, goal, delta / 2.6))

func _roll(to: float) -> void:
	if steel == null:
		return
	drop = to
	var low := lerpf(UP, 0.05, drop)
	for k in slats.size():
		slats[k].position.y = minf(low + k * 0.8, UP)
		slats[k].visible = drop > 0.0
	bar.position.y = low
	steel.position = Vector3(0, low + 1.17, 0.085)

## Out of sight there is nothing to be seen of the way it takes.
func at_once() -> void:
	for l: Node3D in leaves:
		l.goal = 0.0
		l.rotation.y = 0.0
	side = 0.0
	_roll(1.0 if locked() else 0.0)
