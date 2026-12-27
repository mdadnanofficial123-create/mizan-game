extends RefCounted
## Things one holds, carries or kicks, modelled in Blender (tools/blender/things.py). Each is made of parts, and each part of one
## real material, so that weight, balance, sound and breaking follow from what it is made of. Every part can be used by itself.

const Kit := preload("res://scripts/world/kit.gd")
const PLACE := "res://assets/ready/gear/"
const SETS := ["things", "market", "goods"]  # A .glb and a .json each, from the script of that name in tools/blender.
const ROUGH := {"wood": 0.62, "steel": 0.38, "glass": 0.08, "plastic": 0.5, "rubber": 0.9, "card": 0.85, "cloth": 0.95, "stone": 0.9, "fruit": 0.4,
	"grain": 0.9, "bread": 0.85, "meat": 0.5, "liquid": 0.12, "leather": 0.55, "ceramic": 0.22}

const RAW := Color(1, 1, 1, 0.5)  # For copies on a shelf, which are coloured one by one.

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

## The colours that a thing comes in; the first is the usual one.
static func kinds(id: String) -> Array:
	return (table()[id].get("kinds", []) as Array).map(func(c: String) -> Color: return Color(c))

static func _usual(id: String, own: Color) -> Color:
	return own if own != Color.WHITE or not table()[id].has("kinds") else Color(table()[id]["kinds"][0])

## The weight at a size. Boards and walls of a bigger thing are thicker too, only the skin of a ball is not.
static func kilos(id: String, size := 1.0) -> float:
	return float(table()[id]["kilos"]) * (size * size if id == "ball" else size * size * size)

## Where it balances, from the weight of its parts, or of those that are named.
static func balance(id: String, size := 1.0, names: Array = []) -> Vector3:
	var sum := Vector3.ZERO
	var all := 0.0
	for name_: String in table()[id]["parts"]:
		if not names.is_empty() and not name_ in names:
			continue
		var p: Dictionary = table()[id]["parts"][name_]
		var a: Array = p["at"]
		var b: Array = p["to"]
		sum += (Vector3(a[0], a[1], a[2]) + Vector3(b[0], b[1], b[2])) / 2.0 * float(p["kilos"])
		all += float(p["kilos"])
	return sum / maxf(all, 0.0001) * size

## What lies loose beside each other in it: three apples, six eggs and their tray. Empty when it is one thing.
static func groups(id: String) -> Array:
	return table()[id].get("groups", [])

static func kilos_of(id: String, names: Array, size := 1.0) -> float:
	var all := 0.0
	for p: String in names:
		all += float(table()[id]["parts"][p]["kilos"])
	return all * size * size * size

## How much of it is glass or pottery, without what is in it: 0 to 1.
static func brittle(id: String, names: Array = []) -> float:
	var glass := 0.0
	var all := 0.0
	for p: String in table()[id]["parts"]:
		var row: Dictionary = table()[id]["parts"][p]
		if (names.is_empty() or p in names) and not row["of"] in ["liquid", "grain", "fruit", "meat", "bread"]:
			all += float(row["kilos"])
			if row["of"] in ["glass", "ceramic"]:
				glass += float(row["kilos"])
	return glass / maxf(all, 0.0001)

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
			(g.shader as Shader).code = "shader_type spatial; render_mode cull_disabled, depth_draw_always; void vertex() { if (INSTANCE_CUSTOM.a > 0.5 && abs(mod(floor(COLOR.a * 255.0 + 0.5), 12.0) - 1.0) < 0.5) COLOR.rgb *= INSTANCE_CUSTOM.rgb; } void fragment() { ALBEDO = COLOR.rgb * COLOR.rgb; float light = dot(COLOR.rgb, vec3(0.33)); ALPHA = mix(mix(0.8, 0.10, smoothstep(0.15, 0.85, light)), 0.75, pow(1.0 - abs(dot(NORMAL, VIEW)), 3.0)); ROUGHNESS = 0.05; SPECULAR = 0.7; }"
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
	own = _usual(id, own)
	var all := parts(id)
	for p: String in all:
		var about: Dictionary = table()[id]["parts"][p]
		var mi := _shown(_painted(all[p], own), size, material(about["of"]), p)
		mi.set_meta("of", about["of"])
		mi.set_meta("own", own)
		mi.set_meta("kilos", float(about["kilos"]) * size * size * size)
		n.add_child(mi)
	return n

## The thing as one piece, which is lighter to draw. `only` names some of its materials, `without` leaves them out, `names` are parts.
static func whole(id: String, own := Color.WHITE, size := 1.0, only: Array = [], without: Array = [], names: Array = []) -> MeshInstance3D:
	own = _usual(id, own)
	var all := parts(id)
	Kit.take()
	var key := "%s %s %s %s %s" % [id, own.to_html(), only, without, names]
	if not _whole.has(key):
		var piles := {}
		for p: String in all:
			var m: String = table()[id]["parts"][p]["of"]
			if (only.is_empty() or m in only) and not m in without and (names.is_empty() or p in names):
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
	if own == Color.WHITE or own == RAW:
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

## For many copies side by side: everything but glass in one surface, with about `goal` triangles in all.
static func plain(mesh: Mesh, goal: int) -> ArrayMesh:
	var sets := {}
	for i in mesh.get_surface_count():
		var glass := mesh.surface_get_material(i) == material("glass")
		sets.get_or_add(glass, []).append(i)
	var out := ArrayMesh.new()
	var all := 0
	for i in mesh.get_surface_count():
		all += (mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	for glass: bool in sets:
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var c := PackedColorArray()
		var index := PackedInt32Array()
		var most := 0
		var stuff: Material
		for i: int in sets[glass]:
			var data := mesh.surface_get_arrays(i)
			var first := v.size()
			v.append_array(data[Mesh.ARRAY_VERTEX])
			n.append_array(data[Mesh.ARRAY_NORMAL])
			c.append_array(data[Mesh.ARRAY_COLOR])
			for k: int in data[Mesh.ARRAY_INDEX]:
				index.append(first + k)
			if (data[Mesh.ARRAY_INDEX] as PackedInt32Array).size() > most:  # It shines like the biggest part of it.
				most = data[Mesh.ARRAY_INDEX].size()
				stuff = mesh.surface_get_material(i)
		var data := []
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX] = v
		data[Mesh.ARRAY_NORMAL] = n
		data[Mesh.ARRAY_COLOR] = c
		data[Mesh.ARRAY_INDEX] = index
		var from := ImporterMesh.new()
		from.add_surface(Mesh.PRIMITIVE_TRIANGLES, data)
		from.generate_lods(25.0, 60.0, [])
		var least := maxi(goal * (index.size() / 3) / maxi(all, 1), 12) * 3
		for k in from.get_surface_lod_count(0):
			var fewer := from.get_surface_lod_indices(0, k)
			if fewer.size() >= least:
				data[Mesh.ARRAY_INDEX] = fewer
		if (data[Mesh.ARRAY_INDEX] as PackedInt32Array).size() > least * 3:  # Many small grains, which that cannot make fewer.
			data = _coarse(data, least * 3)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
		out.surface_set_material(out.get_surface_count() - 1, stuff)
	return out

## Corners that lie close together and look the same way become one, in wider and wider steps, until it is light enough.
static func _coarse(data: Array, most: int) -> Array:
	var v: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var c: PackedColorArray = data[Mesh.ARRAY_COLOR]
	var index: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var box := AABB(v[0], Vector3.ZERO)
	for p in v:
		box = box.expand(p)
	var step := box.size.length() / 90.0
	var out := data
	for turn in 14:
		var cells := {}
		var which := PackedInt32Array()
		which.resize(v.size())
		var pv := PackedVector3Array()
		var pn := PackedVector3Array()
		var pc := PackedColorArray()
		var many := PackedFloat32Array()
		for i in v.size():
			var q := Vector3i((v[i] - box.position) / step)
			var key := [q, c[i].to_rgba32()]
			if not cells.has(key):
				cells[key] = pv.size()
				pv.append(Vector3.ZERO)
				pn.append(Vector3.ZERO)
				pc.append(c[i])
				many.append(0.0)
			var k: int = cells[key]
			which[i] = k
			pv[k] += v[i]
			pn[k] += n[i]
			many[k] += 1.0
		var next := PackedInt32Array()
		for t in range(0, index.size(), 3):
			var a := which[index[t]]
			var b := which[index[t + 1]]
			var d := which[index[t + 2]]
			if a != b and b != d and d != a:
				next.append_array(PackedInt32Array([a, b, d]))
		for k in pv.size():
			pv[k] /= many[k]
			pn[k] = pn[k].normalized() if pn[k].length_squared() > 0.0001 else Vector3.UP
		out = []
		out.resize(Mesh.ARRAY_MAX)
		out[Mesh.ARRAY_VERTEX] = pv
		out[Mesh.ARRAY_NORMAL] = pn
		out[Mesh.ARRAY_COLOR] = pc
		out[Mesh.ARRAY_INDEX] = next
		if next.size() <= most:
			break
		step *= 1.25
	return out

## The solid outside, drawn tight around everything that can be seen.
static func hull(id: String, size := 1.0) -> ConvexPolygonShape3D:
	var key := "%s %.3f" % [id, size]
	if not _hulls.has(key):
		var points := PackedVector3Array()
		if table()[id].has("skin"):
			points = _corners(table()[id]["skin"])
		for mesh: Mesh in parts(id).values() if points.is_empty() else []:
			points.append_array((mesh.create_convex_shape(true, false) as ConvexPolygonShape3D).points)
		for i in points.size():
			points[i] *= size
		var shape := ConvexPolygonShape3D.new()
		shape.points = points
		_hulls[key] = shape
	return _hulls[key]

static func _corners(list: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for p: Array in list:
		out.append(Vector3(p[0], p[1], p[2]))
	return out

const PIECES := PLACE + "pieces.json"  # Made by tests/shapes.gd with MAKE=1.
const OWN := ["umbrella_open", "ball"]  # What makes its solid shape itself, see belongings.gd and loose.gd.
static var _pieces := {}

## The solid shapes of a thing, or of one of its groups(). One tight hull is enough for most. What is hollow or crooked (a bucket,
## a tyre, a spade) has several, which lie on its surface: [points, ...] at a size.
static func solid(id: String, group := {}, size := 1.0) -> Array[ConvexPolygonShape3D]:
	var out: Array[ConvexPolygonShape3D] = []
	Kit.take()
	if _pieces.is_empty():
		_pieces = {"": []}
		if FileAccess.file_exists(PIECES):
			_pieces.merge(JSON.parse_string(FileAccess.get_file_as_string(PIECES)))
	var name_ := piece_name(id, group)
	if _pieces.has(name_):
		var mark := mark_of(id, group)
		if _pieces[name_]["of"] != mark:  # The model is newer.
			print("PIECES only now: ", name_)
			_pieces[name_] = {"of": mark, "hulls": cut_up(id, group)}
		for list: Array in _pieces[name_]["hulls"]:
			var points := PackedVector3Array()
			for i in range(0, list.size(), 3):
				points.append(Vector3(list[i], list[i + 1], list[i + 2]) * size)
			var shape := ConvexPolygonShape3D.new()
			shape.points = points
			out.append(shape)
	Kit.lock.unlock()
	if out.is_empty():
		var one := ConvexPolygonShape3D.new()
		one.points = hull_of(group, size).points if not group.is_empty() else hull(id, size).points
		out.append(one)
	return out

static func piece_name(id: String, group := {}) -> String:
	return id if group.is_empty() else "%s %s" % [id, group["parts"][0]]

static func meshes_of(id: String, group := {}) -> Array:
	var out := []
	var all := parts(id)
	for p: String in all:
		if group.is_empty() or p in group["parts"]:
			out.append(all[p])
	return out

## Changes when the model does.
static func mark_of(id: String, group := {}) -> String:
	var box := AABB()
	var many := 0
	for mesh: Mesh in meshes_of(id, group):
		many += Kit.corners(mesh).size() / 3
		box = mesh.get_aabb() if box.size == Vector3.ZERO else box.merge(mesh.get_aabb())
	return "%d %s" % [many, (box.size * 1000.0).round()]

## Cuts a thing into convex pieces: [[x, y, z, x, ...], ...].
static func cut_up(id: String, group := {}) -> Array:
	var whole := ArrayMesh.new()
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	var at := PackedVector3Array()
	for mesh: Mesh in meshes_of(id, group):
		at.append_array(Kit.corners(mesh))
	a[Mesh.ARRAY_VERTEX] = at
	whole.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var how := MeshConvexDecompositionSettings.new()
	how.max_concavity = 0.001
	how.max_convex_hulls = 24
	how.max_num_vertices_per_convex_hull = 24
	how.resolution = 200000
	var mi := MeshInstance3D.new()
	mi.mesh = whole
	mi.create_multiple_convex_collisions(how)
	var out := []
	for cs: CollisionShape3D in mi.find_children("*", "CollisionShape3D", true, false):
		var list := []
		for p in (cs.shape as ConvexPolygonShape3D).points:
			list.append_array([snappedf(p.x, 0.0001), snappedf(p.y, 0.0001), snappedf(p.z, 0.0001)])
		out.append(list)
	mi.free()
	return out

## The solid outside of one of the groups().
static func hull_of(group: Dictionary, size := 1.0) -> ConvexPolygonShape3D:
	var shape := ConvexPolygonShape3D.new()
	var points := _corners(group["skin"])
	for i in points.size():
		points[i] *= size
	shape.points = points
	return shape
