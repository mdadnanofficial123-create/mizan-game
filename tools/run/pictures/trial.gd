extends SceneTree
## The recording as a figure of sticks, today's clip and the one baked in Blender (tools/blender/onto_body.py) side by side.
## Env: DIR folder with the baked files, CLIPS "pick,talk,walk", WAS "trial_pick,talk,walk" (names in the game or in MOTION_DIR),
## BODY adult_m, VIEWS "0,1,2" (half from the front, from the side, close to the right hand), ONLY "pick:0,pick:5" the views wanted of each clip, SHEET=1 a sheet of stills into OUT instead of a film.
const Look := preload("res://scripts/world/character_look.gd")
const GAP := 15.0
var eyes := []
var figures := []
var sticks := {}
var cup := []
var world: Node3D

func _initialize() -> void:
	await process_frame
	world = Node3D.new()
	root.add_child(world)
	_place()
	var body := OS.get_environment("BODY") if OS.has_environment("BODY") else "adult_m"
	var folder := OS.get_environment("DIR")
	var bars := HBoxContainer.new()
	bars.set_anchors_preset(Control.PRESET_FULL_RECT)
	bars.add_theme_constant_override("separation", 4)
	root.add_child(bars)
	for k in 3:
		var box := SubViewportContainer.new()
		box.stretch = true
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.size_flags_vertical = Control.SIZE_EXPAND_FILL
		bars.add_child(box)
		var v := SubViewport.new()
		v.world_3d = root.world_3d
		v.msaa_3d = Viewport.MSAA_4X
		v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		box.add_child(v)
		var cam := Camera3D.new()
		cam.fov = 30
		v.add_child(cam)
		cam.current = true
		eyes.append(cam)
		var tag := Label.new()
		tag.text = ["RECORDING", "TODAY", "NEW (BLENDER)"][k]
		tag.add_theme_font_size_override("font_size", 26)
		tag.add_theme_color_override("font_color", Color("20242a"))
		tag.position = Vector2(16, 12)
		box.add_child(tag)
	for k in 2:
		var n := Look.person(body.left(-2), {"female": body.ends_with("_f"), "pick": 3})
		world.add_child(n)
		for c in n.find_children("*", "SkeletonModifier3D", true, false):
			c.active = false
		figures.append(n)
	await process_frame
	var names := OS.get_environment("CLIPS").split(",")
	var olds := OS.get_environment("WAS").split(",")
	var views := (OS.get_environment("VIEWS") if OS.has_environment("VIEWS") else "0,1").split(",")
	var sheet := OS.has_environment("SHEET")
	var out: Image
	if sheet:
		out = Image.create(8 * 240, views.size() * names.size() * 3 * 300, false, Image.FORMAT_RGB8)
	var row := 0
	for c in names.size():
		var rec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("%s/%s_%s.rec.json" % [folder, names[c], body]))
		var baked := _baked("%s/%s_%s.glb" % [folder, names[c], body])
		var a := [figures[0].get_node("AnimationPlayer"), figures[1].get_node("AnimationPlayer")]
		if a[1].has_animation_library("new"):
			a[1].remove_animation_library("new")
		var lib := AnimationLibrary.new()
		lib.add_animation("clip", baked)
		a[1].add_animation_library("new", lib)
		var long := baked.length
		print("SAY %s: old %.2f s, new %.2f s, %d joints recorded" % [names[c], a[0].get_animation(olds[c]).length if a[0].has_animation(olds[c]) else -1.0, long, rec["names"].size()])
		_sticks(rec)
		_cups(rec, names[c] == "pick")
		for v: String in views:
			if sheet:
				for i in 8:
					var t := long * (i + 0.5) / 8.0
					_at(a, olds[c], rec, t, long)
					_look(int(v), rec, t, long)
					for w in 3:
						await process_frame
					for k in 3:
						var im: Image = eyes[k].get_viewport().get_texture().get_image()
						im.convert(Image.FORMAT_RGB8)
						var wide := im.get_height() * 240 / 300
						im = im.get_region(Rect2i((im.get_width() - wide) / 2, 0, wide, im.get_height()))
						im.resize(240, 300, Image.INTERPOLATE_LANCZOS)
						out.blit_rect(im, Rect2i(0, 0, 240, 300), Vector2i(i * 240, (row + k) * 300))
				row += 3
			elif OS.has_environment("ONLY") and not (names[c] + ":" + v) in OS.get_environment("ONLY").split(","):
				continue
			else:
				print("SAY FILM from picture %d: %s view %s" % [Engine.get_frames_drawn(), names[c], v])
				var rounds := maxi(1, ceili((5.0 if long < 2.0 else 6.0) / long))
				for f in int(rounds * long * 30.0):
					var t := fmod(f / 30.0, long)
					_at(a, olds[c], rec, t, long)
					_look(int(v), rec, t, long)
					await process_frame
	if sheet:
		out.save_png(OS.get_environment("OUT"))
	quit()

func _place() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("b9c4cc")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("c8d4e0")
	env.environment.ambient_light_energy = 0.55
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.85, 0.7, 0)
	sun.shadow_enabled = true
	world.add_child(sun)
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	ground.mesh.size = Vector2(160, 160)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("98a29c")
	ground.material_override = m
	world.add_child(ground)

## The baked file as a clip for our skeleton. The bones have the same names; were their resting turns not the same, it would say so.
func _baked(path: String) -> Animation:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	doc.append_from_file(path, state)
	var made := doc.generate_scene(state)
	var player := made.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var sk := made.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var ours := Look.skeleton_of(figures[1])
	var off := 0.0
	for i in sk.get_bone_count():
		var j := ours.find_bone(sk.get_bone_name(i))
		if j >= 0:
			off = maxf(off, sk.get_bone_rest(i).basis.get_rotation_quaternion().angle_to(ours.get_bone_rest(j).basis.get_rotation_quaternion()))
	print("SAY resting turns differ by up to %.4f, first bones %s" % [off, [sk.get_bone_name(0), sk.get_bone_name(1), sk.get_bone_name(5)]])
	var clip := (player.get_animation(player.get_animation_list()[0]) as Animation).duplicate(true) as Animation
	var to := str(figures[1].get_path_to(ours))
	for t in range(clip.get_track_count() - 1, -1, -1):
		var bone := clip.track_get_path(t).get_concatenated_subnames()
		if ours.find_bone(bone) < 0 or clip.track_get_type(t) == Animation.TYPE_SCALE_3D:
			clip.remove_track(t)
		else:
			clip.track_set_path(t, NodePath(to + ":" + bone))
	made.free()
	return clip

func _at(a: Array, old: String, rec: Dictionary, t: float, long: float) -> void:
	for k in 2:
		var id: String = old if k == 0 else "new/clip"
		var p: AnimationPlayer = a[k]
		p.play(id)
		p.seek(t / long * p.get_animation(id).length, true)
		p.pause()
		figures[k].position = Vector3((k + 1) * GAP, 0, 0)
	var rows: Array = rec["at"]
	var x := t / long * (rows.size() - 1)
	var i := mini(int(x), rows.size() - 2)
	var at := []
	for j in rec["names"].size():
		at.append(_v(rows[i][j]).lerp(_v(rows[i + 1][j]), x - i))
	for j: int in sticks:
		var from: Vector3 = at[int(rec["parent"][j])]
		var to: Vector3 = at[j]
		var s: MeshInstance3D = sticks[j]
		s.position = (from + to) / 2.0
		var d := to - from
		s.visible = d.length() > 0.004
		if s.visible:
			s.basis = Basis(Quaternion(Vector3.UP, d.normalized())) * Basis.from_scale(Vector3(1, d.length(), 1))
	_carry(rec, t, long)

func _v(p: Array) -> Vector3:
	return Vector3(p[0], p[1], p[2])

func _sticks(rec: Dictionary) -> void:
	for s: Node in sticks.values():
		s.queue_free()
	sticks.clear()
	for j in rec["names"].size():
		if int(rec["parent"][j]) < 0:
			continue
		var name_: String = rec["names"][j]
		var small := false
		for part: String in ["Thumb", "Index", "Middle", "Ring", "Pinky", "Finger"]:
			small = small or name_.contains(part)
		var s := MeshInstance3D.new()
		var m := CylinderMesh.new()
		m.top_radius = 0.007 if small else 0.028
		m.bottom_radius = m.top_radius
		m.height = 1.0
		s.mesh = m
		var c := StandardMaterial3D.new()
		c.albedo_color = Color("d8842c") if name_.contains("Right") or name_.begins_with("R") else Color("3f6f9e") if name_.contains("Left") or name_.begins_with("L") else Color("4a4f55")
		s.material_override = c
		world.add_child(s)
		sticks[j] = s

## A cup stands where the recorded hand closes, for all three at the same place seen from their feet. From then on it goes with the hand.
func _cups(rec: Dictionary, on: bool) -> void:
	for c: Node3D in cup:
		c.queue_free()
	cup.clear()
	if not on:
		return
	for k in 3:
		var c := MeshInstance3D.new()
		var m := CylinderMesh.new()
		m.top_radius = 0.036
		m.bottom_radius = 0.030
		m.height = 0.11
		c.mesh = m
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("b5402f")
		c.material_override = mat
		world.add_child(c)
		cup.append(c)

func _grip_place(rec: Dictionary, share: float) -> Transform3D:
	var row: Array = rec["at"][int(share * (rec["at"].size() - 1))]
	var names: Array = rec["names"]
	var spot := func(n: String) -> Vector3:
		for j in names.size():
			if String(names[j]).ends_with(n):
				return _v(row[j])
		return Vector3.ZERO
	var hand: Vector3 = spot.call("RightHand")
	var y: Vector3 = (spot.call("RightHandMiddle1") as Vector3 - hand).normalized()
	var mid: Vector3 = ((spot.call("RightHandMiddle2") as Vector3) + (spot.call("RightHandThumb3") as Vector3)) / 2.0
	var x: Vector3 = (spot.call("RightHandIndex1") as Vector3 - (spot.call("RightHandPinky1") as Vector3)).normalized()
	return Transform3D(Basis(x, y, x.cross(y)).orthonormalized(), mid)

const GRAB := 1.0  # Seconds in "pick" at which the fingers have closed.
var hold := [null, null, null]
func _carry(rec: Dictionary, t: float, long: float) -> void:
	if cup.is_empty():
		return
	var there := _grip_place(rec, GRAB / long)
	var hands := [_grip_place(rec, t / long)]
	for k in 2:
		var sk := Look.skeleton_of(figures[k])
		sk.force_update_all_bone_transforms()
		hands.append(figures[k].transform * (figures[k].global_transform.affine_inverse() * sk.global_transform) * sk.get_bone_global_pose(sk.find_bone("hand.R")))
	for k in 3:
		var shelf := Transform3D(Basis.IDENTITY, there.origin + Vector3(k * GAP, 0, 0))
		if t < GRAB:
			cup[k].transform = shelf
			hold[k] = null
		else:
			if hold[k] == null:
				hold[k] = (hands[k] as Transform3D).affine_inverse() * shelf
				if k > 0:
					print("SAY %s hand to cup at the grab: %.1f cm from the wrist" % [["", "today", "new"][k], (hands[k] as Transform3D).origin.distance_to(shelf.origin) * 100.0])
			cup[k].transform = (hands[k] as Transform3D) * (hold[k] as Transform3D)

func _look(view: int, rec: Dictionary, t: float, long: float) -> void:
	var tall := 1.0 if not OS.get_environment("BODY").begins_with("child") else 0.76
	for k in 3:
		var base := Vector3(k * GAP, 0.93 * tall, 0)
		if view in [2, 5]:
			var j := 0
			var hand := base
			if k == 0:
				var names: Array = rec["names"]
				for n in names.size():
					if String(names[n]).ends_with("RightHand"):
						j = n
				hand = _v(rec["at"][int(t / long * (rec["at"].size() - 1))][j])
			else:
				var sk := Look.skeleton_of(figures[k - 1])
				hand = sk.global_transform * sk.get_bone_global_pose(sk.find_bone("hand.R")).origin
			eyes[k].position = hand + (Vector3(-0.75, 0.25, 0.75) if view == 2 else Vector3(0.75, 0.3, 0.8))
			eyes[k].look_at(hand + Vector3(0, 0.0, 0.05))
			continue
		var way: float = [0.55, PI / 2, 0, 0.0, PI][view]
		eyes[k].position = base + Vector3(sin(way) * -4.1, 0.25, cos(way) * 4.1) * tall
		eyes[k].look_at(base)
