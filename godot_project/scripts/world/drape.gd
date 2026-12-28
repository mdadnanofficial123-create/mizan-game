extends Node3D
## Cloth that nothing holds any more: a net of points that falls, folds over what lies there and stays. As soon as it lies still
## its folds are kept as a plain mesh: it cannot tremble or sink any more and costs nothing. For the roof of a stall and any other cloth.

const BEAT := 0.25  # Seconds from look to look at how far it has moved.
const STILL := 0.03  # Metres that the fastest point may go in one of them.
const COARSE := 0.015  # Metres.
const LONGEST := 4.0  # Seconds. Then the folds are kept as soon as it no longer falls.

static var live := 0  # That are falling now. Each costs as much as twenty boards.

var sheet := []  # Its mesh as arrays.
var soft: SoftBody3D
var age := 0.0
var beat := BEAT
var calm := 0
var last := PackedVector3Array()

static var _look: ShaderMaterial

static func look() -> ShaderMaterial:
	if _look == null:
		_look = ShaderMaterial.new()
		_look.shader = load("res://assets/shaders/drape.gdshader")
	return _look

## The same cloth with as few points as keep it within COARSE of what one saw hanging there: falling it costs a third. Worked out once.
static func light(mesh: Mesh) -> Mesh:
	if not mesh.has_meta("light"):
		mesh.set_meta("light", lighter(mesh))
	return mesh.get_meta("light")

## Touches nothing shared: it may run on any thread.
static func lighter(mesh: Mesh, known := []) -> Mesh:
	var data := known.duplicate() if known else mesh.surface_get_arrays(0)
	if data[Mesh.ARRAY_INDEX] == null:  # A torn piece: its corners must know each other, or it falls to dust.
		var st := SurfaceTool.new()
		st.create_from_arrays(data)
		st.index()
		data = st.commit_to_arrays()
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, data)
	im.generate_lods(60.0, 0.0, [])
	var index: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	for i in im.get_surface_lod_count(0):
		if im.get_surface_lod_size(0, i) <= COARSE:
			index = im.get_surface_lod_indices(0, i)
	var number := {}  # Only the points that are still used, each once.
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var tones := PackedColorArray()
	var fresh := PackedInt32Array()
	for k in index:
		if not number.has(k):
			number[k] = points.size()
			points.append(data[Mesh.ARRAY_VERTEX][k])
			if data[Mesh.ARRAY_NORMAL] != null:
				normals.append(data[Mesh.ARRAY_NORMAL][k])
			if data[Mesh.ARRAY_COLOR] != null:
				tones.append(data[Mesh.ARRAY_COLOR][k])
		fresh.append(number[k])
	out[Mesh.ARRAY_VERTEX] = points
	out[Mesh.ARRAY_NORMAL] = normals if normals.size() > 0 else null
	out[Mesh.ARRAY_COLOR] = tones if tones.size() > 0 else null
	out[Mesh.ARRAY_INDEX] = fresh
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	made.set_meta("arrays", out)  # To read them back from the graphics card is slow.
	return made

## `mask`: what it falls on. `push` is a speed.
static func fall(parent: Node, mesh: Mesh, place: Transform3D, kilos: float, push: Vector3, mask: int) -> Node3D:
	mesh = light(mesh)
	var it := new()
	it.position = place.origin
	parent.add_child(it)
	var c := SoftBody3D.new()
	c.mesh = mesh
	c.material_override = look()
	c.collision_layer = 0
	c.collision_mask = mask
	c.total_mass = maxf(0.3, kilos)
	c.linear_stiffness = 0.6
	c.damping_coefficient = 0.06
	c.drag_coefficient = 0.4
	c.simulation_precision = 3
	c.top_level = true
	c.transform = place
	it.add_child(c)
	it.soft = c
	it.sheet = mesh.get_meta("arrays")
	live += 1
	c.apply_central_impulse(push * c.total_mass)
	return it

func lies() -> bool:
	return soft == null

func _exit_tree() -> void:
	if soft and is_queued_for_deletion():
		live -= 1
		soft = null

func points() -> PackedVector3Array:
	var out := PackedVector3Array()
	if soft == null:
		var kept := get_child(0) as MeshInstance3D
		return kept.global_transform * (kept.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	out.resize((sheet[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	for i in out.size():
		out[i] = PhysicsServer3D.soft_body_get_point_global_position(soft.get_physics_rid(), i)
	return out

func _physics_process(delta: float) -> void:
	age += delta
	beat -= delta
	if beat > 0.0:
		return
	beat += BEAT
	var now := points()
	var mid := Vector3.ZERO
	var most := 0.0
	var fell := 0.0
	for i in now.size():
		mid += now[i]
		if last.size() == now.size():
			most = maxf(most, now[i].distance_to(last[i]))
			fell += last[i].y - now[i].y
	global_position = mid / now.size()  # Where it really is, for whoever asks how far away it lies.
	var first := last.is_empty()
	last = now
	if first or age < 1.0:
		return
	calm = calm + 1 if most < STILL else 0
	if calm >= 2 or age > LONGEST and absf(fell) / now.size() < STILL:
		keep(now)

## The folds as they are now stay for good.
func keep(at: PackedVector3Array) -> void:
	var space := get_world_3d().direct_space_state
	for i in at.size():  # A point that was pushed into the ground comes up to it again.
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at[i] + Vector3(0, 0.12, 0), at[i], 1))
		if not hit.is_empty() and hit["normal"].y > 0.7:
			at[i] = hit["position"]
	var data := sheet
	var index: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var corners := PackedVector3Array()
	corners.resize(at.size())
	var normals := PackedVector3Array()
	normals.resize(at.size())
	for i in at.size():
		corners[i] = at[i] - global_position
	for t in range(0, index.size(), 3):
		var way := (corners[index[t + 2]] - corners[index[t]]).cross(corners[index[t + 1]] - corners[index[t]])
		for k in 3:
			normals[index[t + k]] += way
	for i in normals.size():
		normals[i] = normals[i].normalized() if normals[i].length_squared() > 1e-12 else Vector3.UP
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = corners
	out[Mesh.ARRAY_NORMAL] = normals
	out[Mesh.ARRAY_COLOR] = data[Mesh.ARRAY_COLOR]
	out[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	var kept := MeshInstance3D.new()
	kept.mesh = mesh
	kept.material_override = look()
	add_child(kept)
	move_child(kept, 0)
	kept.reset_physics_interpolation()
	soft.queue_free()
	soft = null
	live -= 1
	set_physics_process(false)
