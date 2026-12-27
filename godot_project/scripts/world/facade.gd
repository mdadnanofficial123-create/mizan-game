extends RefCounted
## The fronts of the buildings: windows with frames, sills and shutters, ledges, cornices, corner stones, pipes and coolers.
## Windows of one style are one mesh, drawn many times. The glass is drawn at any distance, the frame round it close by.

const Fitted := preload("res://scripts/world/fitted.gd")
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
	draw_bays(w)
	draw_towers(w)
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
	for key: Array in extras:
		Fitted.many(w, unit(key[1]), extras[key].map(func(e: Array) -> Transform3D: return e[0]))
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

# --- Sections of wall ---------------------------------------------------------

const DEEP := 0.2  # How far the glass lies behind the face of the wall. As T in tools/blender/bays.py.
const STYLES := ["modern", "classic", "shutters", "arched", "grille"]
## Where the glass of a section is: middle in x and y, and its size against a plain window.
const GLASS := {"door": [0.0, -0.355, 1.0, 1.473], "glass": [0.0, 0.08, 1.8, 1.547], "office": [0.0, 0.03, 1.714, 1.187], "low_window": [0.0, 0.0, 0.786, 0.827], "shop": [0.0, -0.19, 1.629, 1.24]}
static var _bays := {}

## One window and the wall round it, or a door, a shutter, a field of a glass front. `place` is the middle of the window on the
## wall behind, and its basis may be stretched to fit the front.
static func bay(w: Node3D, kind: String, place: Transform3D, tone: Color, skin: int, trim := Color.TRANSPARENT) -> void:
	w.bays.append([kind, place, trim if trim.a > 0.0 else trim_of(tone), tone, skin, -1])
	var at: Array = [0.0, 0.0, 1.0, 1.0]
	if kind.trim_suffix("_door") in STYLES and kind.ends_with("_door"):
		at = GLASS["door"]
	elif kind.begins_with("shop"):
		at = GLASS["shop"]
	elif GLASS.has(kind):
		at = GLASS[kind]
	elif not kind in STYLES:
		return
	w.bays[-1][5] = w.panes.size()
	w.panes.append((place * Transform3D(Basis.IDENTITY, Vector3(at[0], at[1], 0))).scaled_local(Vector3(at[2], at[3], 1.0)))
	w.pane_looks.append([MODERN, tone, false])

static func bay_mesh(kind: String, plain: bool) -> ArrayMesh:
	if _bays.is_empty():
		var file := (load("res://assets/ready/building/bays.glb") as PackedScene).instantiate()
		for mi: MeshInstance3D in file.find_children("*", "MeshInstance3D", true, false):
			_bays[String(mi.name)] = mi.mesh
		file.free()
	return _bays["%s_%s" % [kind, "far" if plain else "near"]]

const PROUD := 0.3  # How much of its depth a section keeps that lies on a wall instead of in it.

## Covers the bare walls of the ground floors with windows and plain sections (or the kind that a wall asks for), but not where the next house stands close.
static func cover(w: Node3D) -> void:
	for wall: Array in w.clad:
		var a: Vector3 = wall[0]
		var b: Vector3 = wall[1]
		var out: Vector3 = wall[2]
		var tone: Color = wall[4]
		var long := a.distance_to(b)
		var along := (b - a) / long
		var many := maxi(1, roundi((long - 0.6) / 2.6))
		var wide := minf((long - 0.6) / many, 3.0)
		var from := (long - wide * many) / 2.0
		var skin := Kit.skin_for(tone, 0.9, false, Vector3(9, 9, 9))
		var free := func(p: Vector3) -> bool:
			var q := Vector2(p.x + out.x * 0.7, p.z + out.z * 0.7)
			return not w.rooms.any(func(r: Rect2) -> bool: return r.grow(0.1).has_point(q)) and not w.blocks.any(func(o: Dictionary) -> bool: return Rect2(o["at"].x - o["size"].x / 2.0, o["at"].z - o["size"].z / 2.0, o["size"].x, o["size"].z).has_point(q))
		var turn := Basis(Vector3.UP.cross(out), Vector3.UP, out)
		var deep := DEEP * PROUD
		for s: float in [from / 2.0, long - from / 2.0]:
			var p := a + along * s
			if free.call(p):
				var mi := Kit.box(w, Vector3(from, wall[3], deep), p + out * deep / 2.0 + Vector3(0, wall[3] / 2.0, 0), Kit.mat(tone))
				mi.rotation.y = atan2(out.x, out.z)
				mi.set_meta("skin", skin)
		for k in many:
			var p := a + along * (from + wide * (k + 0.5))
			if not free.call(p):
				continue
			var luck := absi(hash(p.snapped(Vector3.ONE * 0.1)))
			bay(w, wall[5] if wall.size() > 5 else "low_window" if luck % 3 > 0 else "blank", Transform3D(turn.scaled_local(Vector3(wide / 2.6, wall[3] / 3.1, PROUD)), p + Vector3(0, 1.7 * wall[3] / 3.1, 0) + out * 0.012), tone, skin)
	w.clad.clear()

## Things on a roof, as modelled in Blender. `solid` is the box that stops people.
static func on_roof(w: Node3D, kind: String, p: Vector3, yaw: float, tone: Color, solid := Vector3.ZERO) -> void:
	bay(w, kind, Transform3D(Basis(Vector3.UP, yaw), p), tone, Kit.skin_for(tone, 0.9, false, Vector3(9, 9, 9)))
	if solid != Vector3.ZERO:
		var holder := Node3D.new()
		holder.position = p
		holder.rotation.y = yaw
		w.add_child(holder)
		Kit.take()
		Fitted.put(holder, kind, [[bay_mesh(kind, false), Transform3D.IDENTITY]])
		Kit.lock.unlock()

## Every front door takes the place of the nearest section on the ground floor, so that each door in a wall can be opened.
static func hang(w: Node3D) -> void:
	var low: Array = w.bays.filter(func(b: Array) -> bool: return b[1].origin.y < 2.6 and not b[0].begins_with("front") and not b[0].begins_with("fascia"))
	var gone := []
	for d: Array in w.hung:
		var f: Dictionary = d[0]
		var out := Vector3(sin(f["yaw"]), 0, cos(f["yaw"]))
		var best := []
		var score := INF
		for b: Array in low:
			var t: Transform3D = b[1]
			var way: Vector3 = f["at"] - t.origin
			way.y = 0.0
			if b[0].begins_with("entry") or t.basis.z.normalized().dot(out) < 0.95 or absf(way.dot(out)) > 0.6 or way.length() > 2.2:
				continue
			var far := way.length() + 3.0 * way.dot(out)  # Of two walls one behind the other, the outer one gets the door.
			if far >= score:
				continue
			score = far
			best = b
		if best.is_empty():
			w.Districts.flat_door(w, f["at"], f["yaw"], d[1])
			continue
		best[0] = "entry_green" if (d[1] as Color).g > (d[1] as Color).r else "entry_wood"
		f["at"] = Vector3(best[1].origin.x, f["at"].y, best[1].origin.z) + out * (DEEP - 0.02)
		if best[5] >= 0:
			gone.append(best[5])
	gone.sort()
	gone.reverse()
	for i: int in gone:
		w.panes.remove_at(i)
		w.pane_looks.remove_at(i)
	w.hung.clear()

const WITHIN_REACH := 2.7  # Sections whose middle is lower than this are solid as they are seen. Higher up the plain wall behind them is enough.

static func _solid_bays(w: Node3D) -> void:
	var piles := {}
	for b: Array in w.bays:
		var t: Transform3D = b[1]
		if t.origin.y < WITHIN_REACH and not b[0].begins_with("roof_"):  # What is on a roof has its shape from `on_roof`.
			(piles.get_or_add([Vector2i(floori(t.origin.x / 24.0), floori(t.origin.z / 24.0)), b[0]], []) as Array).append(t)
	for key: Array in piles:
		Fitted.many(w, bay_mesh(key[1], false), piles[key])

static func draw_bays(w: Node3D) -> void:
	_solid_bays(w)
	# Close by with all the detail; from there on the light version, which also makes the shadows close by.
	for pass_: Array in [[24.0, false, 0.0, NEAR + 20.0], [70.0, true, 0.0, 0.0], [70.0, true, 0.0, 90.0]]:
		var plain: bool = pass_[1]
		var shadow: bool = plain and pass_[3] > 0.0
		var groups := {}
		for b: Array in w.bays:
			var o: Vector3 = (b[1] as Transform3D).origin
			(groups.get_or_add([Vector2i(floori(o.x / pass_[0]), floori(o.z / pass_[0])), b[0]], []) as Array).append(b)
		for key: Array in groups:
			var list: Array = groups[key]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.use_custom_data = true
			mm.mesh = bay_mesh(key[1], plain)
			mm.instance_count = list.size()
			for i in list.size():
				var trim: Color = list[i][2]
				var wall: Color = list[i][3]
				mm.set_instance_transform(i, list[i][1])
				mm.set_instance_color(i, trim)
				mm.set_instance_custom_data(i, Color(wall.r / maxf(trim.r, 0.02), wall.g / maxf(trim.g, 0.02), wall.b / maxf(trim.b, 0.02), list[i][4]))
			var node := MultiMeshInstance3D.new()
			node.multimesh = mm
			node.material_override = Kit.worn(Kit.painted(0.9), 0 if shadow else (2 if plain else 1))
			node.set_meta("bays", "shadow" if shadow else ("far" if plain else "near"))
			node.visibility_range_begin = pass_[2]
			node.visibility_range_begin_margin = 2.0 if pass_[2] > 0.0 else 0.0
			node.visibility_range_end = pass_[3]
			node.visibility_range_end_margin = 2.0 if pass_[3] > 0.0 else 0.0
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			w.add_child(node)

## The far city: flat walls whose windows are calculated by tower.gdshader. One mesh for each quarter of the horizon.
static func draw_towers(w: Node3D) -> void:
	var piles := {}
	for t: Array in w.towers:  # [place, outline, low, high, colour, kind of front]
		var c: Vector3 = t[0]
		var poly: PackedVector2Array = t[1]
		var pile: Array = piles.get_or_add(Vector2i(int(c.x > 0.0), int(c.z > 0.0)), [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedVector2Array(), PackedVector2Array()])
		var rows := maxi(1, int((t[3] - t[2] - 0.6) / 3.1))
		var up: float = (t[3] - t[2]) / 3.1
		for i in poly.size():
			var a := poly[i]
			var b := poly[(i + 1) % poly.size()]
			var long := a.distance_to(b)
			var out := Vector3(b.y - a.y, 0, a.x - b.x) / long
			# UV grows to the right for somebody who stands outside.
			var right := Vector3.UP.cross(out)
			if right.dot(Vector3(b.x - a.x, 0, b.y - a.y)) < 0.0:
				var swap := a
				a = b
				b = swap
			var many := maxi(1, roundi((long - 0.8) / 2.6)) if long > 1.6 else 0
			var edge: float = 0.4 * many / (long - 0.8) if many > 0 else 0.0
			for k: Vector2 in [Vector2(0, 0), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0), Vector2(0, 1), Vector2(1, 1)]:
				var p := a.lerp(b, k.x)
				pile[0].append(c + Vector3(p.x, lerpf(t[2], t[3], k.y), p.y))
				pile[1].append(out)
				pile[2].append(Color(t[4], t[5] / 8.0))
				pile[3].append(Vector2(lerpf(-edge, many + edge, k.x), up * k.y))
				pile[4].append(Vector2(many, rows))
	for key: Vector2i in piles:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = piles[key][0]
		arrays[Mesh.ARRAY_NORMAL] = piles[key][1]
		arrays[Mesh.ARRAY_COLOR] = piles[key][2]
		arrays[Mesh.ARRAY_TEX_UV] = piles[key][3]
		arrays[Mesh.ARRAY_TEX_UV2] = piles[key][4]
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = Kit.tower_mat()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		w.add_child(mi)

## Rain pipes for a plain block of a house.
static func pipes(w: Node3D, c: Vector3, size: Vector3, tone: Color) -> void:
	var metal := Kit.mat(tone.darkened(0.25), 0.5)
	for s: float in [-1.0, 1.0]:
		var p := c + Vector3(s * (size.x / 2.0 - 0.25), 0, s * (size.z / 2.0 + 0.08))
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
	var tone := Color("bdb7ab")
	on_roof(w, "roof_vents", c + Vector3(size.x * -0.33, 0, size.z * 0.34), luck % 3, tone)
	on_roof(w, "roof_dish", c + Vector3(size.x * 0.38, 0, size.z * 0.36), luck % 2 * 0.4, tone)
	if luck % 2 == 0:
		on_roof(w, "roof_aerial", c + Vector3(-size.x * 0.1, 0, size.z * 0.3), luck % 5, tone)
	else:
		on_roof(w, "roof_solar", c + Vector3(size.x * 0.05, 0, size.z * 0.3), 0.0, tone)
