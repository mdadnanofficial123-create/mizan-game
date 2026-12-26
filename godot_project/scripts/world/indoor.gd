extends RefCounted
## Furniture that was modelled in Blender (tools/blender/indoor.py). It is stored as plain numbers, because the city is
## built beside the picture. The first three colours that are given take the place of the slots in the model.

const Kit := preload("res://scripts/world/kit.gd")
const FILE := "res://assets/ready/building/indoor.bin"

static var _where := {}
static var _at: PackedVector3Array
static var _way: PackedVector3Array
static var _tint: PackedByteArray

static func _load() -> void:
	var f := FileAccess.open(FILE, FileAccess.READ)
	var list: Dictionary = JSON.parse_string(f.get_line())
	var count := 0
	for id: String in list:
		count += int(list[id][1])
	_at = f.get_buffer(count * 12).to_vector3_array()
	_way = f.get_buffer(count * 12).to_vector3_array()
	_tint = f.get_buffer(count * 4)
	_where = list  # Last, as the others look at it.

## Adds a piece to a draft node for Joinery.weld(). `size` stretches it.
static func model(n: Node3D, id: String, colors: Array, at := Vector3.ZERO, yaw := 0.0, size := Vector3.ONE) -> MeshInstance3D:
	if _where.is_empty():
		_load()
	var first := int(_where[id][0])
	var count := int(_where[id][1])
	var paint := PackedColorArray()
	paint.resize(count)
	for i in count:
		var k := (first + i) * 4
		var slot := _tint[k + 3] % 12
		var c := Color8(_tint[k], _tint[k + 1], _tint[k + 2], _tint[k + 3] - slot)
		if slot > 0 and slot <= colors.size():
			var own: Color = colors[slot - 1]
			c.r *= own.r
			c.g *= own.g
			c.b *= own.b
		paint[i] = c
	var mesh := Kit.shaped(_at.slice(first, first + count), _way.slice(first, first + count))
	(mesh.get_meta("plain") as Array)[Mesh.ARRAY_COLOR] = paint
	var mi := Kit.put(n, mesh, Kit.mat(Color.WHITE, 0.6), at)
	mi.set_meta("painted", true)
	mi.basis = Basis(Vector3.UP, yaw) * Basis.from_scale(size)
	return mi
