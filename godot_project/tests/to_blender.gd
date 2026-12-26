extends SceneTree
## Takes a building as the game draws it and writes it as a .glb for Blender, one material for each colour and surface.
## Env: OUT (file), SHAPE (see massing.gd), SIZE "x,y,z", COLOR, AT "x,z" (decides luck and window style). Needs a window: without one the places of the windows are lost.

const World := preload("res://scripts/world/city_world.gd")
const Kit := preload("res://scripts/world/kit.gd")

var root_out := Node3D.new()
var piles := {}

func put(mesh: Mesh, t: Transform3D, name_: Callable) -> void:
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var c: PackedColorArray = a[Mesh.ARRAY_COLOR] if a[Mesh.ARRAY_COLOR] != null else PackedColorArray()
		var turn := t.basis.inverse().transposed()
		var order: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
		for k in order:
			var pile: Dictionary = piles.get_or_add(name_.call(c[k] if c.size() > 0 else Color.WHITE), {"v": PackedVector3Array(), "n": PackedVector3Array()})
			pile["v"].append(t * v[k])
			pile["n"].append((turn * n[k]).normalized())

func _initialize() -> void:
	await process_frame
	var w := World.new()
	root.add_child(w)
	w.rng.seed = 7
	var at := OS.get_environment("AT").split_floats(",")
	var s := OS.get_environment("SIZE").split_floats(",")
	var c := Vector3(at[0], 0, at[1])
	w._mass(c, Vector3(s[0], s[1], s[2]), Color(OS.get_environment("COLOR")), OS.get_environment("SHAPE"))
	w._windows()
	for mi: MeshInstance3D in w.find_children("*", "MeshInstance3D", true, false):
		var m := mi.material_override as StandardMaterial3D
		var t := w._placed(mi)
		var size := (t.basis * mi.mesh.get_aabb().size).abs()
		var skin: int = int(mi.get_meta("skin")) if mi.has_meta("skin") else (Kit.skin_for(m.albedo_color, m.roughness, m.normal_enabled, size) if m else 0)
		var id := "%s_%d" % [m.albedo_color.to_html(false) if m else "808080", skin]
		put(Kit.real(mi.mesh), t.translated(-c), func(_c: Color) -> String: return id)
	for mm: MultiMeshInstance3D in w.find_children("*", "MultiMeshInstance3D", true, false):
		if mm.visibility_range_begin > 0.0:
			continue  # The plain version for far away.
		var glass: bool = mm.multimesh.use_custom_data
		for i in mm.multimesh.instance_count:
			var tint := mm.multimesh.get_instance_color(i) if mm.multimesh.use_colors else Color.WHITE
			put(mm.multimesh.mesh, mm.multimesh.get_instance_transform(i).translated(-c), func(k: Color) -> String:
				if glass:
					return "glass"
				var skin := roundi(k.a * 255.0 / 12.0)
				var own := Color(k.r, k.g, k.b)
				return "%s_%d" % [(tint if own.is_equal_approx(Color.WHITE) else own).to_html(false), skin])
	var points := 0
	for id: String in piles:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = piles[id]["v"]
		arrays[Mesh.ARRAY_NORMAL] = piles[id]["n"]
		points += piles[id]["v"].size()
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mat := StandardMaterial3D.new()
		mat.resource_name = id
		mat.albedo_color = Color("9fb8c4") if id == "glass" else Color(id.get_slice("_", 0))
		mesh.surface_set_material(0, mat)
		var node := MeshInstance3D.new()
		node.name = id
		node.mesh = mesh
		root_out.add_child(node)
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	doc.append_from_scene(root_out, state)
	print("OUT ", doc.write_to_filesystem(state, OS.get_environment("OUT")), " points ", points, " ", piles.keys(), " panes ", w.panes.size())
	quit()
