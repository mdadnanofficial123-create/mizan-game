extends RefCounted
## Whole houses as modelled in Blender (tools/blender/houses.py): walls, roof and everything on it. Code only puts them into the world:
## surfaces, panes with rooms behind them, the solid shape out of the same walls, and the light version far away.
## Houses of one kind share their meshes and shapes, so many of them cost little.

const Kit := preload("res://scripts/world/kit.gd")
const HOME := "res://assets/ready/houses/"
const NEAR := 55.0  # From here on the light version stands there. Both fade into each other.
const SOFT := 10.0

static var _facts := {}
static var _meshes := {}  # name -> meshes in the axes of the house
static var _shapes := {}  # size -> BoxShape3D
static var _pane: QuadMesh

static func facts() -> Dictionary:
	if _facts.is_empty():
		_facts = JSON.parse_string(FileAccess.get_file_as_string(HOME + "houses.json"))
	return _facts

static func _of(id: String) -> Array:
	if not _meshes.has(id):
		var file := (load(HOME + id + ".glb") as PackedScene).instantiate()
		_meshes[id] = file.find_children("*", "MeshInstance3D", true, false).map(func(m: MeshInstance3D) -> Mesh: return m.mesh)
		file.free()
	return _meshes[id]

## Puts a house down, its front towards +Z before turning. `luck` decides who is at home behind the panes.
static func put(parent: Node, id: String, at: Vector3, yaw: float, luck := 0) -> StaticBody3D:
	var f: Dictionary = facts()[id]
	var house := StaticBody3D.new()
	house.name = id
	house.position = at
	house.rotation.y = yaw
	for far: bool in [false, true]:
		for mesh: Mesh in _of(id + ("_far" if far else "")):
			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			mi.material_override = Kit.worn(Kit.painted(0.8))
			mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			if far:
				mi.visibility_range_begin = NEAR
				mi.visibility_range_begin_margin = SOFT
			else:
				mi.visibility_range_end = NEAR + SOFT
				mi.visibility_range_end_margin = SOFT
			house.add_child(mi)
	for b: Array in f["boxes"]:
		var size := Vector3(b[1][0], b[1][1], b[1][2])
		if not _shapes.has(size):
			var s := BoxShape3D.new()
			s.size = size
			_shapes[size] = s
		var c := CollisionShape3D.new()
		c.shape = _shapes[size]
		c.position = Vector3(b[0][0], b[0][1], b[0][2])
		c.rotation.y = b[2]
		house.add_child(c)
	_glaze(house, f["panes"], luck)
	parent.add_child(house)
	return house

static func _glaze(house: Node3D, panes: Array, luck: int) -> void:
	if panes.is_empty():
		return
	if _pane == null:
		_pane = QuadMesh.new()
		_pane.size = Vector2(1.4, 1.5)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = _pane
	many.instance_count = panes.size()
	for i in panes.size():
		var p: Array = panes[i]
		many.set_instance_transform(i, Transform3D(Basis(Vector3.UP, p[3]).scaled_local(Vector3(p[4] / 1.4, p[5] / 1.5, 1.0)), Vector3(p[0], p[1], p[2])))
		many.set_instance_custom_data(i, Color(fposmod(sin((luck * 31 + i) * 12.9898) * 43758.5, 1.0), 0, 0, 0))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = many
	mi.material_override = Kit.window_mat()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	house.add_child(mi)
