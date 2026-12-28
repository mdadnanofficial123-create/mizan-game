extends RefCounted
## Everything that stands or lies in the street, as modelled in Blender (tools/blender/streets.py). One file for each piece, so
## that each can be replaced by itself. Whoever builds a part of the city calls `lay` or `stand`, and `draw` once at the end:
## it puts all pieces of a kind into shared meshes for each part of the map, detailed close by and simple from there on.

const Kit := preload("res://scripts/world/kit.gd")
const NEAR := 38.0  # As far as the details go.
const TILE := 48.0
const TILE_FAR := 120.0
## How far each kind is drawn, and whether it makes a shadow. Whatever is not listed: 190 m with a shadow.
const REACH := {"names": 110.0, "bus_flag": 130.0, "plate": 120.0, "sign": 130.0, "bollard": 90.0, "guard": 150.0, "crack": 75.0}
const FLAT := ["kerb", "gully", "manhole", "cover", "channel", "mark", "patch", "crack", "tactile", "pit"]  # Lies on the ground: no shadow.

static var _files := {}
static var _coats := {}
static var _lenses := {}

## The parts of a piece: {part: [detailed mesh, simple mesh]}.
static func parts(id: String) -> Dictionary:
	Kit.take()
	var it := _safe_parts(id)
	Kit.lock.unlock()
	return it

static func _safe_parts(id: String) -> Dictionary:
	if id.begins_with("crack") and not _files.has(id):
		_files[id] = {"split": [_sheet(id), _sheet(id)]}
	if not _files.has(id):
		var out := {}
		var file := (load("res://assets/ready/streets/%s.glb" % id) as PackedScene).instantiate()
		for mi: MeshInstance3D in file.find_children("*", "MeshInstance3D", true, false):
			var words := String(mi.name).rsplit("_", true, 1)
			(out.get_or_add(words[0], [null, null]) as Array)[0 if words[1] == "near" else 1] = mi.mesh
		file.free()
		for part: String in out:
			if out[part][1] == null:
				out[part][1] = out[part][0]
		_files[id] = out
	return _files[id]

## Cracks are pictures on a flat sheet, 6 m along the road and 1.5 m wide. The outer edge of crack_d is on the right.
static func _sheet(id: String) -> ArrayMesh:
	var strip := maxi(0, ["crack_a", "crack_b", "crack_c", "crack_d"].find(id))
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-0.75, 0.032, -3), Vector3(0.75, 0.032, -3), Vector3(0.75, 0.032, 3), Vector3(-0.75, 0.032, 3)])
	a[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
	a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, strip / 4.0), Vector2(0, (strip + 1) / 4.0), Vector2(1, (strip + 1) / 4.0), Vector2(1, strip / 4.0)])
	a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

## `lod` 1 shows only what is close, 2 only what is not, 0 everything.
static func coat(part: String, lod := 0) -> Material:
	Kit.take()
	var it := _safe_coat(part, lod)
	Kit.lock.unlock()
	return it

static func _safe_coat(part: String, lod := 0) -> Material:
	if part == "glow":
		return Kit.night_mat("street_lamp", Color("e6e2d6"), Color("ffdca4"), 2.5)
	var marks := part.begins_with("mark")
	var key := "%s%d" % ["mark" if marks else ("split" if part == "split" else ""), lod]
	if not _coats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/%s.gdshader" % ("crack" if part == "split" else ("street_mark" if marks else ("street_soft" if lod > 0 else "street"))))
		if part == "split":
			m.set_shader_parameter("cracks", load("res://assets/textures/cracks.png"))
		else:
			m.set_shader_parameter("skins", Kit.skins())
		m.set_shader_parameter("patches", Kit._noise(0.012))
		m.set_shader_parameter("part", lod)
		m.set_shader_parameter("reach", NEAR)
		m.set_shader_parameter("soft", Kit.SOFT)
		_coats[key] = m
	return _coats[key]

## The glass of a traffic light: 0 red, 1 amber, 2 green, 3 wait, 4 walk.
static func lens(i: int, on: bool) -> ShaderMaterial:
	Kit.take()
	var it := _safe_lens(i, on)
	Kit.lock.unlock()
	return it

static func _safe_lens(i: int, on: bool) -> ShaderMaterial:
	var key := i * 2 + int(on)
	if not _lenses.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/signal_lens.gdshader")
		m.set_shader_parameter("glow", [Color("ff2a1a"), Color("ffa01e"), Color("1fe08a"), Color("ff3a22"), Color("4df0a0")][i])
		m.set_shader_parameter("on", 1.0 if on else 0.0)
		_lenses[key] = m
	return _lenses[key]

## A piece as nodes of its own. Parts can be left out, or only some taken.
static func piece(parent: Node3D, id: String, at := Transform3D.IDENTITY, only: Array = []) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	var all := parts(id)
	for part: String in all:
		if only.size() > 0 and not part in only:
			continue
		var mi := MeshInstance3D.new()
		mi.name = part
		mi.mesh = all[part][0]
		mi.material_override = coat(part)
		mi.transform = at
		mi.set_meta("street", [id, part])
		parent.add_child(mi)
		out.append(mi)
	return out

## A piece that only lies or stands there, without anything solid.
static func lay(w: Node3D, id: String, at: Transform3D) -> void:
	for part: String in parts(id):
		w.street.append([id, part, at, null])

## A thing that a vehicle can break, see `frail` in city_world.gd. `pieces` are [name, place]. `more` adds what is not in the
## files, such as writing.
static func stand(w: Node3D, kind: String, pieces: Array, at: Transform3D, size: Vector3, middle: Vector3, more := Callable(), parent: Node3D = w) -> Dictionary:
	var f: Dictionary = w.frail(kind, at, size, middle, func(n: Node3D) -> void:
		for p: Array in pieces:
			piece(n, p[0], p[1])
		if more.is_valid():
			more.call(n), parent)
	share(w, f)
	return f

## Hands the pieces of a breakable thing over to the shared meshes.
static func share(w: Node3D, f: Dictionary, keep: Array = []) -> void:
	var n: Node3D = f["node"]
	var place := n.transform
	var up := n.get_parent()
	while up != w:
		place = (up as Node3D).transform * place
		up = up.get_parent()
	for mi in n.get_children():
		if mi.has_meta("street") and not mi.get_meta("street")[1] in keep:
			w.street.append([mi.get_meta("street")[0], mi.get_meta("street")[1], place * (mi as Node3D).transform, f])
			n.remove_child(mi)
			mi.free()

static func _listed(id: String) -> String:
	for key: String in FLAT:
		if id.begins_with(key):
			return "flat"
	return id

## One place where the road is worn: a cover, a tar patch with a seam beside it, or cracks. `half` is how far it is from the
## middle of the road to the gutter, `d` the way along it, `k` counts on. Nothing may run over the gutter.
static func worn(w: Node3D, at: Vector3, d: Vector3, half: float, k: int, rng: RandomNumberGenerator) -> void:
	var side := Vector3.UP.cross(d)
	var hand := 1.0 if rng.randf() < 0.5 else -1.0
	var put := func(what: String, off: float, turn: float, long := 1.0) -> void:
		var way := d.rotated(Vector3.UP, turn)
		var wide := lerpf(1.0, long, 0.5)
		if what.begins_with("crack") and posmod(int(at.x * 1.7 + at.z * 2.3) + k, 2) == 1:  # Mirrored, so that there are twice as many. The outer edge stays outside.
			if what == "crack_d":
				long = -long
			else:
				wide = -wide
		lay(w, what, Transform3D(Basis(Vector3.UP.cross(way), Vector3.UP, way) * Basis.from_scale(Vector3(wide, 1, long)), at + side * off))
	match ["split", "manhole", "patch_a", "wheels", "edge", "patch_b", "sealed", "across", "patch_c", "manhole", "edge", "split"][k % 12]:
		"split":  # Along the middle, where two layers of asphalt meet.
			put.call("crack_a", rng.randf_range(-0.5, 0.5), rng.randf_range(-0.1, 0.1) + (PI if rng.randf() < 0.5 else 0.0), rng.randf_range(0.8, 1.25))
		"across":
			put.call("crack_a" if rng.randf() < 0.6 else "crack_c", 0.0, PI / 2.0 * hand + rng.randf_range(-0.15, 0.15), clampf(half / 3.4, 0.4, 1.0))
		"wheels":  # Crocodile skin, where the wheels run.
			put.call("crack_b", clampf(half * 0.7, 0.2, maxf(half - 0.9, 0.2)) * hand, PI if rng.randf() < 0.5 else 0.0, rng.randf_range(0.6, 1.0))
		"sealed":
			put.call("crack_c", hand * minf(rng.randf_range(0.0, 1.4), maxf(half - 1.2, 0.0)), rng.randf_range(-0.1, 0.1), rng.randf_range(0.8, 1.2))
		"edge":  # It crumbles towards the gutter.
			put.call("crack_d", (half - 0.72) * hand, 0.0 if hand > 0.0 else PI, rng.randf_range(0.7, 1.0))
		"manhole":
			put.call("manhole", rng.randf_range(-1.0, 1.0) * maxf(half - 1.3, 0.0), rng.randf() * TAU)
		var patch:
			var off := rng.randf_range(-1.0, 1.0) * maxf(half - 1.8, 0.0)
			put.call(patch, off, rng.randf_range(-0.05, 0.05) + (PI / 2.0 if patch == "patch_c" and k % 2 == 0 else 0.0))
			if half > 2.2:  # Beside an old repair the road opens first.
				put.call("crack_a", clampf(off + hand * 0.95, 0.8 - half, half - 0.8), rng.randf_range(-0.06, 0.06), 0.62)

static func draw(w: Node3D) -> void:
	for pass_: Array in [[TILE, 1], [TILE_FAR, 2], [TILE, 3]]:  # Close, far, and the shadows close by.
		var tile: float = pass_[0]
		var lod: int = pass_[1]
		var groups := {}
		for s: Array in w.street:
			if lod == 3 and (s[1] == "glow" or _listed(s[0]) == "flat"):
				continue
			var o: Vector3 = (s[2] as Transform3D).origin
			(groups.get_or_add([Vector2i(floori(o.x / tile), floori(o.z / tile)), s[0], s[1]], []) as Array).append(s)
		for key: Array in groups:
			var list: Array = groups[key]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = parts(key[1])[key[2]][0 if lod == 1 else 1]
			mm.instance_count = list.size()
			for i in list.size():
				mm.set_instance_transform(i, list[i][2])
				if list[i][3] != null:  # So that breakage.gd can take it out and put it back.
					list[i][3]["parts"].append({"multi": mm, "at": i, "place": list[i][2]})
			var node := MultiMeshInstance3D.new()
			node.multimesh = mm
			node.set_meta("street", key[1])
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if lod == 3 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var plain: bool = lod == 3 or key[2] == "glow"
			node.material_override = coat(key[2], 0 if plain else lod)
			var end := 190.0
			for id: String in REACH:
				if (key[1] as String).begins_with(id):
					end = REACH[id]
			if lod == 1:  # Measured from the middle of the tile, so with half a tile more.
				node.visibility_range_end = NEAR + Kit.SOFT + tile * 0.75
			elif lod == 3:
				node.visibility_range_end = minf(end, 70.0) + tile * 0.5
			elif w.wide:
				Kit.fade_far(node, end + tile * 0.4, 30.0)
			if key[2] == "glow":
				if lod == 1:
					node.free()
					continue
				node.visibility_range_begin = 0.0
			w.add_child(node)
			Kit.breathe()
	w.street.clear()

## Letters on a board: `at` is the middle of the board, `out` how far in front of it they stand.
static func write(parent: Node3D, text: String, size: Vector2, at: Vector3, yaw := 0.0, out := 0.02, both := false) -> void:
	for back in (2 if both else 1):
		var l := Label3D.new()
		l.text = text
		l.font_size = 64
		l.outline_size = 0
		l.modulate = Color("f1ede0")
		l.shaded = true
		l.pixel_size = minf(size.y / 100.0, size.x / (text.length() * 38.0))
		var turn := Basis(Vector3.UP, yaw + back * PI)
		l.transform = Transform3D(turn, at + turn * Vector3(0, 0, out))
		Kit.fade_far(l, 90.0, 20.0)
		parent.add_child(l)
