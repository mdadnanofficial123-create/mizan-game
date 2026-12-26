extends RefCounted
## Small modelling kit: faceted meshes that match the existing low-poly characters.

static var _mats := {}

static func mat(color: Color, rough := 0.9, plaster := false, glow := 0.0) -> StandardMaterial3D:
	var key := "%s|%s|%s|%s" % [color.to_html(), rough, plaster, glow]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if plaster:
		m.normal_enabled = true
		m.normal_texture = _noise(0.02, true)
		m.normal_scale = 0.22
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE * 0.35
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
	_mats[key] = m
	return m

# --- Textures ----------------------------------------------------------------

## The surfaces made by tools/make_textures.py, in this order, and how many metres each picture covers.
const SKINS := ["plaster", "concrete", "brick", "wood", "stone", "tiles", "metal", "fabric", "asphalt", "paving", "grass", "earth", "ceramic"]
const METRES := [3.0, 4.0, 2.0, 1.4, 2.4, 2.4, 1.6, 0.7, 3.0, 2.0, 2.0, 3.0, 1.2]
static var _skins: Texture2DArray

static func skins() -> Texture2DArray:
	if _skins == null:
		var all: Array[Image] = []
		for id: String in SKINS:
			var im: Image = (load("res://assets/textures/%s.png" % id) as Image).duplicate()
			im.convert(Image.FORMAT_RGBA8)
			im.generate_mipmaps()
			all.append(im)
		_skins = Texture2DArray.new()
		_skins.create_from_images(all)
	return _skins

## Which texture suits a piece, from its colour and size. 0 is none, else the place in SKINS plus one.
static func skin_for(color: Color, rough: float, plaster: bool, size: Vector3) -> int:
	var longest := size[size.max_axis_index()]
	if longest < 0.22:
		return 0
	if minf(size.x, size.z) < 0.13 and size.y > 1.6 and longest < 3.0 and color.s > 0.25 and rough > 0.4:
		return 4  # Doors.
	var flat := size.y < 0.4 and minf(size.x, size.z) > 1.0
	if color.h > 0.17 and color.h < 0.45 and color.s > 0.25 and rough > 0.7 and flat:
		return 11
	if color.h > 0.035 and color.h < 0.13 and color.s > 0.27 and color.s < 0.68 and color.v < 0.72 and rough > 0.45:
		return 6 if size.y > 0.8 and size.y < 4.0 and minf(size.x, size.z) > 4.0 else 4
	if (color.h < 0.05 or color.h > 0.95) and color.s > 0.4 and color.v < 0.85 and rough > 0.6 and minf(size.x, size.z) > 1.2:
		return 6 if size.y > 0.8 else 8
	if rough <= 0.55:
		return 7 if color.s < 0.25 and color.v < 0.8 else (13 if color.s < 0.12 and longest > 1.5 and rough > 0.3 else 0)
	if flat and color.s > 0.45 and color.v < 0.75:
		return 8
	if flat and color.h > 0.05 and color.h < 0.15 and color.s > 0.2:
		return 12 if maxf(size.x, size.z) > 14.0 else 8
	if flat and size.y < 0.12 and color.s < 0.2 and color.v > 0.55 and longest > 2.5 and longest < 40.0:
		return 13
	# All pieces of a wall, also the small ones round a door, get the same stone.
	if size.y > 0.4 and longest > 0.9 and (longest > 3.5 or minf(size.x, size.z) < 0.45) and rough > 0.7 and not plaster and color.v < 0.9:
		if color.s < 0.09:
			return 2
		if color.h < 0.06 and color.s > 0.3:
			return 3
		return [3, 5, 1, 1, 1, 5, 3][absi(hash(color.to_html())) % 7]
	if color.s < 0.12 and color.v < 0.8 and longest > 0.6:
		return 2
	return 1 if longest > 0.9 and rough > 0.6 and color.s < 0.3 else 0

## Takes its colour from the corners of the mesh, and the texture from their alpha. Many pieces can share it.
static func painted(rough: float) -> ShaderMaterial:
	rough = snappedf(rough, 0.1)
	var key := "painted|%s" % rough
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/surface.gdshader")
		m.set_shader_parameter("skins", skins())
		m.set_shader_parameter("patches", _noise(0.012))
		m.set_shader_parameter("metres", PackedFloat32Array(METRES + [1.0, 1.0, 1.0]))
		m.set_shader_parameter("rough", rough)
		_mats[key] = m
	return _mats[key]

## A material that glows only after dark. Shared by name.
static func night_mat(id: String, day: Color, glow: Color, power: float) -> StandardMaterial3D:
	var key := "night_" + id
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = day
		m.roughness = 0.4
		m.emission_enabled = true
		m.emission = glow
		m.emission_energy_multiplier = 0.0
		m.set_meta("power", power)
		_mats[key] = m
	return _mats[key]

## The opposite: glows by day and goes dark at night.
static func day_mat(id: String, color: Color, power: float) -> StandardMaterial3D:
	var key := "day_" + id
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(color, 1.0).darkened(0.6)
		m.roughness = 0.2
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = power
		m.set_meta("power", power)
		_mats[key] = m
	return _mats[key]

## Leaves that move with the wind. With `pin`, cloth that hangs from that height.
static func leaf(color: Color, pin := -1.0) -> ShaderMaterial:
	var key := "leaf%s%s" % [color.to_html(), pin]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/foliage.gdshader")
		m.set_shader_parameter("tint", color)
		m.set_shader_parameter("pin", pin)
		_mats[key] = m
	return _mats[key]

static func water_mat(flow: Vector2, swell: float) -> ShaderMaterial:
	var key := "water%s%s" % [flow, swell]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/water.gdshader")
		m.set_shader_parameter("flow", flow)
		m.set_shader_parameter("swell", swell)
		m.set_shader_parameter("ripple", _noise(0.02, true))
		_mats[key] = m
	return _mats[key]

static func window_mat() -> ShaderMaterial:
	if not _mats.has("window"):
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/window.gdshader")
		_mats["window"] = m
	return _mats["window"]

## Turns the lights of the city up or down. `amount` is 0 by day and 1 at night.
static func set_night(amount: float) -> void:
	window_mat().set_shader_parameter("night", amount)
	for key: String in _mats:
		if key.begins_with("night_"):
			_mats[key].emission_energy_multiplier = amount * float(_mats[key].get_meta("power"))
		elif key.begins_with("day_"):
			_mats[key].emission_energy_multiplier = (1.0 - amount * 0.96) * float(_mats[key].get_meta("power"))

## Asphalt, or paving when `slab` gives the size of the stones in metres.
static func ground_mat(color: Color, slab := 0.0) -> ShaderMaterial:
	var key := "ground%s%s" % [color.to_html(), slab]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/ground.gdshader")
		m.set_shader_parameter("tint", color)
		m.set_shader_parameter("grain", _noise(0.012))
		m.set_shader_parameter("slab", slab)
		m.set_shader_parameter("skins", skins())
		m.set_shader_parameter("kind", 9.0 if slab > 0.0 else 8.0)
		m.set_shader_parameter("metres", 2.0 if slab > 0.0 else 3.0)
		_mats[key] = m
	return _mats[key]

static func _noise(freq: float, as_normal := false) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.frequency = freq
	n.fractal_octaves = 5
	var t := NoiseTexture2D.new()
	t.noise = n
	t.seamless = true
	t.as_normal_map = as_normal
	t.bump_strength = 6.0
	return t

## Builds a mesh with one normal per face from a triangle soup.
static func faceted(tris: PackedVector3Array) -> ArrayMesh:
	var normals := PackedVector3Array()
	normals.resize(tris.size())
	for i in range(0, tris.size(), 3):
		var n := (tris[i + 2] - tris[i]).cross(tris[i + 1] - tris[i]).normalized()
		normals[i] = n
		normals[i + 1] = n
		normals[i + 2] = n
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = tris
	a[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return mesh

static func put(parent: Node, mesh: Mesh, m: Material, pos := Vector3.ZERO, solid := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	if solid:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var shape := mesh.create_trimesh_shape()
		shape.backface_collision = true
		cs.shape = shape
		body.add_child(cs)
		mi.add_child(body)
	return mi

## Not drawn beyond `end`. It fades over the last `margin` metres, so nothing disappears at once.
static func fade_far(n: GeometryInstance3D, end: float, margin: float) -> void:
	n.visibility_range_end = end
	n.visibility_range_end_margin = margin
	n.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF

static func box(parent: Node, size: Vector3, pos: Vector3, m: Material, solid := false) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	var mi := put(parent, b, m, pos)
	if solid:
		block(mi, size)
	return mi

static func block(parent: Node, size: Vector3, pos := Vector3.ZERO) -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.position = pos
	body.add_child(cs)
	parent.add_child(body)

## Revolves a profile of (radius, height) points around the Y axis.
static func lathe(profile: Array, seg := 12) -> ArrayMesh:
	var t := PackedVector3Array()
	for i in profile.size() - 1:
		var a: Vector2 = profile[i]
		var b: Vector2 = profile[i + 1]
		for s in seg:
			var d0 := Vector3(cos(TAU * s / seg), 0, sin(TAU * s / seg))
			var d1 := Vector3(cos(TAU * (s + 1) / seg), 0, sin(TAU * (s + 1) / seg))
			var p := [d0 * a.x + Vector3.UP * a.y, d1 * a.x + Vector3.UP * a.y, d1 * b.x + Vector3.UP * b.y, d0 * b.x + Vector3.UP * b.y]
			if a.x > 0.0001:
				t.append_array([p[0], p[1], p[2]])
			if b.x > 0.0001:
				t.append_array([p[0], p[2], p[3]])
	return faceted(t)

## A tapered limb between two points.
static func limb(parent: Node, a: Vector3, b: Vector3, ra: float, rb: float, m: Material, seg := 7) -> MeshInstance3D:
	var l := a.distance_to(b)
	var mesh := lathe([Vector2(0, -ra * 0.5), Vector2(ra * 0.8, -ra * 0.25), Vector2(ra, 0), Vector2(rb, l), Vector2(rb * 0.8, l + rb * 0.25), Vector2(0, l + rb * 0.5)], seg)
	var mi := put(parent, mesh, m, a)
	var y := (b - a).normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	mi.basis = Basis(x, y, x.cross(y))
	return mi

static func blob(parent: Node, pos: Vector3, size: Vector3, m: Material, seg := 9, bumpy := 0.0) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radial_segments = seg
	@warning_ignore("integer_division")
	sm.rings = maxi(4, seg / 2)
	sm.radius = 1.0
	sm.height = 2.0
	var f := sm.get_faces()
	for i in f.size():
		var k := 1.0 + bumpy * sin(f[i].x * 11.0 + f[i].y * 7.0) * cos(f[i].z * 9.0 + f[i].y * 5.0)
		f[i] = f[i] * size * k
	return put(parent, faceted(f), m, pos)

## A wall w wide and h high, t thick, with pointed arches cut up from the floor.
## Each opening is Vector3(centre x, width, height).
static func arch_wall(w: float, h: float, t: float, openings: Array) -> ArrayMesh:
	var o := PackedVector2Array([Vector2(-w / 2, 0)])
	for op: Vector3 in openings:
		var r := op.y / 2.0
		var spring := op.z - r * 1.25
		o.append(Vector2(op.x - r, 0))
		for i in range(0, 15):
			var k := i / 14.0
			var x := lerpf(-r, r, k)
			o.append(Vector2(op.x + x, spring + r * 1.25 * pow(1.0 - pow(absf(x) / r, 1.9), 0.62)))
		o.append(Vector2(op.x + r, 0))
	o.append(Vector2(w / 2, 0))
	o.append(Vector2(w / 2, h))
	o.append(Vector2(-w / 2, h))
	return extrude(o, t)

static func extrude(o: PackedVector2Array, t: float) -> ArrayMesh:
	var tris := PackedVector3Array()
	var idx := Geometry2D.triangulate_polygon(o)
	var f := Vector3(0, 0, t / 2)
	var v := func(i: int, z: Vector3) -> Vector3: return Vector3(o[i].x, o[i].y, 0) + z
	var flip := not Geometry2D.is_polygon_clockwise(o)
	for i in range(0, idx.size(), 3):
		var q := [idx[i], idx[i + 1], idx[i + 2]]
		# Order by winding so both faces point outwards.
		var area := (o[q[1]] - o[q[0]]).cross(o[q[2]] - o[q[0]])
		if area > 0:
			q.reverse()
		tris.append_array([v.call(q[0], f), v.call(q[1], f), v.call(q[2], f)])
		tris.append_array([v.call(q[2], -f), v.call(q[1], -f), v.call(q[0], -f)])
	for i in o.size():
		var j := (i + 1) % o.size()
		var quad := [v.call(i, -f), v.call(j, -f), v.call(j, f), v.call(i, f)]
		if not flip:
			quad.reverse()
		tris.append_array([quad[0], quad[2], quad[1], quad[0], quad[3], quad[2]])
	return faceted(tris)

static func crescent(parent: Node, pos: Vector3, r: float, m: Material) -> void:
	var o := PackedVector2Array()
	for i in 19:
		var a := lerpf(0.75, TAU - 0.75, i / 18.0) + PI / 2
		o.append(Vector2(cos(a), sin(a)) * r)
	for i in range(1, 18):
		var a := lerpf(TAU - 0.95, 0.95, i / 18.0) + PI / 2
		o.append(Vector2(cos(a), sin(a)) * r * 0.74 + Vector2(0, r * 0.26))
	put(parent, extrude(o, r * 0.18), m, pos)

static func label(parent: Node, text: String, pos: Vector3, size := 48) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.position = pos
	l.font_size = size
	l.pixel_size = 0.004
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.outline_size = 10
	l.modulate = Color("fff3d9")
	l.outline_modulate = Color(0.16, 0.08, 0.06, 0.9)
	parent.add_child(l)
	return l
