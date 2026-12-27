extends Node3D
## A parachute, modelled in Blender (tools/blender/parachute.py) in parts: canopy, lines, slider and pack. All but the pack carry
## the same shapes, and this script leads them from one to the next: out of the pack, lines tight, middle filled, open, on
## the ground. Whatever hangs on a parachute can use it: put it above the straps and call `shape()` for every picture.

const MODEL := "res://assets/ready/gear/parachute.glb"

var parts: Array[MeshInstance3D] = []
var pull := [0.0, 0.0]  # How far the left and the right hand hold the back edge down.
var gone := 0.0  # From 0 to 1 while it falls together on the ground.
var time := 0.0

func _init() -> void:
	var all := (load(MODEL) as PackedScene).instantiate()
	for id: String in ["canopy", "lines", "slider"]:
		var mi := all.find_child(id, true, false) as MeshInstance3D
		mi.owner = null
		mi.get_parent().remove_child(mi)
		add_child(mi)
		parts.append(mi)
		mi.custom_aabb = AABB(Vector3(-5, -2, -3), Vector3(10, 9, 8))
	parts[1].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	all.free()
	for mi in parts:
		_dye(mi)

## The colours lie in the corners of the model.
static func _dye(mi: MeshInstance3D) -> void:
	for s in mi.mesh.get_surface_count():
		var m := mi.mesh.surface_get_material(s) as BaseMaterial3D
		m.vertex_color_use_as_albedo = true
		m.albedo_color = Color.WHITE
		if m.resource_name.begins_with("cloth") and mi.name != "pack":  # The sun shines through thin cloth.
			m.backlight_enabled = true
			m.backlight = Color(0.30, 0.26, 0.22)

## The pack with its straps, to be worn on a chest.
static func pack() -> MeshInstance3D:
	var all := (load(MODEL) as PackedScene).instantiate()
	var mi := all.find_child("pack", true, false) as MeshInstance3D
	mi.owner = null
	mi.get_parent().remove_child(mi)
	all.free()
	_dye(mi)
	return mi

## `open` from 0 to 1. The middle of the straps is at the origin, up is where the lines pull, the front is +Z.
func shape(open: float, delta: float) -> void:
	time += delta
	var out := smoothstep(0.0, 0.26, open)  # The lines run out of the pack.
	var fill := clampf((open - 0.26) / 0.74, 0.0, 1.0)
	var first := smoothstep(0.0, 0.55, fill)
	var last := smoothstep(0.45, 1.0, fill)
	var loose := (1.0 - 0.94 * smoothstep(0.5, 1.0, fill)) * out * (1.0 - gone) + 1.6 * sin(gone * PI)
	var keep := 1.0 - gone
	var values := {"packed": (1.0 - out) * keep, "streamed": out * (1.0 - first) * keep, "half": first * (1.0 - last) * keep, "flat": gone,
		"flutter_a": sin(time * 15.0) * loose, "flutter_b": sin(time * 12.1 + 1.0) * loose, "brake_l": float(pull[0]) * last * keep, "brake_r": float(pull[1]) * last * keep}
	for mi in parts:
		for id: String in values:
			mi.set_blend_shape_value(mi.find_blend_shape_by_name(id), values[id])
