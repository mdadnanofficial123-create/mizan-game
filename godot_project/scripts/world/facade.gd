extends RefCounted
## The fronts of the buildings: windows with frames, sills and shutters, ledges, cornices, corner stones, pipes and coolers.
## Windows of one style are one mesh, drawn many times. The glass is drawn at any distance, the frame round it close by.

const Kit := preload("res://scripts/world/kit.gd")
const W := 1.4  # The opening
const H := 1.5
const NEAR := 42.0  # Up to here with soft edges, slats and bars. Then a plain version.
const FAR := 130.0
enum {MODERN, CLASSIC, SHUTTERS, ARCHED, GRILLE}

static var _units := {}
static var _plain := false

## The same house always has the same windows.
static func style_for(c: Vector3) -> int:
	if c.x < -86.0 and c.z < -80.0:
		return [ARCHED, SHUTTERS, ARCHED, GRILLE][absi(hash(Vector2i(c.x, c.z))) % 4]
	return [MODERN, CLASSIC, SHUTTERS, MODERN, GRILLE, CLASSIC][absi(hash(Vector2i(c.x, c.z))) % 6]

static func trim_of(tone: Color) -> Color:
	return tone.lerp(Color("f4eee2"), 0.55) if tone.v < 0.85 else tone.darkened(0.12)

# --- Windows -----------------------------------------------------------------

static func windows(w: Node3D, panes: Array, looks: Array) -> void:
	var glass := {}
	var frames := {}
	var extras := {}
	for i in panes.size():
		var t: Transform3D = panes[i]
		var look: Array = looks[i]
		var luck := absi(hash(t.origin.snapped(Vector3.ONE * 0.1)))
		(glass.get_or_add(Vector2i(floori(t.origin.x / 90.0), floori(t.origin.z / 90.0)) if w.wide else Vector2i.ZERO, []) as Array).append(t)
		if not look[2]:
			continue
		var tile := Vector2i(floori(t.origin.x / 26.0), floori(t.origin.z / 26.0))
		(frames.get_or_add([tile, look[0]], []) as Array).append([t, trim_of(look[1])])
		if t.origin.y > 3.0 and luck % 9 == 0:
			(extras.get_or_add([tile, "cooler"], []) as Array).append([t.translated_local(Vector3(0.1, -1.22, 0.26)), Color.WHITE])
		elif t.origin.y > 3.0 and luck % 9 == 1:
			(extras.get_or_add([tile, "flowers"], []) as Array).append([t.translated_local(Vector3(0, -0.70, 0.27)), Color.WHITE])
	var pane := BoxMesh.new()
	pane.size = Vector3(W, H, 0.05)
	for key: Vector2i in glass:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = pane
		mm.instance_count = glass[key].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i, glass[key][i])
			mm.set_instance_custom_data(i, Color(w.rng.randf(), 0, 0))
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.material_override = Kit.window_mat()
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		w.add_child(node)
	for set_: Array in [[frames, 0.0, NEAR, false], [frames, NEAR, FAR, true], [extras, 0.0, 26.0, false], [extras, 26.0, 90.0, true]]:
		for key: Array in set_[0]:
			var list: Array = set_[0][key]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = unit(key[1], set_[3])
			mm.instance_count = list.size()
			for i in list.size():
				mm.set_instance_transform(i, list[i][0])
				mm.set_instance_color(i, list[i][1])
			var node := MultiMeshInstance3D.new()
			node.multimesh = mm
			node.material_override = Kit.painted(0.8)
			node.visibility_range_begin = set_[1]
			node.visibility_range_begin_margin = 2.0 if set_[1] > 0.0 else 0.0
			node.visibility_range_end = set_[2]
			node.visibility_range_end_margin = 20.0 if set_[3] else 2.0
			if set_[3]:
				node.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			if set_[3]:
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			w.add_child(node)

## One window without its glass. White parts take the colour of the house, the others keep their own.
static func unit(style: Variant, plain := false) -> ArrayMesh:
	var name_ := "%s%s" % [style, plain]
	if not _units.has(name_):
		_plain = plain
		var b := Node3D.new()
		var trim := Color.WHITE
		match style:
			MODERN:
				_ring(b, 0.05, 0.13, trim, 1)
				_part(b, Vector3(W + 0.24, 0.05, 0.20), Vector3(0, -H / 2 - 0.055, 0.09), trim, 1)
				_frame(b, Color("4a5056"), [0.18], [])
			CLASSIC:
				_ring(b, 0.13, 0.12, trim, 1)
				_part(b, Vector3(W + 0.46, 0.09, 0.24), Vector3(0, H / 2 + 0.20, 0.10), trim, 1)
				_part(b, Vector3(W + 0.36, 0.06, 0.18), Vector3(0, H / 2 + 0.13, 0.08), trim, 1)
				_part(b, Vector3(0.18, 0.26, 0.17), Vector3(0, H / 2 + 0.10, 0.09), trim, 1)
				_part(b, Vector3(W + 0.42, 0.08, 0.26), Vector3(0, -H / 2 - 0.10, 0.11), trim, 1)
				for x: float in [-0.62, 0.62]:
					_part(b, Vector3(0.12, 0.17, 0.15), Vector3(x, -H / 2 - 0.22, 0.06), trim, 1)
				_frame(b, Color("e4e0d6"), [0.0], [0.28])
			SHUTTERS:
				_ring(b, 0.08, 0.10, trim, 1)
				_part(b, Vector3(W + 0.30, 0.07, 0.24), Vector3(0, -H / 2 - 0.07, 0.10), trim, 1)
				_frame(b, Color("dcd6c8"), [0.0], [-0.25, 0.25])
				var paint := Color("5d8577")
				for s: float in [-1.0, 1.0]:
					var x := s * (W / 2 + 0.33)
					for e: float in [-0.21, 0.21]:
						_part(b, Vector3(0.06, H, 0.045), Vector3(x + e, 0, 0.07), paint, 0)
					for y: float in [-H / 2 + 0.04, 0.0, H / 2 - 0.04]:
						_part(b, Vector3(0.38, 0.08, 0.045), Vector3(x, y, 0.07), paint, 0)
					if plain:
						_part(b, Vector3(0.38, H, 0.03), Vector3(x, 0, 0.055), paint, 0)
						continue
					for i in 16:
						var y := -H / 2 + 0.13 + i * 0.083
						if absf(y) > 0.05:
							_part(b, Vector3(0.37, 0.012, 0.055), Vector3(x, y, 0.06), paint, 0, 0.6)
			ARCHED:
				_ring(b, 0.12, 0.13, trim, 1, false)
				_part(b, Vector3(W + 0.40, 0.09, 0.26), Vector3(0, -H / 2 - 0.09, 0.11), trim, 1)
				# A pointed arch of single stones above the opening.
				var last := Vector2.ZERO
				for i in 13:
					var k := i / 12.0 * 2.0 - 1.0
					var p := Vector2(k * (W / 2 + 0.06), H / 2 + 0.02 + 0.46 * pow(1.0 - pow(absf(k), 1.9), 0.75))
					if i > 0:
						var m := (p + last) / 2.0
						var stone := _part(b, Vector3(p.distance_to(last) - 0.008, 0.16, 0.14 if i % 2 == 0 else 0.12), Vector3(m.x, m.y + 0.03, 0.05), trim, 1)
						stone.rotation.z = (p - last).angle()
					last = p
				var fan := PackedVector2Array([Vector2(-W / 2, H / 2)])
				for i in 13:
					var k := i / 12.0 * 2.0 - 1.0
					fan.append(Vector2(k * W / 2, H / 2 + 0.01 + 0.44 * pow(1.0 - pow(absf(k), 1.9), 0.75)))
				fan.append(Vector2(W / 2, H / 2))
				_tag(Kit.put(b, Kit.extrude(fan, 0.05), null, Vector3(0, 0, 0.02)), Color("49606e"), 0)
				for i in 5 if not plain else 0:
					var a := PI * (i + 1) / 6.0
					_tag(Kit.limb(b, Vector3(0, H / 2, 0.06), Vector3(cos(a) * 0.55, H / 2 + sin(a) * 0.36, 0.06), 0.014, 0.014, null, 4), Color("8a6748"), 0)
				_frame(b, Color("8a6748"), [0.0], [-0.02])
			GRILLE:
				_ring(b, 0.10, 0.11, trim, 1)
				_part(b, Vector3(W + 0.34, 0.08, 0.28), Vector3(0, -H / 2 - 0.08, 0.12), trim, 1)
				_frame(b, Color("e4e0d6"), [0.0], [])
				var iron := Color("33383c")
				for i in 9 if not plain else 0:
					_tag(Kit.limb(b, Vector3(-W / 2 + 0.06 + i * 0.16, -H / 2, 0.22), Vector3(-W / 2 + 0.06 + i * 0.16, -H / 2 + 0.72, 0.22), 0.009, 0.009, null, 4), iron, 0)
				for y: float in [0.05, 0.62, 0.72]:
					_part(b, Vector3(W + 0.06, 0.03, 0.03), Vector3(0, -H / 2 + y, 0.22), iron, 0)
				for x: float in [-W / 2, W / 2]:
					_part(b, Vector3(0.03, 0.03, 0.2), Vector3(x, -H / 2 + 0.72, 0.12), iron, 0)
			"cooler":
				if plain:
					_part(b, Vector3(0.9, 0.62, 0.36), Vector3.ZERO, Color("d9dbdb"), 0)
					_part(b, Vector3(0.44, 0.44, 0.02), Vector3(-0.12, 0, 0.185), Color("4a5056"), 0)
				else:
					cooler(b, Vector3.ZERO, 0.0)
			"flowers":
				_part(b, Vector3(1.1, 0.18, 0.2), Vector3.ZERO, Color("9c5a3c"), 0)
				var luck := RandomNumberGenerator.new()
				luck.seed = 4
				for i in 7 if plain else 0:
					_part(b, Vector3(0.2, 0.2, 0.2), Vector3(-0.45 + i * 0.15, 0.13, 0.02), [Color("4f7a3a"), Color("c2446a"), Color("5d8b45")][i % 3], 0).rotation = Vector3(i, i * 2, 0)
				for i in 26 if not plain else 0:
					var p := Vector3(luck.randf_range(-0.52, 0.52), luck.randf_range(0.08, 0.24), luck.randf_range(-0.09, 0.14))
					_tag(Kit.blob(b, p, Vector3.ONE * luck.randf_range(0.035, 0.07), null, 7, 0.2), [Color("4f7a3a"), Color("5d8b45"), Color("48703a"), Color("c2446a"), Color("e8d24a")][i % 5], 0)
		_units[name_] = _melt(b)
		b.free()
		_plain = false
	return _units[name_]

static func _tag(mi: MeshInstance3D, c: Color, skin: int) -> MeshInstance3D:
	mi.set_meta("tint", Color(c, 12.0 * skin / 255.0))
	return mi

static func _part(b: Node3D, size: Vector3, at: Vector3, c: Color, skin: int, tilt := 0.0) -> MeshInstance3D:
	var mi := _tag(Kit.box(b, size, at, null), c, skin)
	if _plain:
		var sharp := BoxMesh.new()
		sharp.size = size
		mi.mesh = sharp
	mi.rotation.x = tilt
	return mi

## The surround of the opening, `wide` broad and standing `out` from the wall.
static func _ring(b: Node3D, wide: float, out: float, c: Color, skin: int, top := true) -> void:
	for s: float in [-1.0, 1.0]:
		_part(b, Vector3(wide, H + (wide * 2.0 if top else wide), out), Vector3(s * (W + wide) / 2.0, 0.0 if top else -wide / 2.0, out / 2.0 - 0.02), c, skin)
	for s: float in ([-1.0, 1.0] if top else [-1.0]):
		_part(b, Vector3(W, wide, out), Vector3(0, s * (H + wide) / 2.0, out / 2.0 - 0.02), c, skin)

## The frame that holds the glass, with bars at these places.
static func _frame(b: Node3D, c: Color, upright: Array, across: Array) -> void:
	for s: float in [-1.0, 1.0]:
		_part(b, Vector3(0.055, H, 0.05), Vector3(s * (W / 2 - 0.027), 0, 0.045), c, 0)
		_part(b, Vector3(W, 0.055, 0.05), Vector3(0, s * (H / 2 - 0.027), 0.045), c, 0)
	for x: float in upright:
		_part(b, Vector3(0.06, H - 0.1, 0.05), Vector3(x, 0, 0.047), c, 0)
	for y: float in across:
		_part(b, Vector3(W - 0.1, 0.035, 0.04), Vector3(0, y, 0.045), c, 0)

## Joins the tagged pieces below a node into one mesh with its colours in the corners.
static func _melt(root: Node3D) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var todo: Array = [[root, Transform3D.IDENTITY]]
	while todo.size() > 0:
		var item: Array = todo.pop_back()
		for child: Node in (item[0] as Node).get_children():
			if not child is Node3D:
				continue
			var t: Transform3D = item[1] * (child as Node3D).transform
			todo.append([child, t])
			var mi := child as MeshInstance3D
			if mi == null:
				continue
			var tint := Color.WHITE
			if mi.has_meta("tint"):
				tint = mi.get_meta("tint")
			elif mi.material_override is StandardMaterial3D:
				tint = Color((mi.material_override as StandardMaterial3D).albedo_color, 0.0)
			var a := Kit.real(mi.mesh).surface_get_arrays(0)
			var turn := Transform3D(t.basis.inverse().transposed(), Vector3.ZERO)
			var points: PackedVector3Array = t * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			var normals: PackedVector3Array = turn * (a[Mesh.ARRAY_NORMAL] as PackedVector3Array)
			if a[Mesh.ARRAY_INDEX] == null:
				v.append_array(points)
				n.append_array(normals)
			else:
				for k: int in a[Mesh.ARRAY_INDEX]:
					v.append(points[k])
					n.append(normals[k].normalized())
			while c.size() < v.size():
				c.append(tint)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_COLOR] = c
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

# --- Walls and roofs ---------------------------------------------------------

## Ledges, a cornice, corner stones and rain pipes for a plain block of a house.
static func dress(w: Node3D, c: Vector3, size: Vector3, tone: Color) -> void:
	if size.y < 2.5:
		return
	var luck := absi(hash(Vector2i(c.x, c.z)))
	var trim := Kit.mat(trim_of(tone))
	var ring := func(y: float, high: float, out: float) -> void:
		Kit.box(w, Vector3(size.x + out * 2.0, high, size.z + out * 2.0), c + Vector3(0, y, 0), trim).set_meta("skin", 1)
	ring.call(size.y - 0.10, 0.16, 0.30)
	ring.call(size.y - 0.25, 0.14, 0.20)
	ring.call(size.y - 0.38, 0.12, 0.10)
	if c.y > 0.0:
		ring.call(0.08, 0.16, 0.10)
	elif size.y > 6.0:
		ring.call(3.22, 0.16, 0.13)
		ring.call(3.10, 0.08, 0.07)
	if size.y > 9.0 and luck % 3 != 0:
		var y := 6.32
		while y < size.y - 2.0:
			ring.call(y, 0.09, 0.05)
			y += 3.1
	# Dentils under the cornice of older houses.
	if luck % 3 == 1:
		for side in 4:
			var turn := Basis(Vector3.UP, side * PI / 2.0)
			var wide := size.x if side % 2 == 0 else size.z
			var deep := size.z if side % 2 == 0 else size.x
			var count := int(wide / 0.55)
			for i in count:
				var mi := Kit.box(w, Vector3(0.18, 0.14, 0.16), c + turn * Vector3((i - (count - 1) / 2.0) * 0.55, size.y - 0.50, deep / 2.0 + 0.08), trim)
				mi.basis = turn
				mi.set_meta("skin", 1)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var corner := c + Vector3(sx * size.x / 2.0, 0, sz * size.z / 2.0)
			if luck % 2 == 0:  # Corner stones, long and short in turn.
				var y := 0.2 if c.y > 0.0 else 1.1
				var i := 0
				while y < size.y - 0.75:
					var long := 0.62 if i % 2 == 0 else 0.40
					var short := 0.40 if i % 2 == 0 else 0.62
					Kit.box(w, Vector3(long, 0.36, short), corner + Vector3(-sx * (long / 2.0 - 0.05), y + 0.18, -sz * (short / 2.0 - 0.05)), trim).set_meta("skin", 1)
					y += 0.40
					i += 1
	# Rain pipes.
	var metal := Kit.mat(tone.darkened(0.25), 0.5)
	for s: float in [-1.0, 1.0]:
		var p := c + Vector3(s * (size.x / 2.0 - 0.95), 0, s * (size.z / 2.0 + 0.09))
		Kit.limb(w, p + Vector3(0, 0.15, 0), p + Vector3(0, size.y - 0.45, 0), 0.05, 0.05, metal, 8)
		Kit.box(w, Vector3(0.24, 0.24, 0.18), p + Vector3(0, size.y - 0.55, 0), metal)
		var y := 1.6
		while y < size.y - 1.0:
			Kit.limb(w, p + Vector3(0, y, 0), p + Vector3(0, y + 0.07, 0), 0.066, 0.066, metal, 8)
			y += 3.1

## The outside box of an air conditioner: a fan behind a grille, and feet.
static func cooler(w: Node3D, at: Vector3, yaw: float) -> void:
	var n := Node3D.new()
	n.position = at
	n.rotation.y = yaw
	w.add_child(n)
	var body := Kit.mat(Color("d9dbdb"), 0.6)
	var dark := Kit.mat(Color("3a3f44"), 0.6)
	Kit.box(n, Vector3(0.9, 0.62, 0.36), Vector3.ZERO, body)
	var fan := Kit.put(n, Kit.lathe([Vector2(0, 0.0), Vector2(0.25, 0.0), Vector2(0.25, 0.012), Vector2(0, 0.012)], 20), dark, Vector3(-0.12, 0, 0.176))
	fan.rotation.x = PI / 2.0
	for i in 6:
		var a := PI * i / 6.0
		var d := Vector3(cos(a), sin(a), 0) * 0.25
		Kit.limb(n, Vector3(-0.12, 0, 0.197) - d, Vector3(-0.12, 0, 0.197) + d, 0.006, 0.006, body, 4)
	for i in 6:
		Kit.box(n, Vector3(0.18, 0.03, 0.03), Vector3(0.30, -0.18 + i * 0.07, 0.178), dark)
	for x: float in [-0.32, 0.32]:
		Kit.box(n, Vector3(0.05, 0.05, 0.44), Vector3(x, -0.335, 0), dark)

## Vents, a dish and an aerial.
static func roof_things(w: Node3D, c: Vector3, size: Vector3) -> void:
	var luck := absi(hash(Vector2i(c.x, c.z)))
	var metal := Kit.mat(Color("9aa0a4"), 0.5)
	for i in 2 + luck % 3:
		var p := c + Vector3(size.x * (-0.36 + 0.17 * i), 0, size.z * (0.34 if i % 2 == 0 else -0.36))
		Kit.put(w, Kit.lathe([Vector2(0.09, 0), Vector2(0.09, 0.7), Vector2(0.17, 0.72), Vector2(0.17, 0.84), Vector2(0.03, 0.95), Vector2(0, 0.95)], 12), metal, p)
	var dish := Kit.put(w, Kit.lathe([Vector2(0, 0), Vector2(0.2, 0.03), Vector2(0.36, 0.11), Vector2(0.45, 0.2), Vector2(0.43, 0.2), Vector2(0.34, 0.12), Vector2(0.18, 0.045), Vector2(0, 0.02)], 18), Kit.mat(Color("e2e2de"), 0.6), c + Vector3(size.x * 0.38, 1.0, size.z * 0.36))
	dish.rotation = Vector3(0.9, 0.6, 0)
	Kit.limb(w, c + Vector3(size.x * 0.38, 0, size.z * 0.36), c + Vector3(size.x * 0.38, 1.0, size.z * 0.36), 0.03, 0.03, metal, 6)
	if luck % 2 == 0:
		var a := c + Vector3(-size.x * 0.1, 0, size.z * 0.3)
		Kit.limb(w, a, a + Vector3(0, 3.2, 0), 0.025, 0.018, metal, 6)
		for i in 6:
			var long := 0.75 - i * 0.07
			Kit.limb(w, a + Vector3(-long / 2.0, 2.9, i * 0.16 - 0.3), a + Vector3(long / 2.0, 2.9, i * 0.16 - 0.3), 0.007, 0.007, metal, 4)
		Kit.limb(w, a + Vector3(0, 2.9, -0.35), a + Vector3(0, 2.9, 0.6), 0.012, 0.012, metal, 4)
