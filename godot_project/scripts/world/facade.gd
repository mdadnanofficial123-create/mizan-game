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
		if look.size() > 3 and look[3] != "":
			(extras.get_or_add([tile, look[3]], []) as Array).append([t.translated_local(Vector3(0, -0.97, 0)), trim_of(look[1])])
		elif t.origin.y > 3.0 and luck % 9 == 0:
			(extras.get_or_add([tile, "cooler"], []) as Array).append([t.translated_local(Vector3(0.1, -1.22, 0.26)), Color.WHITE])
		elif t.origin.y > 3.0 and luck % 9 == 1:
			(extras.get_or_add([tile, "flowers"], []) as Array).append([t.translated_local(Vector3(0, -0.70, 0.27)), Color.WHITE])
	for p: Array in w.porches:
		var t: Transform3D = p[1]
		(extras.get_or_add([Vector2i(floori(t.origin.x / 26.0), floori(t.origin.z / 26.0)), p[0]], []) as Array).append([t, p[2]])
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
	for set_: Array in [[frames, 0.0, NEAR, false], [frames, NEAR, FAR, true], [extras, 0.0, 30.0, false], [extras, 30.0, 110.0, true]]:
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

## One window without its glass, a cooler, a flower box or a balcony, as modelled in Blender (tools/blender/pieces.py).
## White parts take the colour of the house, the others keep their own. `plain` is the light version for far away.
static func unit(style: Variant, plain := false) -> ArrayMesh:
	if _units.is_empty():
		var file := (load("res://assets/ready/building/pieces.glb") as PackedScene).instantiate()
		for mi: MeshInstance3D in file.find_children("*", "MeshInstance3D", true, false):
			_units[String(mi.name)] = mi.mesh
		file.free()
	return _units["%s_%s" % [style, "far" if plain else "near"]]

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
