extends RefCounted
## All vehicles, as modelled in Blender (tools/blender/vehicles.py). Meshes are shared, so many vehicles draw cheaply. The front
## faces +Z. Each file holds "body", for most a "body_glass" and a "driver", and one wheel for each place.

const Kit := preload("res://scripts/world/kit.gd")
const Wheels := preload("res://scripts/world/wheels.gd")

## How much room each takes: width without the mirrors, height, length.
const SIZE := {"car": Vector3(1.8, 1.46, 4.64), "sport": Vector3(1.86, 1.25, 4.54), "pickup": Vector3(1.82, 1.8, 5.36), "van": Vector3(1.92, 1.97, 4.92), "bus": Vector3(2.32, 2.95, 9.2), "truck": Vector3(2.16, 2.95, 6.7), "tuktuk": Vector3(1.3, 1.86, 2.66), "motorbike": Vector3(0.7, 1.1, 2.02), "scooter": Vector3(0.66, 1.1, 2.0), "quad": Vector3(1.2, 1.06, 2.16)}

static var _files := {}
static var _pipes := {}
static var _solid := {}
static var _corners := {}
static var _beam: ShaderMaterial
static var _pool: BoxMesh
static var _paints := {}
static var _glass: StandardMaterial3D

## The meshes of a kind, as {name: [mesh, place]}.
static func parts(kind: String) -> Dictionary:
	var main := not Kit.aside()
	if main and _known.has(kind):
		return _known[kind]
	Kit.take()
	var it := _safe_parts(kind)
	Kit.lock.unlock()
	if main:
		_known[kind] = it
	return it

static var _known := {}  # What the main thread has asked for before: it need not wait for the lock again.

## What of it is solid: hulls that lie on the surface of the model, worked out by tests/hulls.gd. `clear`: how far from the
## ground it begins, for a vehicle that rolls over kerbs.
static func hulls(kind: String, clear := 0.0) -> Array:
	var key := "%s %.2f" % [kind, clear]
	Kit.take()
	if _corners.is_empty():
		_corners = JSON.parse_string(FileAccess.get_file_as_string("res://assets/ready/vehicles/hulls.json"))
	if not _solid.has(key):
		var out := []
		for one: Array in _corners.get(kind, []):
			var at := PackedVector3Array()
			for p: Array in one:
				at.append(Vector3(p[0], maxf(p[1], clear), p[2]))
			if Array(at).any(func(p: Vector3) -> bool: return p.y > clear + 0.02):
				var hull := ConvexPolygonShape3D.new()
				hull.points = at
				out.append(hull)
		_solid[key] = out
	var it: Array = _solid[key]
	Kit.lock.unlock()
	return it

## The outline of the vehicle from the front, as the corners that can touch the ground when it leans over.
static func outline(kind: String) -> PackedVector2Array:
	if not _outlines.has(kind):
		var all := PackedVector2Array()
		for hull: ConvexPolygonShape3D in hulls(kind):
			for p: Vector3 in hull.points:
				all.append(Vector2(p.x, p.y))
		_outlines[kind] = Geometry2D.convex_hull(all)
	return _outlines[kind]

static var _outlines := {}

## Gives a body the shape of the vehicle.
static func solid(kind: String, body: CollisionObject3D, clear := 0.0) -> void:
	for hull: Shape3D in hulls(kind, clear):
		var cs := CollisionShape3D.new()
		cs.shape = hull
		body.add_child(cs)

## Where the smoke of the engine comes out. Empty for what has none.
static func pipes(kind: String) -> Array[Vector3]:
	if not SIZE.has(kind):
		return []
	parts(kind)
	return _pipes[kind]

static func _safe_parts(kind: String) -> Dictionary:
	if not _files.has(kind):
		var out := {}
		var file := (load("res://assets/ready/vehicles/%s.glb" % kind) as PackedScene).instantiate()
		for mi: MeshInstance3D in file.find_children("*", "MeshInstance3D", true, false):
			out[String(mi.name)] = [mi.mesh, mi.transform]
		var ends: Array[Vector3] = []
		for end: Node3D in file.find_children("exhaust*", "Node3D", true, false):
			ends.append(end.position)
		_pipes[kind] = ends
		file.free()
		for id: String in out:  # All wheels are one mesh.
			if id.begins_with("wheel"):
				out[id][0] = out["wheel0"][0]
		_files[kind] = out
	return _files[kind]

static func paint(color: Color) -> ShaderMaterial:
	Kit.take()
	var it := _safe_paint(color)
	Kit.lock.unlock()
	return it

static func _safe_paint(color: Color) -> ShaderMaterial:
	var key := color.to_html(false)
	if not _paints.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/vehicle.gdshader")
		m.set_shader_parameter("paint", Color(color, 1.0))
		m.set_shader_parameter("night", Kit.night)
		_paints[key] = m
	return _paints[key]

## The lamps, after dark.
static func set_night(amount: float) -> void:
	Kit.take()
	_safe_set_night(amount)
	Kit.lock.unlock()

static func _safe_set_night(amount: float) -> void:
	for key: String in _paints:
		_paints[key].set_shader_parameter("night", amount)
	if _beam:
		_beam.set_shader_parameter("night", amount)

## The light of the lamps on whatever lies ahead, see headlight.gdshader. No real lamps, so that a street full of traffic stays cheap.
static func _light(car: Node3D, kind: String) -> void:
	if _beam == null:
		_beam = ShaderMaterial.new()
		_beam.shader = load("res://assets/shaders/headlight.gdshader")
		_beam.set_shader_parameter("night", Kit.night)
		_pool = BoxMesh.new()
		_pool.size = Vector3(13.0, 6.0, 24.0)
	var mi := MeshInstance3D.new()
	mi.name = "beam"
	mi.mesh = _pool
	mi.material_override = _beam
	mi.position = Vector3(0, 0, float(SIZE[kind].z) / 2.0 + 11.9)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("wheel", true)  # A crash does not bend it.
	Kit.fade_far(mi, 90.0, 15.0)
	car.add_child(mi)

const BY_ITSELF := Vector4(-1, 0, 0, 0)  # Headlights after dark, nothing else.
const AMBER_FROM := {"motorbike": 0.09, "scooter": 0.09, "tuktuk": 0.3}  # Where the indicators begin; 0.5 m from the middle for all others.
const LAMP_PARTS := ["body", "steer", "part_body", "part_bonnet", "part_boot"]

## The lamps of one vehicle: headlights (-1 by themselves after dark, 0 off, 1 on), left and right indicator (0, 1, or 2 and more:
## it blinks by itself from there on) and brakes. Only a change costs anything.
static func lamps(car: Node3D, to: Vector4) -> void:
	if car.get_meta("lamps", BY_ITSELF) == to:
		return
	car.set_meta("lamps", to)
	relight(car)

## Again after the one mesh was changed for its parts.
static func relight(car: Node3D) -> void:
	if not car.has_meta("lamps"):
		return
	var to: Vector4 = car.get_meta("lamps")
	for id: String in LAMP_PARTS:
		var mi := car.get_node_or_null(id) as MeshInstance3D
		if mi:
			mi.set_instance_shader_parameter("lamps", to)
			mi.set_instance_shader_parameter("amber_from", car.get_meta("amber_from", 0.5))
	var light := car.get_node_or_null("beam") as MeshInstance3D
	if light:
		light.set_instance_shader_parameter("by_hand", to.x)

static func glass() -> StandardMaterial3D:
	if _glass == null:
		_glass = StandardMaterial3D.new()
		_glass.albedo_color = Color(0.035, 0.05, 0.06, 0.62)
		_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glass.roughness = 0.04
		_glass.metallic_specular = 0.8
		_glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _glass

## `driven`: somebody sits at the wheel.
static func build(kind: String, color: Color, driven := false) -> Node3D:
	var car := Node3D.new()
	var all := parts(kind)
	var coat := paint(color)
	var wheels := Wheels.new()
	wheels.name = "Wheels"
	wheels.kind = kind
	var broad: bool = SIZE.has(kind) and SIZE[kind].x > 1.2
	car.set_meta("amber_from", AMBER_FROM.get(kind, 0.5))
	car.set_meta("breadth", SIZE[kind].x if SIZE.has(kind) else 0.6)
	for id: String in all:
		var mi := MeshInstance3D.new()
		mi.name = id
		mi.mesh = all[id][0]
		mi.transform = all[id][1]
		mi.material_override = glass() if id == "body_glass" else coat
		if id.begins_with("wheel"):
			mi.set_meta("wheel", true)
			Kit.fade_far(mi, 160.0, 20.0)
			if broad:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			wheels.add(mi, mi.mesh.get_aabb().size.y / 2.0)
			continue
		if id == "steer":
			wheels.bar = mi
		elif id == "stand":
			wheels.stand = mi
			wheels.set_stand(not driven)
		if id == "body_glass":
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif id == "driver":
			mi.visible = driven
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			Kit.fade_far(mi, 50.0, 8.0)
		car.add_child(mi)
	car.add_child(wheels)
	if not driven and SIZE.has(kind) and SIZE[kind].x < 1.0:
		wheels.steer = 0.38  # Left standing, the bar falls to the side of the stand.
	if broad:  # One plain block under the car makes the shadow that four detailed wheels made before.
		var under := Kit.box(car, Vector3(SIZE[kind].x * 0.86, 0.45, SIZE[kind].z * 0.8), Vector3(0, 0.26, 0), coat)
		under.name = "Under"
		under.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	if driven and SIZE.has(kind):
		_light(car, kind)
	elif not driven:  # Parked: nobody left the lights on.
		lamps(car, Vector4.ZERO)
	return car
