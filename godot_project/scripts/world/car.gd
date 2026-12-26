extends RefCounted
## Cars, vans and buses. Meshes are shared, so many vehicles draw cheaply. The front faces +Z.

const Kit := preload("res://scripts/world/kit.gd")

static var _shapes := {}

static func _shape(id: String, outline: Array, width: float) -> ArrayMesh:
	if not _shapes.has(id):
		_shapes[id] = Kit.extrude(PackedVector2Array(outline), width)
	return _shapes[id]

static func build(kind: String, color: Color) -> Node3D:
	var car := Node3D.new()
	var body := Node3D.new()  # Outlines are drawn lengthways along X, then turned to face +Z.
	body.rotation.y = -PI / 2.0
	car.add_child(body)
	var paint := Kit.mat(color, 0.3)
	var glass := Kit.mat(Color("1f2a33"), 0.12)
	var trim := Kit.mat(Color("22252a"), 0.7)
	var half := 2.1
	var wide := 1.72
	var axle := 1.3
	if kind == "motorbike":
		return _motorbike(car, body, paint, trim)
	match kind:
		"pickup":
			Kit.put(body, _shape("pickup", [Vector2(-2.3, 0.5), Vector2(-2.3, 1.05), Vector2(-0.3, 1.05), Vector2(-0.2, 1.75), Vector2(0.75, 1.78), Vector2(1.25, 1.15), Vector2(2.2, 1.05), Vector2(2.3, 0.85), Vector2(2.3, 0.5)], 1.8), paint)
			Kit.put(body, _shape("pickup_side", [Vector2(-0.08, 1.16), Vector2(-0.04, 1.66), Vector2(0.68, 1.68), Vector2(1.06, 1.16)], 1.815), glass)
			_pane(body, Vector2(1.2, 1.2), Vector2(0.78, 1.72), 1.5, glass)
			Kit.box(body, Vector3(1.8, 0.04, 1.55), Vector3(-1.25, 1.07, 0), trim)
			for z: float in [-0.84, 0.84]:
				Kit.box(body, Vector3(1.95, 0.32, 0.08), Vector3(-1.28, 1.2, z), paint)
			half = 2.3
			wide = 1.8
			axle = 1.45
		"car":
			Kit.put(body, _shape("car", [Vector2(-2.1, 0.34), Vector2(-2.1, 0.86), Vector2(-1.95, 0.98), Vector2(-1.35, 1.02), Vector2(-0.8, 1.46), Vector2(0.4, 1.48), Vector2(1.05, 1.02), Vector2(1.92, 0.9), Vector2(2.1, 0.72), Vector2(2.1, 0.34)], 1.72), paint)
			Kit.put(body, _shape("car_side", [Vector2(-1.14, 1.04), Vector2(-0.74, 1.38), Vector2(0.34, 1.4), Vector2(0.88, 1.04)], 1.735), glass)
			_pane(body, Vector2(0.98, 1.09), Vector2(0.46, 1.455), 1.5, glass)
			_pane(body, Vector2(-1.29, 1.09), Vector2(-0.85, 1.44), 1.5, glass)
		"van":
			Kit.put(body, _shape("van", [Vector2(-2.3, 0.36), Vector2(-2.3, 1.9), Vector2(-2.15, 2.0), Vector2(0.9, 2.0), Vector2(1.65, 1.18), Vector2(2.2, 1.02), Vector2(2.3, 0.8), Vector2(2.3, 0.36)], 1.85), paint)
			Kit.put(body, _shape("van_side", [Vector2(0.1, 1.2), Vector2(0.1, 1.82), Vector2(0.86, 1.82), Vector2(1.4, 1.2)], 1.865), glass)
			_pane(body, Vector2(1.6, 1.26), Vector2(0.98, 1.93), 1.6, glass)
			half = 2.3
			wide = 1.85
			axle = 1.45
		"bus":
			Kit.put(body, _shape("bus", [Vector2(-4.6, 0.4), Vector2(-4.6, 2.75), Vector2(-4.4, 2.9), Vector2(4.35, 2.9), Vector2(4.6, 2.6), Vector2(4.6, 0.4)], 2.3), paint)
			Kit.put(body, _shape("bus_side", [Vector2(-4.2, 1.45), Vector2(-4.2, 2.4), Vector2(4.2, 2.4), Vector2(4.2, 1.45)], 2.32), glass)
			_pane(body, Vector2(4.62, 1.2), Vector2(4.6, 2.55), 2.1, glass)
			_pane(body, Vector2(-4.62, 1.5), Vector2(-4.6, 2.5), 1.9, glass)
			half = 4.6
			wide = 2.3
			axle = 2.9
	if not _shapes.has("wheel"):
		_shapes["wheel"] = Kit.lathe([Vector2(0, -0.11), Vector2(0.33, -0.11), Vector2(0.33, 0.11), Vector2(0, 0.11)], 14)
		_shapes["hub"] = Kit.lathe([Vector2(0, -0.12), Vector2(0.18, -0.12), Vector2(0.18, 0.12), Vector2(0, 0.12)], 10)
		var lamp := BoxMesh.new()
		lamp.size = Vector3(0.05, 0.13, 0.3)
		_shapes["lamp"] = lamp
	for x: float in [-axle, axle]:
		for z: float in [-1.0, 1.0]:
			for part: Array in [["wheel", trim], ["hub", Kit.mat(Color("9aa0a5"), 0.35)]]:
				var w := Kit.put(body, _shapes[part[0]], part[1], Vector3(x, 0.33, z * (wide / 2.0 - 0.1)))
				w.rotation.x = PI / 2.0
	for z: float in [-1.0, 1.0]:
		Kit.put(body, _shapes["lamp"], Kit.night_mat("headlight", Color("f4f1e4"), Color("fff0cc"), 2.2), Vector3(half, 0.76, z * (wide / 2.0 - 0.26)))
		Kit.put(body, _shapes["lamp"], Kit.night_mat("taillight", Color("8a1f1f"), Color("ff2a1c"), 1.4), Vector3(-half, 0.78, z * (wide / 2.0 - 0.26)))
	return car

static func _motorbike(car: Node3D, body: Node3D, paint: Material, trim: Material) -> Node3D:
	var steel := Kit.mat(Color("b9bec2"), 0.3)
	for x: float in [-0.68, 0.7]:
		var w := Kit.put(body, Kit.lathe([Vector2(0.2, -0.06), Vector2(0.31, -0.06), Vector2(0.31, 0.06), Vector2(0.2, 0.06), Vector2(0.2, -0.06)], 18), trim, Vector3(x, 0.31, 0))
		w.rotation.x = PI / 2.0
		Kit.box(body, Vector3(0.36, 0.04, 0.03), Vector3(x, 0.31, 0), steel)
		Kit.box(body, Vector3(0.04, 0.36, 0.03), Vector3(x, 0.31, 0), steel)
	Kit.blob(body, Vector3(0.12, 0.76, 0), Vector3(0.32, 0.16, 0.15), paint, 10)
	Kit.box(body, Vector3(0.66, 0.1, 0.24), Vector3(-0.36, 0.74, 0), trim)
	Kit.box(body, Vector3(0.42, 0.34, 0.26), Vector3(0.02, 0.42, 0), steel)
	Kit.box(body, Vector3(0.4, 0.06, 0.18), Vector3(-0.7, 0.66, 0), paint)
	for z: float in [-0.09, 0.09]:
		Kit.limb(body, Vector3(0.7, 0.31, z), Vector3(0.44, 0.98, z), 0.025, 0.025, steel, 6)
		Kit.limb(body, Vector3(-0.68, 0.31, z), Vector3(-0.1, 0.5, z), 0.03, 0.03, trim, 6)
	Kit.limb(body, Vector3(0.36, 1.02, -0.34), Vector3(0.36, 1.02, 0.34), 0.018, 0.018, trim, 6)
	Kit.limb(body, Vector3(-0.9, 0.3, 0.16), Vector3(0.0, 0.26, 0.16), 0.045, 0.04, steel, 7)
	Kit.blob(body, Vector3(0.62, 0.86, 0), Vector3(0.09, 0.09, 0.09), Kit.night_mat("headlight", Color("f4f1e4"), Color("fff0cc"), 2.2), 8)
	Kit.box(body, Vector3(0.04, 0.06, 0.14), Vector3(-0.9, 0.68, 0), Kit.night_mat("taillight", Color("8a1f1f"), Color("ff2a1c"), 1.4))
	return car

## A sloped front or back window between two points of the outline.
static func _pane(body: Node3D, low: Vector2, high: Vector2, width: float, glass: Material) -> void:
	var id := "pane%s%s" % [low, width]
	if not _shapes.has(id):
		var m := BoxMesh.new()
		m.size = Vector3(0.03, low.distance_to(high), width)
		_shapes[id] = m
	var p := Kit.put(body, _shapes[id], glass, Vector3((low.x + high.x) / 2.0, (low.y + high.y) / 2.0, 0))
	p.rotation.z = (high - low).angle() - PI / 2.0
