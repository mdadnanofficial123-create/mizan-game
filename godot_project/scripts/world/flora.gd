extends RefCounted
## Trees, palms, firs and bushes. Trunks fork into branches and twigs, and the twigs carry cards with single leaves on them.
## A few of each kind are grown once and used everywhere, turned and scaled. Each has three versions for near, middle and far.

const Kit := preload("res://scripts/world/kit.gd")
const NEAR := 34.0
const MIDDLE := 85.0
## leaf picture, tint, forms, height in metres
const KINDS := {"broad": ["leaf_broad", "ffffff", 4, 6.2], "olive": ["leaf_olive", "f2f4ea", 2, 5.0], "tall": ["leaf_broad", "d6e8cc", 2, 9.0], "palm": ["leaf_palm", "ffffff", 3, 7.6], "fir": ["leaf_fir", "ffffff", 3, 8.0], "bush": ["leaf_bush", "ffffff", 3, 1.0]}

static var _grown := {}
static var _looks := {}

var wood := []
var leaves := []
var anchors: Array[Dictionary] = []  # Where twigs with leaves sit: {at, way, size}
var middle := Vector3.ZERO
var rng := RandomNumberGenerator.new()

# --- Putting them into the world ---------------------------------------------

## Stands a tree at a place. The same place always gets the same tree.
static func tree(w: Node3D, pos: Vector3, size: float, kind := "") -> void:
	var luck := RandomNumberGenerator.new()
	luck.seed = hash(Vector2i((Vector2(pos.x, pos.z) * 10.0).round()))
	if kind == "":
		kind = ["broad", "broad", "broad", "tall", "olive"][luck.randi() % 5]
	stand(w, pos, kind, luck.randi() % int(KINDS[kind][2]), Basis(Vector3.UP, luck.randf() * TAU).scaled(Vector3.ONE * size * luck.randf_range(0.9, 1.12)))

## A bush, `size` is half of its width, height and depth.
static func bush(parent: Node, pos: Vector3, size: Vector3) -> Node3D:
	return stand(parent, pos - Vector3(0, size.y, 0), "bush", absi(hash(pos.snapped(Vector3.ONE * 0.1))) % 3, Basis(Vector3.UP, pos.x * 3.7 + pos.z).scaled(Vector3(maxf(size.x, size.z), size.y * 2.0, maxf(size.x, size.z)) * 1.08))

static func stand(parent: Node, pos: Vector3, kind: String, form: int, turn: Basis) -> Node3D:
	Kit.lock.lock()
	var it := _safe_stand(parent, pos, kind, form, turn)
	Kit.lock.unlock()
	return it

static func _safe_stand(parent: Node, pos: Vector3, kind: String, form: int, turn: Basis) -> Node3D:
	var key := "%s%d" % [kind, form]
	if not _grown.has(key):
		_grown[key] = _grow(kind, form)
	var group := Node3D.new()
	group.position = pos
	parent.add_child(group)
	var small := 0.45 if kind == "bush" else 1.0
	for lod in 3:
		var mi := MeshInstance3D.new()
		mi.mesh = _grown[key][lod]
		mi.basis = turn
		mi.set_meta("keep", true)
		mi.visibility_range_begin = [0.0, NEAR, MIDDLE][lod] * small
		mi.visibility_range_end = ([NEAR, MIDDLE, 0.0 if kind != "bush" else 420.0][lod]) * small
		mi.visibility_range_begin_margin = 1.5 if lod > 0 else 0.0
		mi.visibility_range_end_margin = 1.5 if lod < 2 else 0.0
		if lod == 2:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		group.add_child(mi)
	return group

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

static func _look(kind: String) -> ShaderMaterial:
	Kit.lock.lock()
	var it := _safe_look(kind)
	Kit.lock.unlock()
	return it

static func _safe_look(kind: String) -> ShaderMaterial:
	if not _looks.has(kind):
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/leaves.gdshader")
		m.set_shader_parameter("leaf", load("res://assets/textures/%s.png" % KINDS[kind][0]))
		m.set_shader_parameter("tint", Color(KINDS[kind][1]))
		_looks[kind] = m
	return _looks[kind]

static func _bark(kind: String) -> ShaderMaterial:
	Kit.lock.lock()
	var it := _safe_bark(kind)
	Kit.lock.unlock()
	return it

static func _safe_bark(kind: String) -> ShaderMaterial:
	var key := "bark_" + ("palm" if kind == "palm" else ("olive" if kind == "olive" else "wood"))
	if not _looks.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/bark.gdshader")
		m.set_shader_parameter("skins", Kit.skins())
		m.set_shader_parameter("tint", {"bark_palm": Color("84705a"), "bark_olive": Color("857b6c"), "bark_wood": Color("77614b")}[key])
		_looks[key] = m
	return _looks[key]

# --- Growing -----------------------------------------------------------------

static func _grow(kind: String, form: int) -> Array:
	var out := []
	for lod in 3:
		var f: RefCounted = load("res://scripts/world/flora.gd").new()
		out.append(f.grow(kind, form, lod))
	return out

func grow(kind: String, form: int, lod: int) -> ArrayMesh:
	rng.seed = hash("%s %d" % [kind, form])
	for list: Array in [wood, leaves]:
		list.append_array([PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedColorArray(), PackedInt32Array()])
	match kind:
		"palm": _palm(lod)
		"fir": _fir(lod)
		"bush": _bush(lod)
		_: _broad(kind, lod)
	var mesh := ArrayMesh.new()
	for pair: Array in [[wood, _bark(kind)], [leaves, _look(kind)]]:
		if pair[0][0].size() == 0:
			continue
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = pair[0][0]
		a[Mesh.ARRAY_NORMAL] = pair[0][1]
		a[Mesh.ARRAY_TEX_UV] = pair[0][2]
		a[Mesh.ARRAY_COLOR] = pair[0][3]
		a[Mesh.ARRAY_INDEX] = pair[0][4]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		mesh.surface_set_material(mesh.get_surface_count() - 1, pair[1])
	return mesh

## A round branch through these points, thinner towards the end.
func _tube(points: Array, radii: Array, sides: int, shade := 1.0) -> void:
	var first: int = wood[0].size()
	var along := 0.0
	var right := Vector3.RIGHT
	for i in points.size():
		var p: Vector3 = points[i]
		var way: Vector3 = ((points[mini(i + 1, points.size() - 1)] as Vector3) - (points[maxi(i - 1, 0)] as Vector3)).normalized()
		right = (right - way * right.dot(way)).normalized() if absf(right.dot(way)) < 0.95 else way.cross(Vector3.FORWARD).normalized()
		var up := way.cross(right)
		if i > 0:
			along += p.distance_to(points[i - 1])
		for s in sides + 1:
			var a := TAU * s / sides
			var n := right * cos(a) + up * sin(a)
			wood[0].append(p + n * float(radii[i]))
			wood[1].append(n)
			wood[2].append(Vector2(along * 0.85, float(s) / sides * maxf(1.0, roundf(float(radii[0]) * 7.0))))
			wood[3].append(Color(shade, shade, shade))
	for i in points.size() - 1:
		for s in sides:
			var a := first + i * (sides + 1) + s
			var b := a + sides + 1
			wood[4].append_array([a, a + 1, b, a + 1, b + 1, b])

## Grows a branch, and more from its sides and end.
func _branch(at: Vector3, way: Vector3, length: float, thick: float, depth: int, lod: int, up: float) -> void:
	var points := [at]
	var radii := [thick * (1.7 if depth == 0 else 1.0)]
	var steps := 6 if depth == 0 else 4
	var p := at
	for i in steps:
		way = (way + Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.6, 0.6), rng.randf_range(-1, 1)) * (0.09 if depth == 0 else 0.20) + Vector3.UP * up * 0.12).normalized()
		p += way * length / steps
		points.append(p)
		radii.append(thick * lerpf(1.0, 0.55, float(i + 1) / steps) * (1.12 if depth == 0 and i == 0 else 1.0))
	if depth < [4, 3, 2][lod]:
		_tube(points, radii, maxi(3, [11, 7, 5][lod] - depth * 2), 1.0 - 0.10 * depth)
	if depth >= 2:
		for i in range(1, points.size()):
			for k in 2:
				anchors.append({"at": points[i], "way": (way + Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.5, 0.7), rng.randf_range(-1, 1)) * 0.95).normalized()})
	if depth >= 3:
		return
	var count: int = [5, 3, 3][depth]
	var turn := rng.randf() * TAU
	for i in count:
		var t := 1.0 if i == 0 else rng.randf_range(0.55 if depth == 0 else 0.35, 0.95)
		var k := clampi(int(t * steps), 1, steps)
		var side := way.cross(Vector3.RIGHT if absf(way.x) < 0.8 else Vector3.FORWARD).normalized().rotated(way, turn + i * 2.4)
		var lean := 0.25 if i == 0 and depth == 0 else rng.randf_range(0.65, 1.0)
		_branch(points[k], (way * (1.0 - lean * 0.45) + side * lean).normalized(), length * rng.randf_range(0.58, 0.78) * (1.0 if depth > 0 else 0.86), float(radii[k]) * (0.78 if i == 0 else 0.6), depth + 1, lod, up)

func _broad(kind: String, lod: int) -> void:
	var tall: float = KINDS[kind][3]
	var trunk: float = tall * {"broad": 0.36, "olive": 0.32, "tall": 0.34}[kind]
	_branch(Vector3(0, -0.15, 0), Vector3(rng.randf_range(-0.05, 0.05), 1, rng.randf_range(-0.05, 0.05)).normalized(), trunk, {"broad": 0.15, "olive": 0.19, "tall": 0.17}[kind], 0, lod, {"broad": 0.75, "olive": 1.0, "tall": 2.4}[kind])
	if lod == 0:  # Roots that show at the foot.
		for i in 5:
			var a := TAU * i / 5.0 + rng.randf() * 0.6
			var out := Vector3(cos(a), 0, sin(a))
			_tube([Vector3(0, 0.30, 0) + out * 0.10, Vector3(0, 0.08, 0) + out * 0.26, Vector3(0, -0.06, 0) + out * 0.46], [0.09, 0.07, 0.02], 6)
	# Fits the crown to the wanted height, so that all grow to about the same size.
	var high := 0.0
	for a in anchors:
		middle += a["at"]
		high = maxf(high, a["at"].y)
	middle /= maxf(1.0, anchors.size())
	var reach := 0.1
	for a in anchors:
		reach = maxf(reach, a["at"].distance_to(middle))
	var step: int = [1, 3, 8][lod]
	var size: float = {"broad": 0.86, "olive": 0.72, "tall": 0.9}[kind] * [1.0, 1.55, 2.4][lod]
	for i in range(0, anchors.size(), step):
		var a: Dictionary = anchors[i]
		_card(a["at"], (a["way"] + (a["at"] - middle).normalized() * 0.7).normalized(), size * rng.randf_range(0.85, 1.2), reach, lod)

## One twig: a bent card that starts at `at` and points along `way`.
func _card(at: Vector3, way: Vector3, size: float, reach: float, lod: int) -> void:
	var side := way.cross(Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()).normalized()
	if side.length() < 0.5:
		side = way.cross(Vector3.RIGHT).normalized()
	var out := ((at + way * size * 0.5) - middle)
	var light := clampf(0.42 + 0.62 * out.length() / reach + 0.16 * out.normalized().y, 0.38, 1.08)
	var n := (out.normalized() * 0.9 + Vector3(0, 0.35, 0) + side.cross(way) * 0.25).normalized()
	var rows := 2 if lod == 0 else 1
	var first: int = leaves[0].size()
	for r in rows + 1:
		var t := float(r) / rows
		var p := at + way * size * t - Vector3(0, 0.16 * size * t * t, 0)
		for s: float in [-0.5, 0.5]:
			leaves[0].append(p + side * s * size)
			leaves[1].append((n + side * s * 0.5).normalized())
			leaves[2].append(Vector2(0.5 + s, 1.0 - t))
			leaves[3].append(Color(light, t, 0))
	for r in rows:
		var a := first + r * 2
		leaves[4].append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])

func _palm(lod: int) -> void:
	var tall := 5.6 + rng.randf_range(-0.7, 0.9)
	var lean := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * 0.55
	var points := []
	var radii := []
	var rings: int = [26, 8, 3][lod]
	for i in rings + 1:
		var t := float(i) / rings
		points.append(Vector3(0, -0.1 + tall * t, 0) + lean * t * t)
		radii.append((0.17 + 0.09 * pow(1.0 - t, 4.0)) * (1.0 + (0.11 if lod == 0 and i % 2 == 0 else 0.0)) * (1.0 + 0.35 * smoothstep(0.93, 1.0, t)))
	_tube(points, radii, [12, 7, 5][lod])
	var top: Vector3 = points[-1]
	middle = top - Vector3(0, 0.8, 0)
	var count: int = [34, 22, 13][lod]
	for i in count:
		var k := float(i) / count
		var a := i * 2.39996
		var rise := lerpf(1.25, -0.55, pow(k, 0.85))
		var way := Vector3(cos(a) * cos(rise), sin(rise), sin(a) * cos(rise))
		_frond(top, way, rng.randf_range(2.2, 2.7), [7, 4, 2][lod], (1.0 if k < 0.85 else 0.62) * rng.randf_range(0.85, 1.05), [0.95, 1.25, 1.7][lod])
	if lod < 2:  # Bunches of dates.
		for i in 5:
			var a := i * 1.3 + 0.5
			var hang := top + Vector3(cos(a) * 0.5, -0.45, sin(a) * 0.5)
			_tube([top, top + Vector3(cos(a) * 0.42, 0.0, sin(a) * 0.42), hang], [0.02, 0.018, 0.012], 4)
			for j in 9 if lod == 0 else 3:
				var q := hang + Vector3(rng.randf_range(-0.11, 0.11), -0.05 - j * 0.05 if lod == 0 else -0.05 - j * 0.15, rng.randf_range(-0.11, 0.11))
				_tube([q + Vector3(0, 0.035, 0), q, q - Vector3(0, 0.045, 0)], [0.01, 0.05 if lod == 0 else 0.10, 0.01], 5, 1.25)

func _frond(at: Vector3, way: Vector3, length: float, rows: int, light: float, wide: float, tilt := 0.0) -> void:
	var side := way.cross(Vector3.UP).normalized()
	if side.length() < 0.5:
		side = Vector3.RIGHT
	side = side.rotated(way.normalized(), tilt)
	var first: int = leaves[0].size()
	var p := at
	var step := length / rows
	for r in rows + 1:
		var t := float(r) / rows
		var up := side.cross(way).normalized()
		for s: float in [-0.5, 0.0, 0.5]:  # Two halves, folded like an open book.
			leaves[0].append(p + side * s * wide - up * absf(s) * 0.34 * wide)
			leaves[1].append((up + side * s * 0.8 + Vector3(0, 0.3, 0)).normalized())
			leaves[2].append(Vector2(0.5 + s, 1.0 - t))
			leaves[3].append(Color(light * lerpf(0.72, 1.05, t), t, 0))
		way = (way + Vector3(0, -0.42 * step * (0.35 + t), 0)).normalized()
		p += way * step
	for r in rows:
		for h in 2:
			var a := first + r * 3 + h
			leaves[4].append_array([a, a + 1, a + 3, a + 1, a + 4, a + 3])

func _fir(lod: int) -> void:
	var tall := 7.6 + rng.randf_range(-0.8, 0.8)
	_tube([Vector3(0, -0.1, 0), Vector3(0, 0.4, 0), Vector3(0, tall * 0.5, 0), Vector3(0, tall * 0.97, 0)], [0.24, 0.17, 0.10, 0.015], [10, 6, 4][lod])
	var levels: int = [23, 12, 6][lod]
	for i in levels:
		var t := float(i) / levels
		var y := tall * lerpf(0.13, 0.96, t)
		var length := lerpf(1.95, 0.35, pow(t, 0.9)) * rng.randf_range(0.80, 1.14)
		var count: int = [7, 6, 5][lod]
		for k in count:
			var a := TAU * k / count + i * 0.7 + rng.randf_range(-0.15, 0.15)
			var way := Vector3(cos(a), lerpf(-0.10, 0.55, t), sin(a)).normalized()
			middle = Vector3(0, y - 0.8, 0)
			_frond(Vector3(0, y, 0), way, length, 3 if lod == 0 else 1, rng.randf_range(0.78, 1.0), length * [0.78, 0.95, 1.35][lod], (0.5 if lod == 0 else 0.95) * (1.0 if (k + i) % 2 == 0 else -1.0))

func _bush(lod: int) -> void:
	middle = Vector3(0, 0.32, 0)
	# A dark core, so that nobody looks through it.
	var profile := []
	var radii := []
	for i in 6:
		var a := PI * i / 5.0
		profile.append(Vector3(0, 0.46 - cos(a) * 0.40, 0))
		radii.append(maxf(0.02, sin(a) * 0.56))
	_tube(profile, radii, [9, 7, 6][lod], 0.35)
	var count: int = [190, 64, 24][lod]
	for i in count:
		var y := 1.0 - 1.75 * (i + 0.5) / count
		var a := i * 2.39996
		var flat := sqrt(maxf(0.0, 1.0 - y * y))
		var out := Vector3(cos(a) * flat, y, sin(a) * flat)
		var at := Vector3(0, 0.46, 0) + out * Vector3(0.62, 0.34, 0.62) * rng.randf_range(0.85, 1.05)
		_card(at, (out + Vector3(rng.randf_range(-1, 1), rng.randf_range(0.0, 1.0), rng.randf_range(-1, 1)) * 0.6).normalized(), [0.42, 0.62, 0.95][lod] * rng.randf_range(0.85, 1.15), 0.9, maxi(lod, 1))
