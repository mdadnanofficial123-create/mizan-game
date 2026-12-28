extends Area3D
## Stretched cloth that carries: the roof of a stall, the awning of a shop. Its solid shape is the cloth of the Blender model, let down by
## the slack it has (the second number of its UV, see sheet() in tools/blender/market.py). Where somebody or something lies on it, the
## shader thing.gdshader presses the cloth down to just there, so that it sags under the weight and springs back afterwards.

const Things := preload("res://scripts/world/things.gd")
const Kit := preload("res://scripts/world/kit.gd")
const GIVE := 1.6  # How far it goes down, times the slack. The same number is in thing.gdshader.
const REACH := 0.8  # Metres round the weight that go down with it.
const SLOTS := ["cloth_load_a", "cloth_load_b", "cloth_load_c", "cloth_load_d"]  # Global values of the shaders: the heaviest four.
const WHO := 1 | 1 << 5 | 1 << 20  # People and goods, wreckage, the limbs of somebody who fell.

static var _shapes := {}
static var _loads := {}  # Number of the body: [weight, where its lowest point is].

var low := 0.0  # The lowest edge of the stretched part, in its own measure.
var on := []

## Makes the part `names` of a thing solid as a part of `body`, which stands where the thing stands. `size` stretches it.
static func spread(body: StaticBody3D, id: String, names: Array, size := Vector3.ONE) -> void:
	var made := _made(id, names, size)
	var cs := CollisionShape3D.new()
	cs.shape = made["shape"]
	body.add_child(cs)
	var it := new()
	it.collision_layer = 0
	it.collision_mask = WHO
	it.low = made["low"]
	var room := CollisionShape3D.new()
	room.shape = BoxShape3D.new()
	var box: AABB = made["box"]
	(room.shape as BoxShape3D).size = box.size + Vector3(0, 0.3, 0)
	room.position = box.get_center() + Vector3(0, 0.15, 0)
	it.add_child(room)
	body.add_child(it)

static func _made(id: String, names: Array, size: Vector3) -> Dictionary:
	Kit.take()
	var key := "%s %s %s" % [id, names, size.snappedf(0.001)]
	if not _shapes.has(key):
		var faces := PackedVector3Array()
		var box := AABB()
		var first := true
		for part: String in names:
			var data: Array = (Things.parts(id)[part] as Mesh).surface_get_arrays(0)
			var v: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
			var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
			for i: int in data[Mesh.ARRAY_INDEX]:
				var p := (v[i] - Vector3(0, uv[i].y * GIVE, 0)) * size
				faces.append(p)
				if uv[i].x < 0.001:  # Without the edge that hangs down.
					box = AABB(p, Vector3.ZERO) if first else box.expand(p)
					first = false
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(faces)
		shape.backface_collision = true
		_shapes[key] = {"shape": shape, "box": box, "low": box.position.y}
	Kit.lock.unlock()
	return _shapes[key]

func _ready() -> void:
	set_physics_process(false)
	body_entered.connect(func(b: Node3D) -> void:
		on.append(b)
		set_physics_process(true))
	body_exited.connect(func(b: Node3D) -> void:
		on.erase(b)
		_loads.erase(b.get_instance_id())
		_tell())

func _exit_tree() -> void:
	for b: Variant in on:
		if is_instance_valid(b):
			_loads.erase(b.get_instance_id())
	on.clear()
	_tell()

func _physics_process(_delta: float) -> void:
	on = on.filter(func(b: Variant) -> bool: return is_instance_valid(b))
	for id: int in _loads.keys():  # What was taken away while it lay there.
		if not is_instance_id_valid(id):
			_loads.erase(id)
	if on.is_empty():
		set_physics_process(false)
	for b: Node3D in on:
		var foot := b.global_position
		var weight := 70.0
		if b is RigidBody3D:
			weight = (b as RigidBody3D).mass
			var tall: Variant = b.get("tall")
			foot.y -= float(tall) / 2.0 if tall != null else 0.05
		if to_local(foot).y > low - 0.1:  # Not whoever stands below and only reaches up here.
			_loads[b.get_instance_id()] = [weight, foot]
		else:
			_loads.erase(b.get_instance_id())
	_tell()

static func _tell() -> void:
	var list := _loads.values()
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for i in SLOTS.size():
		var at: Vector3 = list[i][1] if i < list.size() else Vector3.ZERO
		RenderingServer.global_shader_parameter_set(SLOTS[i], Vector4(at.x, at.y, at.z, REACH if i < list.size() else 0.0))
