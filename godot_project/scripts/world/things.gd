extends RefCounted
## Things one holds, carries or kicks, modelled in Blender (tools/blender/things.py). Each is made of parts, and each part of one
## real material, so that weight, balance, sound and breaking follow from what it is made of. Every part can be used by itself.

const Kit := preload("res://scripts/world/kit.gd")
const PLACE := "res://assets/ready/gear/"
const SETS := ["things", "market"]  # A .glb and a .json each, from the script of that name in tools/blender.
const ROUGH := {"wood": 0.62, "steel": 0.38, "glass": 0.08, "plastic": 0.5, "rubber": 0.9, "card": 0.85, "cloth": 0.95, "stone": 0.9, "fruit": 0.4}

static var _parts := {}  # Thing: {part: mesh}
static var _table := {}
static var _whole := {}  # Thing and colour: one mesh with a surface for each material
static var _mats := {}
static var _hulls := {}
static var _paints := {}

static func table() -> Dictionary:
	if _table.is_empty():
		var all := {}
		for s: String in SETS:
			all.merge(JSON.parse_string(FileAccess.get_file_as_string(PLACE + s + ".json")))
		_table = all  # Last, as others look at it.
	return _table

static func has(id: String) -> bool:
	return table().has(id)

## The weight at a size. Boards and walls of a bigger thing are thicker too, only the skin of a ball is not.
static func kilos(id: String, size := 1.0) -> float:
	return float(table()[id]["kilos"]) * (size * size if id == "ball" else size * size * size)

## Where it balances, from the weight of its parts.
static func balance(id: String, size := 1.0) -> Vector3:
	var sum := Vector3.ZERO
	var all := 0.0
	for p: Dictionary in table()[id]["parts"].values():
		var a: Array = p["at"]
		var b: Array = p["to"]
		sum += (Vector3(a[0], a[1], a[2]) + Vector3(b[0], b[1], b[2])) / 2.0 * float(p["kilos"])
		all += float(p["kilos"])
	return sum / all * size

## What most of it is made of, for the sound and the grip.
static func of(id: String) -> String:
	var sums := {}
	for p: Dictionary in table()[id]["parts"].values():
		sums[p["of"]] = float(sums.get(p["of"], 0.0)) + float(p["kilos"])
	var best := ""
	for m: String in sums:
		if best == "" or sums[m] > sums[best]:
			best = m
	return best

static func parts(id: String) -> Dictionary:
	Kit.take()
	if _parts.is_empty():
		var all := {}
		for s: String in SETS:
			var file := (load(PLACE + s + ".glb") as PackedScene).instantiate()
			for mi: MeshInstance3D in file.find_children("*", "MeshInstance3D", true, false):
				var name_ := String(mi.name).split("-")
				all.get_or_add(name_[0], {})[name_[1]] = mi.mesh
			file.free()
		_parts = all
	Kit.lock.unlock()
	return _parts[id]

static func material(m: String) -> Material:
	Kit.take()
	if not _mats.has(m):
		if m == "glass":
			var g := ShaderMaterial.new()  # The alpha of the corners says which texture, so it needs a shader of its own.
			g.shader = Shader.new()
			(g.shader as Shader).code = "shader_type spatial; render_mode cull_disabled, depth_draw_always; void fragment() { ALBEDO = COLOR.rgb * COLOR.rgb; ALPHA = mix(0.42, 0.85, pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0)); ROUGHNESS = 0.05; SPECULAR = 0.7; }"
			_mats[m] = g
		else:
			var s := ShaderMaterial.new()
			s.shader = load("res://assets/shaders/thing.gdshader")
			s.set_shader_parameter("skins", Kit.skins())
			s.set_shader_parameter("metres", PackedFloat32Array(Kit.METRES + [1.0, 1.0]))
			s.set_shader_parameter("rough", ROUGH[m])
			_mats[m] = s
	Kit.lock.unlock()
	return _mats[m]

## Every part as a node of its own, for things that come apart.
static func build(id: String, own := Color.WHITE, size := 1.0) -> Node3D:
	var n := Node3D.new()
	var all := parts(id)
	for p: String in all:
		var about: Dictionary = table()[id]["parts"][p]
		var mi := _shown(_painted(all[p], own), size, material(about["of"]), p)
		mi.set_meta("of", about["of"])
		mi.set_meta("own", own)
		mi.set_meta("kilos", float(about["kilos"]) * size * size * size)
		n.add_child(mi)
	return n

## The thing as one piece, which is lighter to draw. `only` names some of its materials, `without` leaves them out.
static func whole(id: String, own := Color.WHITE, size := 1.0, only: Array = [], without: Array = []) -> MeshInstance3D:
	var all := parts(id)
	Kit.take()
	var key := "%s %s %s %s" % [id, own.to_html(false), only, without]
	if not _whole.has(key):
		var piles := {}
		for p: String in all:
			var m: String = table()[id]["parts"][p]["of"]
			if (only.is_empty() or m in only) and not m in without:
				(piles.get_or_add(m, []) as Array).append(all[p])
		var mesh := ImporterMesh.new()
		for m: String in piles:
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for one: Mesh in piles[m]:
				st.append_from(_painted(one, own), 0, Transform3D.IDENTITY)
			mesh.add_surface(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays(), [], {}, material(m), m)
		mesh.generate_lods(25.0, 60.0, [])  # Lighter from afar.
		_whole[key] = mesh.get_mesh()
	Kit.lock.unlock()
	return _shown(_whole[key], size, null, "Whole")

## The same mesh with the colour that the game gives on every corner of slot 1.
static func _painted(mesh: Mesh, own: Color) -> Mesh:
	if own == Color.WHITE:
		return mesh
	var key := [mesh, own.to_html(false)]
	if _paints.has(key):
		return _paints[key]
	var data := mesh.surface_get_arrays(0)
	var paint: PackedColorArray = data[Mesh.ARRAY_COLOR]
	for i in paint.size():
		var c := paint[i]
		if roundi(c.a * 255.0) % 12 == 1:
			paint[i] = Color(c.r * own.r, c.g * own.g, c.b * own.b, c.a)
	data[Mesh.ARRAY_COLOR] = paint
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	_paints[key] = out
	return out

static func _shown(mesh: Mesh, size: float, m: Material, called: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = called
	mi.mesh = mesh
	mi.material_override = m
	mi.scale = Vector3.ONE * size
	mi.set_meta("keep", true)
	return mi

## The coarse form for the many copies on the shelves: about a quarter of the triangles.
static func light(mesh: Mesh) -> ArrayMesh:
	var from := ImporterMesh.new()
	for i in mesh.get_surface_count():
		from.add_surface(Mesh.PRIMITIVE_TRIANGLES, mesh.surface_get_arrays(i), [], {}, mesh.surface_get_material(i))
	from.generate_lods(25.0, 60.0, [])
	var out := ArrayMesh.new()
	for i in from.get_surface_count():
		var data := from.get_surface_arrays(i)
		var all: int = (data[Mesh.ARRAY_INDEX] as PackedInt32Array).size() if data[Mesh.ARRAY_INDEX] != null else 0
		for k in from.get_surface_lod_count(i):
			var fewer := from.get_surface_lod_indices(i, k)
			if fewer.size() >= maxi(all / 6, 900):
				data[Mesh.ARRAY_INDEX] = fewer
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
		out.surface_set_material(i, from.get_surface_material(i))
	return out

## The solid outside, drawn tight around everything that can be seen.
static func hull(id: String, size := 1.0) -> ConvexPolygonShape3D:
	var key := "%s %.3f" % [id, size]
	if not _hulls.has(key):
		var points := PackedVector3Array()
		for mesh: Mesh in parts(id).values():
			points.append_array((mesh.create_convex_shape(true, false) as ConvexPolygonShape3D).points)
		for i in points.size():
			points[i] *= size
		var shape := ConvexPolygonShape3D.new()
		shape.points = points
		_hulls[key] = shape
	return _hulls[key]
