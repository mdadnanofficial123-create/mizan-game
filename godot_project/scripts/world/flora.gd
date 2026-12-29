extends RefCounted
## Every plant of the game. The shapes and pictures are modelled in Blender (tools/blender/plants.py), one file for each kind in
## assets/ready/plants, so that each can be swapped for a better one. Every kind has a few forms, and every form a version for
## near, middle and far. The far one is a flat picture that turns to the eye. One gives way to the next dot by dot.

const Kit := preload("res://scripts/world/kit.gd")
const HOME := "res://assets/ready/plants/"
const NEAR := 30.0
const MIDDLE := 62.0
## How many forms each kind has.
const KINDS := {
	"plane": 3, "ficus": 3, "jacaranda": 3, "poplar": 2, "cypress": 3, "olive": 3, "orange": 3, "pome": 3, "palm": 3, "fanpalm": 2,
	"bush": 3, "box": 2, "oleander": 3, "bougain": 2, "rose": 2, "hedge": 2, "grass": 3, "daisy": 2, "dandelion": 2, "marigold": 2, "petunia": 2, "lavender": 2, "tulip": 2,
	"weed": 3, "tallgrass": 2, "reed": 3, "litter": 2, "branch": 2, "wheat": 2, "maize": 2, "sunflower": 2, "cabbage": 2,
	"monstera": 2, "snakeplant": 2, "banana": 2, "fernpot": 2, "figpot": 2,
	"pine": 3, "fir": 3, "oak": 3, "birch": 3, "fern": 2, "hazel": 2, "bramble": 2, "deadtree": 2, "log": 3, "rock": 4,
	"acacia": 3, "tamarisk": 2, "dryshrub": 3, "euphorbia": 2, "pear": 2, "agave": 2, "drygrass": 3}
## The names the city asks for, and what may stand there. A kind that is named twice comes twice as often.
const MIXED := {"": ["plane", "plane", "ficus", "ficus", "jacaranda", "orange", "olive", "poplar", "cypress"], "broad": ["plane", "ficus", "jacaranda"], "tall": ["cypress", "poplar"],
	"palm": ["palm", "palm", "palm", "fanpalm"], "conifer": ["fir", "fir", "pine"], "forest": ["pine", "pine", "oak", "birch", "fir"], "desert": ["acacia", "acacia", "tamarisk"], "bush": ["bush", "bush", "oleander", "box", "bougain", "rose"],
	# By place: a district names its list and gets the trees that belong there.
	"park": ["plane", "plane", "ficus", "jacaranda", "poplar", "cypress", "oak"], "street": ["plane", "ficus", "ficus", "jacaranda", "orange"], "garden": ["olive", "olive", "orange", "pome", "cypress", "jacaranda"],
	"fields": ["poplar", "poplar", "olive", "cypress", "oak"], "marsh": ["poplar", "birch", "tamarisk", "tamarisk"]}
## What bends at your feet, and is not seen from far.
const LOW := ["daisy", "dandelion", "marigold", "petunia", "lavender", "tulip", "weed", "tallgrass", "reed", "litter", "branch", "wheat", "maize", "sunflower", "cabbage", "fern", "drygrass", "rose", "monstera", "snakeplant", "banana", "fernpot", "figpot", "agave", "dryshrub", "bramble"]
## Kinds between a tree and a flower: their levels change sooner.
const SMALL := ["bush", "box", "oleander", "bougain", "hedge", "hazel", "rock", "log", "pear", "euphorbia"]
## Skins that need no picture.
const PLAIN := {"fruit_orange": "e08a1e", "fruit_red": "b5342a", "fruit_date": "a8682a", "fruit_green": "6d8a45", "leaf_core": "3f5c30", "bark_succulent": "6f8f62"}

static var _files := {}
static var _looks := {}
static var _boxes := {}
## What a vehicle breaks: where high plants grow, by the metre, and the bushes, by squares of 4 m. See trample.gd.
static var grown := {}
static var bushes := {}
const BREAKS := ["wheat", "maize", "sunflower", "cabbage", "tulip", "lavender", "marigold", "petunia", "rose", "drygrass", "tallgrass", "fern"]

# --- Putting them into the world ---------------------------------------------

## Stands a tree at a place. The same place always gets the same tree. `kind` is a name from KINDS or MIXED.
static func tree(w: Node3D, pos: Vector3, size: float, kind := "") -> void:
	var luck := RandomNumberGenerator.new()
	luck.seed = hash(Vector2i((Vector2(pos.x, pos.z) * 10.0).round()))
	var choice: Array = MIXED.get(kind, [kind])
	kind = choice[luck.randi() % choice.size()]
	stand(w, pos, kind, luck.randi() % int(KINDS[kind]), Basis(Vector3.UP, luck.randf() * TAU).scaled(Vector3.ONE * size * luck.randf_range(0.9, 1.12)))

## A bush, `size` is half of its width, height and depth. Very small ones are flowers.
static func bush(parent: Node, pos: Vector3, size: Vector3, kind := "bush") -> Node3D:
	var luck := absi(hash(pos.snapped(Vector3.ONE * 0.1)))
	var choice: Array = MIXED.get(kind, [kind])
	if size.y < 0.25 and kind == "bush":
		choice = ["petunia", "marigold", "petunia"]
	kind = choice[luck / 7 % choice.size()]
	var n := fit(parent, pos - Vector3(0, size.y, 0), kind, luck % int(KINDS[kind]), Vector3(maxf(size.x, size.z), size.y, maxf(size.x, size.z)) * 2.16, pos.x * 3.7 + pos.z)
	Kit.take()
	(bushes.get_or_add(Vector2i(floori(pos.x / 4.0), floori(pos.z / 4.0)), []) as Array).append({"node": n, "wide": maxf(size.x, size.z) * 2.0, "high": size.y * 2.0})
	Kit.lock.unlock()
	return n

## A plant of exactly this width, height and depth.
static func fit(parent: Node, pos: Vector3, kind: String, form: int, room: Vector3, yaw := 0.0) -> Node3D:
	Kit.take()
	var it := _safe_fit(parent, pos, kind, form, room, yaw)
	Kit.lock.unlock()
	return it

static func _safe_fit(parent: Node, pos: Vector3, kind: String, form: int, room: Vector3, yaw := 0.0) -> Node3D:
	meshes(kind)
	var box: AABB = _boxes[kind][form]
	var wide := maxf(box.size.x, box.size.z)
	return stand(parent, pos, kind, form, Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(room.x / wide, room.y / box.end.y, room.z / wide)))

static func stand(parent: Node, pos: Vector3, kind: String, form: int, turn: Basis) -> Node3D:
	Kit.take()
	var it := _safe_stand(parent, pos, kind, form, turn)
	Kit.lock.unlock()
	return it

static func _safe_stand(parent: Node, pos: Vector3, kind: String, form: int, turn: Basis) -> Node3D:
	var forms: Array = meshes(kind)
	var group := Node3D.new()
	group.position = pos
	parent.add_child(group)
	var all: Array = forms[form]
	for lod in all.size():
		var mi := MeshInstance3D.new()
		mi.mesh = all[lod]
		mi.basis = turn
		mi.set_meta("keep", true)
		_range(mi, kind, lod, all.size(), (_boxes[kind][form] as AABB).size.length() * turn.get_scale().y * 0.6)
		if lod == 2:  # A square that turns needs room on all sides.
			var half: float = mi.mesh.get_aabb().size.x / 2.0
			mi.custom_aabb = AABB(Vector3(-half, mi.mesh.get_aabb().position.y, -half), Vector3.ONE * half * 2.0)
		group.add_child(mi)
	return group

## Many of one kind at once, for beds, rows and undergrowth. Drawn in patches of `patch` metres.
static func many(parent: Node, kind: String, places: Array[Transform3D], patch := 14.0) -> void:
	var piles := {}
	if BREAKS.has(kind):
		Kit.take()
		for t in places:
			grown[Vector2i(floori(t.origin.x), floori(t.origin.z))] = kind
		Kit.lock.unlock()
	for t in places:
		var form := absi(hash(Vector2i((Vector2(t.origin.x, t.origin.z) * 20.0).round()))) % int(KINDS[kind])
		(piles.get_or_add(Vector3i(floori(t.origin.x / patch), form, floori(t.origin.z / patch)), []) as Array).append(t)
	for key: Vector3i in piles:
		var pile: Array = piles[key]
		var all: Array = meshes(kind)[key.y]
		var mid := Vector3((key.x + 0.5) * patch, (pile[0] as Transform3D).origin.y, (key.z + 0.5) * patch)
		for lod in all.size():
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = all[lod]
			mm.instance_count = pile.size()
			for i in pile.size():
				mm.set_instance_transform(i, Transform3D((pile[i] as Transform3D).basis, (pile[i] as Transform3D).origin - mid))
			if lod == 2:
				var high: float = (all[2] as Mesh).get_aabb().size.y * 1.3
				mm.custom_aabb = AABB(Vector3(-patch / 2.0 - high, -high / 2.0, -patch / 2.0 - high), Vector3(patch + high * 2.0, high * 2.0, patch + high * 2.0))
			var n := MultiMeshInstance3D.new()
			n.multimesh = mm
			n.position = mid
			n.set_meta("keep", true)
			_range(n, kind, lod, all.size(), patch * 0.75)
			if lod == 1 or kind == "litter":
				n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(n)

## Where the levels of a kind change: end of the near one, end of the middle one, and the end of all.
static func reach(kind: String) -> Vector3:
	if kind in ["wheat", "maize", "sunflower", "reed"]:  # Whole fields: they must not end in front of you.
		return Vector3(16.0, 140.0, 140.0)
	if LOW.has(kind):
		return Vector3(14.0, 44.0, 44.0)
	return Vector3(16.0, 38.0, 230.0) if SMALL.has(kind) else Vector3(NEAR, MIDDLE, 0.0)

## `spare`: how far the middle of the thing can be from the plants on it.
static func _range(n: GeometryInstance3D, kind: String, lod: int, levels: int, spare: float) -> void:
	var r := reach(kind)
	var from: float = [0.0, r.x, r.y][lod]
	var to: float = r.z if lod == levels - 1 else [r.x, r.y, r.z][lod]
	# The shader does the change itself, dot by dot. These only leave out what is not seen at all.
	n.visibility_range_begin = maxf(0.0, from - 3.0 - spare) if from > 0.0 else 0.0
	n.visibility_range_end = to + 3.0 + spare if to > 0.0 else 0.0

## Takes the wind away from a plant that stands in a room.
static func still(plant: Node3D) -> void:
	for mi: MeshInstance3D in plant.get_children():
		for i in mi.mesh.get_surface_count():
			var from := mi.mesh.surface_get_material(i) as ShaderMaterial
			if from == null:
				continue
			if not _looks.has(from):
				var m := from.duplicate() as ShaderMaterial
				m.set_shader_parameter("calm", 0.0)
				_looks[from] = m
			mi.set_surface_override_material(i, _looks[from])

# --- Shapes and pictures -----------------------------------------------------

## All forms of a kind: [[near, middle, far], ...]. Low plants have no far one.
static var _known := {}  # What the main thread has asked for before: it need not wait for the lock again.

static func meshes(kind: String) -> Array:
	var main := not Kit.aside()
	if main and _known.has(kind):
		return _known[kind]
	Kit.take()
	var it := _safe_meshes(kind)
	Kit.lock.unlock()
	if main:
		_known[kind] = it
	return it

static func _safe_meshes(kind: String) -> Array:
	if not _files.has(kind):
		var forms := []
		var boxes := []
		var file := (load(HOME + kind + ".glb") as PackedScene).instantiate()
		for f in int(KINDS[kind]):
			var levels := []
			for id: String in ["near", "mid", "far"]:
				var mi := file.get_node_or_null("%s_%s" % ["abcd"[f], id]) as MeshInstance3D
				if mi == null:
					continue
				for i in mi.mesh.get_surface_count():
					mi.mesh.surface_set_material(i, _look(kind, mi.mesh.surface_get_material(i).resource_name, levels.size()))
				levels.append(mi.mesh)
			forms.append(levels)
			boxes.append((levels[0] as Mesh).get_aabb())
		file.free()
		_boxes[kind] = boxes
		_files[kind] = forms
	return _files[kind]

static func _look(kind: String, picture: String, lod: int) -> ShaderMaterial:
	Kit.take()
	var it := _safe_look(kind, picture, lod)
	Kit.lock.unlock()
	return it

static func _safe_look(kind: String, picture: String, lod: int) -> ShaderMaterial:
	var r := reach(kind)
	var span := Vector2([0.0, r.x, r.y][lod], [r.x, r.y, r.z][lod])
	if lod == 1 and not LOW.has(kind) and not ResourceLoader.exists(HOME + kind + "_far.webp"):
		span.y = r.z
	var low := 1.0 if LOW.has(kind) else 0.0
	var key := "%s|%s|%s" % [picture if picture != "far" else kind, span, low]
	if not _looks.has(key):
		var m := ShaderMaterial.new()
		var file := HOME + (kind + "_far" if picture == "far" else picture)
		if picture == "far":
			m.shader = load("res://assets/shaders/far.gdshader")
			m.set_shader_parameter("rows", float(KINDS[kind]) * 3.0)
		else:
			m.shader = load("res://assets/shaders/%s.gdshader" % ("leaves" if picture.begins_with("leaf") else "bark"))
		if picture == "grass":  # Its own shader is put on by nature.gd.
			pass
		elif PLAIN.has(picture):
			m.set_shader_parameter("tint", Color(PLAIN[picture]))
			if not picture.begins_with("leaf"):
				m.set_shader_parameter("shine", 1.0)
		else:
			m.set_shader_parameter("bark" if picture.begins_with("bark") else "leaf", load(file + ".webp"))
			m.set_shader_parameter("bumps", load(file + "_n.webp"))
		if picture.begins_with("leaf_fallen"):  # They lie flat in the full sun, and would glow.
			m.set_shader_parameter("tint", Color(0.52, 0.56, 0.68))
		elif picture == "leaf_drygrass":
			m.set_shader_parameter("tint", Color(0.72, 0.80, 1.0))
		m.set_shader_parameter("span", span)
		m.set_shader_parameter("band", 3.0)
		m.set_shader_parameter("low", low)
		_looks[key] = m
	return _looks[key]

## The solid outside of one stone, as it was turned and stretched.
static func hull(group: Node3D) -> void:
	for mi in group.get_children():
		if mi is MeshInstance3D:
			var points := PackedVector3Array()
			for v in Kit.real(mi.mesh).get_faces():
				points.append(mi.transform * v)
			var body := StaticBody3D.new()
			var cs := CollisionShape3D.new()
			cs.shape = ConvexPolygonShape3D.new()
			(cs.shape as ConvexPolygonShape3D).points = points
			body.add_child(cs)
			group.add_child(body)
			return
