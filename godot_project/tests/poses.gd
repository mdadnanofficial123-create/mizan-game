extends SceneTree
## Dev tool: draws people in poses or at moments of a clip, in one picture.
## Env: SHOT (file), LIST (JSON of [kind, look, pose or "clip:seconds", base]), VIEW (degrees), ZOOM (size), AT (height)
const Look := preload("res://scripts/world/character_look.gd")
const Postures := preload("res://scripts/world/postures.gd")
func _initialize() -> void:
	await process_frame
	var w := Node3D.new()
	root.add_child(w)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("9fb2be")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("c5cfda")
	e.ambient_light_energy = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = e
	w.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.5, 0)
	sun.shadow_enabled = true
	w.add_child(sun)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(60, 60)
	floor_mesh.mesh = plane
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color("8d5560")
	floor_mesh.material_override = fm
	w.add_child(floor_mesh)
	var list: Array = JSON.parse_string(OS.get_environment("LIST"))
	var view := deg_to_rad(float(OS.get_environment("VIEW")))
	var gap := float(OS.get_environment("GAP")) if OS.has_environment("GAP") else 1.25
	var wide := int(OS.get_environment("ROW")) if OS.has_environment("ROW") else 6
	var began := Time.get_ticks_msec()
	for i in list.size():
		var p: Array = list[i]
		var m := Look.person(p[0], p[1])
		var holder := Node3D.new()
		w.add_child(holder)
		holder.add_child(m)
		holder.position = Vector3((i % wide) * gap, 0, 0)
		if i >= wide:
			holder.position += Vector3(0, 0, -2.4) + Vector3(0, 1.75, 0)
		m.rotation.y = view
		if String(p[2]).contains(":"):
			var anim: AnimationPlayer = m.get_node("AnimationPlayer")
			var bits := String(p[2]).split(":")
			anim.play(bits[0])
			anim.seek(float(bits[1]), true)
			anim.speed_scale = 0.0
		else:
			Postures.apply(m, p[2], 0.0, p[3] if p.size() > 3 else "")
	print("made %d people in %d ms" % [list.size(), Time.get_ticks_msec() - began])
	var cam := Camera3D.new()
	w.add_child(cam)
	var tall := float(OS.get_environment("ZOOM")) if OS.has_environment("ZOOM") else 4.2
	cam.fov = rad_to_deg(2.0 * atan(tall / 2.0 / 14.0))
	var middle := (mini(list.size(), wide) - 1) * gap / 2.0
	var high := float(OS.get_environment("AT")) if OS.has_environment("AT") else (1.75 if list.size() > wide else 0.9)
	cam.position = Vector3(middle, high + 2.0, 14)
	cam.look_at(Vector3(middle, high, 0))
	cam.make_current()
	for i in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("SHOT"))
	quit()
