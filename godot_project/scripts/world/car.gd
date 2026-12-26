extends RefCounted
## All vehicles, as modelled in Blender (tools/blender/vehicles.py). Meshes are shared, so many vehicles draw cheaply. The front
## faces +Z. Each file holds "body", for most a "body_glass" and a "driver", and one wheel for each place.

const Kit := preload("res://scripts/world/kit.gd")
const Wheels := preload("res://scripts/world/wheels.gd")

static var _files := {}
static var _paints := {}
static var _glass: StandardMaterial3D

## The meshes of a kind, as {name: [mesh, place]}.
static func parts(kind: String) -> Dictionary:
	if not _files.has(kind):
		var out := {}
		var file := (load("res://assets/ready/vehicles/%s.glb" % kind) as PackedScene).instantiate()
		for mi: MeshInstance3D in file.find_children("*", "MeshInstance3D", true, false):
			out[String(mi.name)] = [mi.mesh, mi.transform]
		file.free()
		for id: String in out:  # All wheels are one mesh.
			if id.begins_with("wheel"):
				out[id][0] = out["wheel0"][0]
		_files[kind] = out
	return _files[kind]

static func paint(color: Color) -> ShaderMaterial:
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
	for key: String in _paints:
		_paints[key].set_shader_parameter("night", amount)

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
	for id: String in all:
		var mi := MeshInstance3D.new()
		mi.name = id
		mi.mesh = all[id][0]
		mi.transform = all[id][1]
		mi.material_override = glass() if id == "body_glass" else coat
		if id.begins_with("wheel"):
			mi.set_meta("wheel", true)
			Kit.fade_far(mi, 160.0, 20.0)
			wheels.add(mi, mi.mesh.get_aabb().size.y / 2.0)
			continue
		if id == "body_glass":
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif id == "driver":
			mi.visible = driven
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			Kit.fade_far(mi, 50.0, 8.0)
		car.add_child(mi)
	car.add_child(wheels)
	return car
