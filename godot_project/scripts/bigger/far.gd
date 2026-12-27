extends RefCounted
## The whole island seen from a distance: one light mesh for each tile, with painted windows from tower.gdshader. It always stays
## in memory. A tile hides its light version while the real one stands there.

const Kit := preload("res://scripts/world/kit.gd")

static func mesh(plots: Array) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var tint := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var top := [PackedVector3Array(), PackedVector3Array(), PackedColorArray()]
	for p: Array in plots:
		var turn := Basis(Vector3.UP, deg_to_rad(p[5]))
		var c := Vector3(p[0], -0.2, p[1])
		var high: float = p[4] + 0.2
		var tone := Color(p[8])
		var front := absi(hash(Vector2i(roundi(p[0]), roundi(p[1])))) % 4 if high > 14.0 else 0
		var rows := maxi(1, int((high - 0.6) / 3.1))
		var corners: Array[Vector3] = []
		for k: Vector2 in [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			corners.append(c + turn * Vector3(k.x * p[2] / 2.0, 0, k.y * p[3] / 2.0))
		for i in 4:
			var a := corners[i]  # UV grows to the right for somebody who stands outside.
			var b := corners[(i + 1) % 4]
			var size := a.distance_to(b)
			var many := maxi(1, roundi((size - 0.8) / 2.6))
			var edge := 0.4 * many / (size - 0.8)
			var out := turn * [Vector3.BACK, Vector3.RIGHT, Vector3.FORWARD, Vector3.LEFT][i] as Vector3
			for k: Vector2 in [Vector2(0, 0), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0), Vector2(0, 1), Vector2(1, 1)]:
				v.append(a.lerp(b, k.x) + Vector3(0, high * k.y, 0))
				n.append(out)
				tint.append(Color(tone, front / 8.0))
				uv.append(Vector2(lerpf(-edge, many + edge, k.x), high / 3.1 * k.y))
				uv2.append(Vector2(many, rows))
		for i: int in [0, 2, 1, 0, 3, 2]:
			top[0].append(corners[i] + Vector3(0, high, 0))
			top[1].append(Vector3.UP)
			var roof := Color("a9a49a").lerp(tone, 0.2) if high > 7.0 else Color("a5684c")
			roof.a8 = 24
			top[2].append(roof)
	var out_ := ArrayMesh.new()
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = tint
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	out_.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var b := []
	b.resize(Mesh.ARRAY_MAX)
	b[Mesh.ARRAY_VERTEX] = top[0]
	b[Mesh.ARRAY_NORMAL] = top[1]
	b[Mesh.ARRAY_COLOR] = top[2]
	out_.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b)
	out_.surface_set_material(0, Kit.tower_mat())
	out_.surface_set_material(1, Kit.painted(0.9))
	return out_
