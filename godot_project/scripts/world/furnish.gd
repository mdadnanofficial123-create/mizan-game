extends RefCounted
## Places furniture models from assets/ready/furniture (Kenney, CC0) at a real size and in our colours.
## `pos` is the middle of the footprint on the floor. The front faces +Z before `yaw` turns it.

const Kit := preload("res://scripts/world/kit.gd")
const Fitted := preload("res://scripts/world/fitted.gd")
const Joinery := preload("res://scripts/world/joinery.gd")
const PALETTE := {
	"wood": "a57a52", "woodDark": "6f4d34", "metal": "c3c8cb", "metalDark": "3a4046", "metalMedium": "858c92", "metalLight": "dfe3e4",
	"carpet": "5b7685", "carpetDarker": "46606e", "carpetWhite": "f1eee6", "carpetBlue": "d0a24a", "plant": "55803f", "lamp": "fff0cf",
	"glass": "9fc1cc", "_defaultMat": "f4f3ee", "fur": "a97b53",
}

static func put(parent: Node, item: String, pos: Vector3, yaw: float, width: float, tint := {}, solid := true, height := 0.0) -> Node3D:
	var model := (load("res://assets/ready/furniture/%s.glb" % item) as PackedScene).instantiate() as Node3D
	var bounds := AABB()
	var first := true
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var t := mi.transform
		var up := mi.get_parent()
		while up != null and up != model:
			t = (up as Node3D).transform * t
			up = up.get_parent()
		var box := t * mi.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
		for i in mi.mesh.get_surface_count():
			var n := str(mi.mesh.surface_get_material(i).resource_name)
			var c := Color(str(tint.get(n, PALETTE.get(n, "cccccc"))))
			mi.set_surface_override_material(i, Kit.mat(c, 0.35 if n.begins_with("metal") or n == "glass" else 0.85, false, 0.5 if n == "lamp" else 0.0))
	var k := width / bounds.size.x
	var tall := height / bounds.size.y if height > 0.0 else k
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation.y = yaw
	holder.set_meta("inside", true)
	if item in Joinery.MADE:
		var s := bounds.size * Vector3(k, tall, k)
		model.free()
		holder.set_meta("size", s)
		parent.add_child(holder)
		if item.to_lower().contains("plant"):  # Leaves have their own versions for near and far.
			Joinery.make(holder, item, s, tint)
		else:
			Joinery.stamp(holder, "%s %s %s" % [item, s.snapped(Vector3.ONE * 0.001), tint], Vector3.ZERO, 0.0, func(n: Node3D) -> void: Joinery.make(n, item, s, tint))
		if solid and item.to_lower().contains("plant"):  # Everything else is made solid by Joinery itself.
			var pot := Vector3(minf(s.x, 0.34), minf(s.y * 0.35, 0.45), minf(s.z, 0.34))  # One brushes past the leaves; the pot stands.
			Kit.block(holder, pot, Vector3(0, pot.y / 2.0, 0))
		return holder
	model.scale = Vector3(k, tall, k)
	var c := bounds.get_center()
	model.position = -Vector3(c.x * k, bounds.position.y * tall, c.z * k)
	holder.add_child(model)
	parent.add_child(holder)
	if solid:
		var parts := []
		for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			var t := mi.transform
			var up := mi.get_parent()
			while up != holder:
				t = (up as Node3D).transform * t
				up = up.get_parent()
			parts.append([mi.mesh, t])
		Fitted.put(holder, "furniture " + item, parts)
	return holder
