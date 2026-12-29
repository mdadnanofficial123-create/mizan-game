extends RefCounted
## Small modelling kit: faceted meshes that match the existing low-poly characters.

static var shop := ""  # Whose goods are being set out just now.
static var _mats := {}
## Tiles of the bigger world are built on a second thread. Whoever reads or fills a shared list of finished things holds this.
static var lock := Mutex.new()

## Takes the lock. The main thread never just waits for it: whoever holds it may be waiting for the graphics server, whose work
## the main thread does. So it does that work while it waits, or both would stand still for ever.
static func take() -> void:
	if aside():
		lock.lock()
		return
	var t := Time.get_ticks_usec()
	while not lock.try_lock():
		if Time.get_ticks_usec() - t > 400:  # Most often it is free again at once, and making the graphics card finish is dear.
			RenderingServer.force_sync()

static func mat(color: Color, rough := 0.9, plaster := false, glow := 0.0) -> StandardMaterial3D:
	take()
	var it := _safe_mat(color, rough, plaster, glow)
	lock.unlock()
	return it

static func _safe_mat(color: Color, rough := 0.9, plaster := false, glow := 0.0) -> StandardMaterial3D:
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
const SKINS := ["plaster", "concrete", "brick", "wood", "stone", "tiles", "metal", "fabric", "asphalt", "paving", "grass", "earth", "ceramic", "bark"]
const METRES := [3.0, 4.0, 2.0, 1.4, 2.4, 2.4, 1.6, 0.7, 3.0, 2.0, 2.0, 3.0, 1.2, 1.2]
static var _skins: Texture2DArray

static func skins() -> Texture2DArray:
	take()
	var it := _safe_skins()
	lock.unlock()
	return it

static func _safe_skins() -> Texture2DArray:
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
	take()
	var it := _safe_painted(rough)
	lock.unlock()
	return it

static func _safe_painted(rough: float) -> ShaderMaterial:
	rough = snappedf(rough, 0.1)
	var key := "painted|%s" % rough
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/surface.gdshader")
		m.set_shader_parameter("skins", skins())
		m.set_shader_parameter("patches", _noise(0.012))
		m.set_shader_parameter("metres", PackedFloat32Array(METRES + [1.0, 1.0]))
		m.set_shader_parameter("rough", rough)
		_mats[key] = m
	return _mats[key]

const SOFT := 14.0  # Metres over which the detailed version of a thing turns into the light one, see soft_change.gdshaderinc.

## The same surface with streaks of rain and dirt from the street, for walls outside. `part` 1 shows only what is closer than `reach`, 2 only what is not, up to `last`.
static func worn(m: ShaderMaterial, part := 0, reach := 42.0, last := 0.0, dirt := 1.0) -> ShaderMaterial:
	take()
	var it := _safe_worn(m, part, reach, last, dirt)
	lock.unlock()
	return it

static func _safe_worn(m: ShaderMaterial, part: int, reach: float, last: float, dirt: float) -> ShaderMaterial:
	var key := "worn|%d|%d|%.0f|%.0f|%.0f" % [m.get_instance_id(), part, reach, last, dirt]
	if not _mats.has(key):
		var copy: ShaderMaterial = m.duplicate()
		copy.set_shader_parameter("worn", dirt)
		if part > 0:
			copy.shader = load("res://assets/shaders/surface_soft.gdshader")
			copy.set_shader_parameter("part", part)
			copy.set_shader_parameter("reach", reach)
			copy.set_shader_parameter("soft", SOFT)
			copy.set_shader_parameter("last", last)
		_mats[key] = copy
	return _mats[key]

## A material that glows only after dark. Shared by name.
static func night_mat(id: String, day: Color, glow: Color, power: float) -> StandardMaterial3D:
	take()
	var it := _safe_night_mat(id, day, glow, power)
	lock.unlock()
	return it

static func _safe_night_mat(id: String, day: Color, glow: Color, power: float) -> StandardMaterial3D:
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
	take()
	var it := _safe_day_mat(id, color, power)
	lock.unlock()
	return it

static func _safe_day_mat(id: String, color: Color, power: float) -> StandardMaterial3D:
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
	take()
	var it := _safe_leaf(color, pin)
	lock.unlock()
	return it

static func _safe_leaf(color: Color, pin := -1.0) -> ShaderMaterial:
	var key := "leaf%s%s" % [color.to_html(), pin]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/foliage.gdshader")
		m.set_shader_parameter("tint", color)
		m.set_shader_parameter("pin", pin)
		_mats[key] = m
	return _mats[key]

static func water_mat(flow: Vector2, swell: float) -> ShaderMaterial:
	take()
	var it := _safe_water_mat(flow, swell)
	lock.unlock()
	return it

static func _safe_water_mat(flow: Vector2, swell: float) -> ShaderMaterial:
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
	take()
	var it := _safe_window_mat()
	lock.unlock()
	return it

static func _safe_window_mat() -> ShaderMaterial:
	if not _mats.has("window"):
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/window.gdshader")
		_mats["window"] = m
	return _mats["window"]

## The fronts of the far city.
static func tower_mat() -> ShaderMaterial:
	take()
	var it := _safe_tower_mat()
	lock.unlock()
	return it

static func _safe_tower_mat() -> ShaderMaterial:
	if not _mats.has("tower"):
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/tower.gdshader")
		_mats["tower"] = m
	return _mats["tower"]

## Turns the lights of the city up or down. `amount` is 0 by day and 1 at night.
static var night := 0.0  # How dark it is, for things that are made later.

static func set_night(amount: float) -> void:
	take()
	_safe_set_night(amount)
	lock.unlock()

static func _safe_set_night(amount: float) -> void:
	night = amount
	load("res://scripts/world/car.gd").set_night(amount)
	window_mat().set_shader_parameter("night", amount)
	tower_mat().set_shader_parameter("night", amount)
	for key: String in _mats:
		if key.begins_with("night_"):
			_mats[key].emission_energy_multiplier = amount * float(_mats[key].get_meta("power"))
		elif key.begins_with("day_"):
			_mats[key].emission_energy_multiplier = (1.0 - amount * 0.96) * float(_mats[key].get_meta("power"))

## Asphalt, or paving when `slab` gives the size of the stones in metres.
static func ground_mat(color: Color, slab := 0.0) -> ShaderMaterial:
	take()
	var it := _safe_ground_mat(color, slab)
	lock.unlock()
	return it

static func _safe_ground_mat(color: Color, slab := 0.0) -> ShaderMaterial:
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

## Grass seen from above, for hills.
static func lawn_mat(color: Color) -> ShaderMaterial:
	var m: ShaderMaterial = ground_mat(color).duplicate()
	m.set_shader_parameter("kind", 10.0)
	m.set_shader_parameter("metres", 2.0)
	return m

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
	return shaped(tris, normals)

static func put(parent: Node, mesh: Mesh, m: Material, pos := Vector3.ZERO, solid := false) -> MeshInstance3D:
	pace()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	if solid:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var shape := real(mesh).create_trimesh_shape()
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

## How high the ground is where a ray hit it. Stairs are often a smooth slope for the body: "steps" on it says where the treads are
## that one sees ({from, way, run, rise, count}, in the space of its parent), and feet stand on those.
static func tread(hit: Dictionary) -> float:
	var c: Object = hit["collider"]
	if c == null or not c.has_meta("steps"):
		return hit["position"].y
	var s: Dictionary = c.get_meta("steps")
	var t: Transform3D = c.get_parent().global_transform
	var top: Vector3 = t * (s["from"] as Vector3)
	var x := ((hit["position"] as Vector3) - top).dot((t.basis * (s["way"] as Vector3)).normalized())
	return top.y - clampf(floorf(x / float(s["run"])) + 1.0, 0.0, float(s["count"])) * float(s["rise"])

static func box(parent: Node, size: Vector3, pos: Vector3, m: Material, solid := false) -> MeshInstance3D:
	var mi := put(parent, cuboid(size), m, pos)
	if solid:
		block(mi, size)
	return mi

static var _boxes := {}

## A box with softened edges that catch the light. Walls, floors and thin sheets stay sharp, so that they join without a gap.
static func cuboid(size: Vector3) -> Mesh:
	take()
	var it := _safe_cuboid(size)
	lock.unlock()
	return it

static func _safe_cuboid(size: Vector3) -> Mesh:
	var low := minf(size.x, minf(size.y, size.z))
	var longest := size[size.max_axis_index()]
	var second := size.x + size.y + size.z - low - longest
	if low < 0.03 or longest < 0.05 or (longest > 3.5 and second > 1.2) or longest > 14.0:
		return sharp_box(size)
	var key := size.snapped(Vector3.ONE * 0.001)
	if not _boxes.has(key):
		_boxes[key] = _cached(_soft_box(size, clampf(low * 0.15, 0.004, 0.028)))
	return _boxes[key] if building else real(_boxes[key])

static var _unit := []

static func sharp_box(size: Vector3) -> Mesh:
	if _unit.size() == 0:
		var b := BoxMesh.new()
		b.size = Vector3.ONE
		var a := b.get_mesh_arrays()
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		for k: int in a[Mesh.ARRAY_INDEX]:
			v.append(a[Mesh.ARRAY_VERTEX][k])
			n.append(a[Mesh.ARRAY_NORMAL][k])
		_unit = [v, n]
	var mesh := shaped(Transform3D(Basis.from_scale(size), Vector3.ZERO) * (_unit[0] as PackedVector3Array), _unit[1])
	mesh.set_meta("box", AABB(-size / 2.0, size))
	return mesh

static func _soft_box(size: Vector3, r: float) -> ArrayMesh:
	var h := size / 2.0
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	# Every corner has three points, one on each face. The strips between them blend from one face to the next.
	var at := func(s: Vector3, axis: int) -> Vector3:
		var p := s * (h - Vector3.ONE * r)
		p[axis] = s[axis] * h[axis]
		return p
	var quad := func(p: Array, m: Array) -> void:
		var out: Vector3 = m[0] + m[1] + m[2] + m[3]
		var order := [0, 1, 2, 0, 2, 3]
		if ((p[2] as Vector3) - p[0]).cross((p[1] as Vector3) - p[0]).dot(out) < 0.0:
			order.reverse()
		for i: int in order:
			v.append(p[i])
			n.append(m[i])
	for axis in 3:
		var u := (axis + 1) % 3
		var w := (axis + 2) % 3
		for side: float in [-1.0, 1.0]:
			var face := Vector3.ZERO
			face[axis] = side
			var c := []
			for k: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var s := face
				s[u] = k.x
				s[w] = k.y
				c.append(at.call(s, axis))
			quad.call(c, [face, face, face, face])
		for a: float in [-1.0, 1.0]:  # The four edges along this axis.
			for b: float in [-1.0, 1.0]:
				var s0 := Vector3.ZERO
				s0[u] = a
				s0[w] = b
				var s1 := s0
				s0[axis] = -1.0
				s1[axis] = 1.0
				var nu := Vector3.ZERO
				nu[u] = a
				var nw := Vector3.ZERO
				nw[w] = b
				quad.call([at.call(s0, u), at.call(s1, u), at.call(s1, w), at.call(s0, w)], [nu, nu, nw, nw])
	for i in 8:
		var s := Vector3(1 if i & 1 else -1, 1 if i & 2 else -1, 1 if i & 4 else -1)
		var p := [at.call(s, 0), at.call(s, 1), at.call(s, 2)]
		var m := [Vector3(s.x, 0, 0), Vector3(0, s.y, 0), Vector3(0, 0, s.z)]
		if ((p[2] as Vector3) - p[0]).cross((p[1] as Vector3) - p[0]).dot(s) < 0.0:
			p.reverse()
			m.reverse()
		v.append_array(PackedVector3Array(p))
		n.append_array(PackedVector3Array(m))
	return shaped(v, n)

static func shaped(v: PackedVector3Array, n: PackedVector3Array) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	var mesh := ArrayMesh.new()
	mesh.set_meta("plain", a)  # Kept for joining, which is quicker than asking the graphics card for it.
	if building:
		_drafts.append(mesh)
	else:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return mesh

## While the city is being built most pieces are joined into bigger ones and thrown away. They only go to the
## graphics card if they are still in use at the end, which saves half of the loading time.
static var building: bool:  # Only true for the thread that builds.
	get:
		return _builder == OS.get_thread_caller_id()
	set(on):
		_builder = OS.get_thread_caller_id() if on else -1
static var _builder := -1
static var _drafts: Array[ArrayMesh] = []

## Sends a mesh to the graphics card now, for code that needs its surfaces.
static func real(mesh: Mesh) -> Mesh:
	take()
	var it := _safe_real(mesh)
	lock.unlock()
	return it

static func _safe_real(mesh: Mesh) -> Mesh:
	if mesh.get_surface_count() == 0 and mesh.has_meta("plain"):
		(mesh as ArrayMesh).add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mesh.get_meta("plain"))
	return mesh

static func finish() -> void:
	building = false
	while _drafts.size() > 0:
		var mesh: ArrayMesh = _drafts.pop_back()
		if mesh.get_reference_count() > (2 if mesh.has_meta("cached") else 1):
			if mesh.has_meta("cached"):
				real(mesh)
			else:
				_safe_real(mesh)  # Nobody else knows it yet, so nobody has to wait while it is sent.
			# The graphics card has it now, and a second copy would only fill the memory. Not so for pieces that are used
			# again: the city is built anew after the main menu, and is joined together from them.
			if not mesh.has_meta("cached"):
				mesh.remove_meta("plain")
			breathe()

## True on the second thread, which builds tiles of the island during play.
static func aside() -> bool:
	return OS.get_thread_caller_id() != OS.get_main_thread_id()

static var rush := false  # Somebody stands where nothing is yet.

## What the second thread sends to the graphics card is worked off by the main one, so it goes in small portions.
static func breathe() -> void:
	if not rush and aside():
		OS.delay_usec(1200)

static var _worked := 0

## The second thread works in short stretches with a rest after each. Everything it makes is also entered into the lists of the
## engine by the main thread, and a whole street of houses at once was a picture of 30 to 50 ms.
static func pace() -> void:
	if rush or not aside():
		return
	var now := Time.get_ticks_usec()
	if now - _worked > 6000:  # It comes from a rest, or from other work.
		_worked = now
	elif now - _worked > STRETCH:
		OS.delay_usec(REST)
		_worked = Time.get_ticks_usec()

const STRETCH := 1000  # Microseconds of work,
const REST := 2000  # and of rest.

static var _read := {}

## The corners of a mesh. Asking the graphics card makes the whole game wait, so models from files are asked once.
static func arrays(mesh: Mesh, s: int) -> Array:
	if mesh is PrimitiveMesh:
		return (mesh as PrimitiveMesh).get_mesh_arrays()
	if mesh.resource_path == "":
		return mesh.surface_get_arrays(s)
	var key := "%s|%d" % [mesh.resource_path, s]
	take()
	var it: Array = _read.get(key, [])
	lock.unlock()
	if it.is_empty():
		it = mesh.surface_get_arrays(s)  # Not under the lock: it waits for the main thread, which may be waiting for the lock.
		take()
		_read[key] = it
		lock.unlock()
	return it

## For the bots, which have no screen (LEAN_MESHES=1): joined shapes are worked out in full but only their outline is kept. A city
## then needs a fraction of the memory. Tests that look at shapes, such as solid and signs, must run without it.
static var lean := DisplayServer.get_name() == "headless" and OS.has_environment("LEAN_MESHES")

static func outline(v: PackedVector3Array) -> Mesh:
	var box := AABB(v[0], Vector3.ZERO)
	for p in v:
		box = box.expand(p)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([box.position, box.end, box.position + Vector3(box.size.x, 0, 0)])
	a[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return mesh

static func _cached(mesh: ArrayMesh) -> ArrayMesh:
	mesh.set_meta("cached", true)
	return mesh

## The size of a mesh, also of one that is not on the graphics card yet.
static func bounds(mesh: Mesh) -> AABB:
	if mesh.get_surface_count() > 0 or not mesh.has_meta("plain"):
		return mesh.get_aabb()
	if not mesh.has_meta("box"):
		var v: PackedVector3Array = mesh.get_meta("plain")[Mesh.ARRAY_VERTEX]
		var box := AABB(v[0] if v.size() > 0 else Vector3.ZERO, Vector3.ZERO)
		for p in v:
			box = box.expand(p)
		mesh.set_meta("box", box)
	return mesh.get_meta("box")

static var _faces := {}

## The corners of a mesh, three for each triangle, also of one that is not on the graphics card yet. Models from files are asked once.
static func corners(mesh: Mesh) -> PackedVector3Array:
	if mesh.get_surface_count() == 0 and mesh.has_meta("plain"):
		return mesh.get_meta("plain")[Mesh.ARRAY_VERTEX]
	if mesh.resource_path == "":
		return mesh.get_faces()
	take()
	var it: PackedVector3Array = _faces.get(mesh, PackedVector3Array())
	lock.unlock()
	if it.is_empty():
		it = mesh.get_faces()  # Not under the lock, see `arrays`.
		take()
		_faces[mesh] = it
		lock.unlock()
	return it

static func block(parent: Node, size: Vector3, pos := Vector3.ZERO) -> StaticBody3D:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.position = pos
	body.add_child(cs)
	parent.add_child(body)
	return body

## Revolves a profile of (radius, height) points around the Y axis. It is round and smooth, with an edge only
## where the profile has a sharp corner. Fewer than seven sides are meant as they are and stay flat.
static func lathe(profile: Array, seg := 12) -> ArrayMesh:
	var widest := 0.0
	for p: Vector2 in profile:
		widest = maxf(widest, p.x)
	var flat := seg < 7 and widest > 0.04
	if not flat:
		seg = maxi(seg, 8 if widest < 0.03 else (12 if widest < 0.08 else (18 if widest < 0.4 else 28)))
	var rows := profile.size() - 1
	var lean: Array[Vector2] = []  # Which way each part of the outline looks.
	for i in rows:
		var d: Vector2 = (profile[i + 1] as Vector2) - (profile[i] as Vector2)
		lean.append(Vector2(d.y, -d.x).normalized())
	var t := PackedVector3Array()
	var normals := PackedVector3Array()
	var round_ := PackedVector2Array()
	for s in seg + 1:
		round_.append(Vector2(cos(TAU * s / seg), sin(TAU * s / seg)))
	for i in rows:
		var a: Vector2 = profile[i]
		var b: Vector2 = profile[i + 1]
		if a.is_equal_approx(b):
			continue
		var na := lean[i]
		var nb := lean[i]
		if i > 0 and lean[i - 1].dot(lean[i]) > 0.72:
			na = (lean[i - 1] + lean[i]).normalized()
		if i < rows - 1 and lean[i + 1].dot(lean[i]) > 0.72:
			nb = (lean[i + 1] + lean[i]).normalized()
		for s in seg:
			var c0 := round_[s]
			var c1 := round_[s + 1]
			var m0 := c0 if not flat else (c0 + c1).normalized()
			var m1 := c1 if not flat else m0
			var p0 := Vector3(c0.x * a.x, a.y, c0.y * a.x)
			var p2 := Vector3(c1.x * b.x, b.y, c1.y * b.x)
			var n0 := Vector3(m0.x * na.x, na.y, m0.y * na.x)
			var n2 := Vector3(m1.x * nb.x, nb.y, m1.y * nb.x)
			if a.x > 0.0001:
				t.append_array([p0, Vector3(c1.x * a.x, a.y, c1.y * a.x), p2])
				normals.append_array([n0, Vector3(m1.x * na.x, na.y, m1.y * na.x), n2])
			if b.x > 0.0001:
				t.append_array([p0, p2, Vector3(c0.x * b.x, b.y, c0.y * b.x)])
				normals.append_array([n0, n2, Vector3(m0.x * nb.x, nb.y, m0.y * nb.x)])
	var mesh := shaped(t, normals)
	var low: float = profile[0].y
	var high := low
	for p: Vector2 in profile:
		low = minf(low, p.y)
		high = maxf(high, p.y)
	mesh.set_meta("box", AABB(Vector3(-widest, low, -widest), Vector3(widest * 2.0, high - low, widest * 2.0)))
	return mesh

## A tapered limb between two points.
static func limb(parent: Node, a: Vector3, b: Vector3, ra: float, rb: float, m: Material, seg := 7) -> MeshInstance3D:
	var l := a.distance_to(b)
	var mesh := lathe([Vector2(0, -ra * 0.5), Vector2(ra * 0.8, -ra * 0.25), Vector2(ra, 0), Vector2(rb, l), Vector2(rb * 0.8, l + rb * 0.25), Vector2(0, l + rb * 0.5)], seg)
	var mi := put(parent, mesh, m, a)
	var y := (b - a).normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	mi.basis = Basis(x, y, x.cross(y))
	return mi

static var _balls := {}
static var _blobs := {}

static func blob(parent: Node, pos: Vector3, size: Vector3, m: Material, seg := 9, bumpy := 0.0) -> MeshInstance3D:
	take()
	var it := _safe_blob(parent, pos, size, m, seg, bumpy)
	lock.unlock()
	return it

static func _safe_blob(parent: Node, pos: Vector3, size: Vector3, m: Material, seg := 9, bumpy := 0.0) -> MeshInstance3D:
	var key := [size.snapped(Vector3.ONE * 0.0005), seg, bumpy]
	if _blobs.has(key):
		return put(parent, _blobs[key] if building else real(_blobs[key]), m, pos)
	var big := size[size.max_axis_index()]
	var around := maxi(seg, 10 if big < 0.06 else (16 if big < 0.4 else 24))
	if not _balls.has(around):
		var sm := SphereMesh.new()
		sm.radial_segments = around
		@warning_ignore("integer_division")
		sm.rings = maxi(6, around / 2)
		sm.radius = 1.0
		sm.height = 2.0
		_balls[around] = sm.get_faces()
	var f: PackedVector3Array = (_balls[around] as PackedVector3Array).duplicate()
	var n := PackedVector3Array()
	n.resize(f.size())
	for i in f.size():
		var p := f[i]
		n[i] = (p / size).normalized()
		var k := 1.0
		if bumpy > 0.0:
			var a := p.x * 11.0 + p.y * 7.0
			var b := p.z * 9.0 + p.y * 5.0
			k += bumpy * sin(a) * cos(b)
			var slope := Vector3(11.0 * cos(a) * cos(b), 7.0 * cos(a) * cos(b) - 5.0 * sin(a) * sin(b), -9.0 * sin(a) * sin(b)) * bumpy
			n[i] = ((p - (slope - p * slope.dot(p)) / k) / size).normalized()
		f[i] = p * size * k
	_blobs[key] = _cached(shaped(f, n))
	_blobs[key].set_meta("box", AABB(-size * (1.0 + bumpy), size * 2.0 * (1.0 + bumpy)))
	return put(parent, _blobs[key], m, pos)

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
