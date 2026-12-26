extends RefCounted
## Makes a body fuller, thinner or stronger. Every layer is moved the same way, so clothes go along with the body.
## fat and muscle run from -1 to 1, and 0 is the body as it was modelled.

## Bone: [bone where it ends, how much fat widens it, how much muscle widens it].
const PARTS := {"hips": ["spine", 0.20, 0.03], "spine": ["chest", 0.28, 0.02], "chest": ["neck", 0.17, 0.17], "neck": ["head", 0.20, 0.22],
	"shoulder.": ["upper_arm.", 0.10, 0.20], "upper_arm.": ["forearm.", 0.24, 0.42], "forearm.": ["hand.", 0.14, 0.26], "thigh.": ["shin.", 0.22, 0.20], "shin.": ["foot.", 0.13, 0.18]}

static var _axes := {}

static func _axis(body: String, sk: Skeleton3D) -> Array:
	if _axes.has(body):
		return _axes[body]
	var out := []
	out.resize(sk.get_bone_count())
	for i in sk.get_bone_count():
		var name_of := sk.get_bone_name(i)
		var side := name_of.right(1) if name_of.ends_with(".L") or name_of.ends_with(".R") else ""
		var key := name_of.trim_suffix(side) if side != "" else name_of
		if PARTS.has(key):
			var end := sk.find_bone(str(PARTS[key][0]) + side)
			var a := sk.get_bone_global_rest(i).origin
			var b := sk.get_bone_global_rest(end).origin
			out[i] = [a, (b - a).normalized(), PARTS[key][1], PARTS[key][2]]
	_axes[body] = out
	return out

static func bend(body: String, sk: Skeleton3D, layer: String, a: Array, fat: float, muscle: float, high: float) -> PackedVector3Array:
	var v: PackedVector3Array = (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var share: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	@warning_ignore("integer_division")
	var each := bones.size() / maxi(v.size(), 1)
	var axes := _axis(body, sk)
	if fat < 0.0:
		fat *= 0.6
	if body.ends_with("_f"):
		muscle *= 0.5
	var chin := high * 0.945
	var on_face := layer.begins_with("head") or layer.begins_with("beard") or layer.begins_with("scarf")
	for i in v.size():
		var p := v[i]
		var move := Vector3.ZERO
		for k in each:
			var w := share[i * each + k]
			var ax: Variant = axes[bones[i * each + k]]
			if w < 0.01 or ax == null:
				continue
			var off: Vector3 = p - ax[0]
			off -= ax[1] * off.dot(ax[1])
			move += off * w * (fat * float(ax[2]) + muscle * float(ax[3]))
		var y := p.y / high
		if fat > 0.0 and y > 0.2 and y < 0.86 and absf(p.x) < high * 0.13:  # The belly, to the front.
			var bell := exp(-pow((y - 0.585) / (0.13 if y > 0.585 else 0.16), 2.0))
			move.z += fat * bell * high * 0.024 * clampf(0.35 + p.z / (high * 0.05), 0.0, 1.0)
		if on_face and p.y < chin and y > 0.85:  # Cheeks and chin.
			var low := smoothstep(0.0, high * 0.035, chin - p.y)
			move.x += p.x * fat * 0.13 * low
			move.z += maxf(p.z, 0.0) * fat * 0.03 * low
		v[i] = p + move
	return v
