extends SceneTree
## Puts recordings on every body and measures them, those of tests/fixtures/motion unless MOTION_DIR says otherwise. Fast, headless.
## godot --headless --path godot_project -s tests/recorded.gd
## In a window with SHOT_DIR set it also draws the walk: the worked out one above, the recorded one below.
## CLIPS=walk,idle draws others.
## MOTION_DIR takes clips from elsewhere, such as res://assets/ready/motion.

var bad := 0
var Look: GDScript
var Recorded: GDScript
var Moves: GDScript
var Postures: GDScript
var Rig: GDScript

func check(ok: bool, text: String) -> void:
	print(("ok    " if ok else "WRONG ") + text)
	if not ok:
		bad += 1

func _initialize() -> void:
	if not OS.has_environment("MOTION_DIR"):
		OS.set_environment("MOTION_DIR", "res://tests/fixtures/motion")
	await process_frame
	Look = load("res://scripts/world/character_look.gd")
	Recorded = load("res://scripts/world/recorded.gd")
	Moves = load("res://scripts/world/moves.gd")
	Postures = load("res://scripts/world/postures.gd")
	Rig = load("res://scripts/world/rig.gd")
	var people := []
	for kind: String in ["child", "young_adult", "adult", "elder"]:
		for f: bool in [false, true]:
			var m: Node3D = Look.person(kind, {"female": f})
			root.add_child(m)
			people.append(m)
			measure(m)
	switches(people[4])
	if Recorded.way(people[4], "sit_down") == null:
		sitting(people[4])
	if OS.has_environment("SHOT_DIR") and DisplayServer.get_name() != "headless":
		await draw(people)
	print("RECORDED %s" % ("all well" if bad == 0 else "%d wrong" % bad))
	quit(1 if bad else 0)

## Where bones are at one moment of a clip, worked out from its tracks alone.
func pose(sk: Skeleton3D, anim: AnimationPlayer, id: String, t: float) -> void:
	show(sk, anim.get_animation(id), t)

func show(sk: Skeleton3D, a: Animation, t: float) -> void:
	for n in a.get_track_count():
		var bone := sk.find_bone(a.track_get_path(n).get_concatenated_subnames())
		if a.track_get_type(n) == Animation.TYPE_ROTATION_3D:
			sk.set_bone_pose_rotation(bone, a.rotation_track_interpolate(n, t))
		elif a.track_get_type(n) == Animation.TYPE_POSITION_3D:
			sk.set_bone_pose_position(bone, a.position_track_interpolate(n, t))

## How far a ball of a foot moves over the ground while it is down: [between the landing and the lifting, in the middle of that].
func slid(sk: Skeleton3D, a: Animation, speed: float, tall: float) -> Array:
	var rest: float = sk.get_bone_global_rest(sk.find_bone("toes.L")).origin.y
	var out := [0.0, 0.0]
	for s: String in [".L", ".R"]:
		var spots := []
		var longest := []
		for n in 241:  # Twice round, so that no stay on the ground is cut in two.
			show(sk, a, fposmod(a.length * n / 120.0, a.length))
			var ball := sk.get_bone_global_pose(sk.find_bone("toes" + s)).origin
			if ball.y < rest + 0.004 * tall:
				spots.append(ball.z + speed * a.length * n / 120.0)
			else:
				longest = spots if spots.size() > longest.size() else longest
				spots = []
		@warning_ignore("integer_division")
		var edge := longest.size() / 6
		out[0] = maxf(out[0], longest.max() - longest.min())
		var mid := longest.slice(edge, longest.size() - edge)
		out[1] = maxf(out[1], mid.max() - mid.min())
	return out

func measure(m: Node3D) -> void:
	var sk: Skeleton3D = Look.skeleton_of(m)
	var who: String = sk.get_meta("body")
	var body := who
	var anim: AnimationPlayer = m.get_node("AnimationPlayer")
	anim.stop()
	var tall: float = Look.height(m)
	var gaits: Array = Recorded._files.keys().filter(func(k: String) -> bool: return Recorded._files[k]["kind"] == "gait")
	for file: String in gaits:
		var id := file.get_slice(".", 0)
		if not Recorded.is_on(id) or Recorded._file_for(id, body) != file:
			continue
		var a := anim.get_animation(id)
		var made: Dictionary = Recorded._known[who]["made"]
		body = who + " " + id
		check(Recorded._known[who]["found"].has(id) and a == Recorded._known[who]["found"][id], "%s: %s is the recorded one" % [body, id])
		check(a.loop_mode == Animation.LOOP_LINEAR and anim.get_animation("knock") == made["knock"], "%s: it goes round, and what was not recorded is as before" % body)
		# The ground goes back as fast as the game moves this body.
		var speed: float = Moves.natural_speed(tall, id)
		var under := 0.0
		var up := 0.0
		var hips := Vector2(9, 0)
		var jump := 0.0
		var who_jumps := ""
		var before := []
		var down := 0
		var rest: float = sk.get_bone_global_rest(sk.find_bone("toes.L")).origin.y
		var toe_long := 0.03 * tall
		for n in 121:
			var t := a.length * n / 120.0
			pose(sk, anim, id, t)
			var now := []
			for i in sk.get_bone_count():
				now.append(sk.get_bone_global_pose(i).origin)
			if not before.is_empty():
				for i in now.size():
					var gone := (now[i] as Vector3).distance_to(before[i])
					if gone > jump:
						jump = gone
						who_jumps = "%s at %.2f" % [sk.get_bone_name(i), n / 120.0]
			before = now
			var h: float = now[sk.find_bone("hips")].y / tall
			hips = Vector2(minf(hips.x, h), maxf(hips.y, h))
			for s: String in [".L", ".R"]:
				var ball: Vector3 = now[sk.find_bone("toes" + s)]
				var foot := sk.get_bone_global_pose(sk.find_bone("foot" + s))
				var toes := sk.get_bone_global_pose(sk.find_bone("toes" + s))
				under = minf(under, minf(ball.y, minf(foot.origin.y - 0.03 * tall, (toes * Vector3(0, toe_long, 0)).y)))
				up = maxf(up, ball.y - rest)
				var held := ball.y < rest + 0.004 * tall
				if held:
					down += 1
		var slide := slid(sk, a, speed, tall)
		var was := slid(sk, made[id], speed, tall)
		check(slide[1] < 0.004 * tall, "%s: a foot that is down moves %.1f cm, %.1f with landing and lifting (worked out clip: %.1f, %.1f)" % [body, slide[1] * 100.0, slide[0] * 100.0, was[1] * 100.0, was[0] * 100.0])
		check(under > -0.012 and up > 0.02, "%s: no foot goes into the floor (%.1f cm), and they are lifted %.1f cm" % [body, under * 100.0, up * 100.0])
		var run: bool = Moves.GAITS.has(id) and Moves.GAITS[id].get("run", false)
		check(down > (20 if run else 60), "%s: feet rest on the ground (%d of 242)" % [body, down])
		check(hips.x > 0.43 and hips.y < 0.58, "%s: the hips stay between %.2f and %.2f of the height" % [body, hips.x, hips.y])
		# No part of a body goes faster than about four times the body itself.
		check(jump < (0.6 + 4.0 * speed) * a.length / 120.0, "%s: nothing jumps (%.1f cm at most between two moments, %s)" % [body, jump * 100.0, who_jumps])
		pose(sk, anim, id, 0.0)
		var first: Vector3 = sk.get_bone_global_pose(sk.find_bone("foot.L")).origin
		check(first.z > (0.0 if run else 0.05) * tall, "%s: the left foot is in front as the clip begins" % body)
		check(a.length > 0.5 and a.length < 1.7, "%s: two steps take %.2f s" % [body, a.length])
	for id: String in Recorded._known[who]["found"]:
		var once: Animation = Recorded._known[who]["found"][id]
		if once.loop_mode != Animation.LOOP_NONE or not Recorded.is_on(id):
			continue
		var worst := 0.0
		var where := ""
		for t in once.get_track_count():
			if once.track_get_type(t) == Animation.TYPE_ROTATION_3D:
				for n in range(1, once.track_get_key_count(t)):
					var turn: float = (once.track_get_key_value(t, n) as Quaternion).angle_to(once.track_get_key_value(t, n - 1))
					if turn > worst:
						worst = turn
						where = once.track_get_path(t).get_concatenated_subnames()
		check(worst < deg_to_rad(60), "%s %s: no joint snaps (%.0f degrees at most, %s)" % [who, id, rad_to_deg(worst), where])
	body = who
	if anim.has_animation("wave") and Recorded._files.has("wave"):
		var w := anim.get_animation("wave")
		var old: Animation = Recorded._known[body]["made"]["wave"]
		check(is_equal_approx(w.length, old.length), "%s: a single action takes as long as before" % body)
		pose(sk, anim, "wave", w.length * 0.5)
		var hand := sk.get_bone_global_pose(sk.find_bone("hand.R")).origin
		check(hand.y > 0.8 * tall, "%s: the hand is up in the middle of the wave (%.2f)" % [body, hand.y / tall])
		var off := 0.0
		for n in w.get_track_count():
			if w.track_get_type(n) == Animation.TYPE_ROTATION_3D:
				off = maxf(off, w.rotation_track_interpolate(n, 0.0).angle_to(old.rotation_track_interpolate(old.find_track(w.track_get_path(n), Animation.TYPE_ROTATION_3D), 0.0)))
		check(off < 0.03, "%s: it starts from the pose the game expects" % body)
	sk.reset_bone_poses()

func switches(m: Node3D) -> void:
	var sk: Skeleton3D = Look.skeleton_of(m)
	var k: Dictionary = Recorded._known[sk.get_meta("body")]
	var anim: AnimationPlayer = m.get_node("AnimationPlayer")
	anim.play("walk")
	Recorded.switch("walk", false)
	check(anim.get_animation("walk") == k["made"]["walk"] and anim.get_animation("wave") == k["found"]["wave"], "one clip is switched off, the others stay")
	Recorded.switch("walk", true)
	check(anim.get_animation("walk") == k["found"]["walk"], "and on again")

## There is no recorded sitting yet, so the wave stands in for the way: it must still end in the right pose.
func sitting(m: Node3D) -> void:
	var sk: Skeleton3D = Look.skeleton_of(m)
	var goal: Dictionary = Rig.solve(sk, Postures.pose("bench"))
	var from := []
	for i in sk.get_bone_count():
		from.append(sk.get_bone_rest(i).basis.get_rotation_quaternion())
	var a: Animation = Recorded.way(m, "wave")
	var start: Dictionary = Recorded.bent(a, sk, str(m.get_path_to(sk)), 0.0, from, goal["turn"], Vector3.ZERO, goal["hips"])
	var end: Dictionary = Recorded.bent(a, sk, str(m.get_path_to(sk)), 1.0, from, goal["turn"], Vector3.ZERO, goal["hips"])
	var off := 0.0
	for i in from.size():
		off = maxf(off, maxf((start["turn"][i] as Quaternion).angle_to(from[i]), (end["turn"][i] as Quaternion).angle_to(goal["turn"][i])))
	check(off < 0.01 and end["hips"].distance_to(goal["hips"]) < 0.001, "a recorded way leads from any pose to any pose")
	check(Recorded.way(m, "sit_down") == null and Recorded.seconds(m, "sit_down", 0.42) == 0.42, "without a recording sitting down is as before")

func draw(people: Array) -> void:
	var w := Node3D.new()
	root.add_child(w)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color("9fb2be")
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color("c5cfda")
	we.environment.ambient_light_energy = 0.55
	w.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.5, 0)
	w.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2.0
	w.add_child(cam)
	cam.position = Vector3(0, 0.95, 6)
	cam.make_current()
	for m: Node3D in people:
		m.visible = false
	var shots := 8
	var clips := OS.get_environment("CLIPS").split(",") if OS.has_environment("CLIPS") else PackedStringArray(["walk"])
	for clip in clips:
		await strip(people, clip, shots)

func strip(people: Array, clip: String, shots: int) -> void:
	for who: Array in [[0, "child"], [4, "adult"], [5, "woman"], [6, "elder"]]:
		var m: Node3D = people[who[0]]
		m.visible = true
		m.rotation.y = PI * 0.5
		var anim: AnimationPlayer = m.get_node("AnimationPlayer")
		m.get_meta("alive").active = false
		var sheet := Image.create(200 * shots, 600, false, Image.FORMAT_RGB8)
		for row in 2:
			Recorded.switch(clip, row == 1)
			for n in shots:
				if not anim.has_animation(clip):
					continue
				anim.play(clip)
				anim.speed_scale = 0.0
				anim.seek(anim.get_animation(clip).length * n / (shots if anim.get_animation(clip).loop_mode else shots - 1), true)
				for i in 3:
					await process_frame
				await RenderingServer.frame_post_draw
				var img := root.get_texture().get_image()
				@warning_ignore("integer_division")
				img = img.get_region(Rect2i((img.get_width() - img.get_height() * 2 / 3) / 2, 0, img.get_height() * 2 / 3, img.get_height()))
				img.resize(200, 300)
				img.convert(Image.FORMAT_RGB8)
				sheet.blit_rect(img, Rect2i(0, 0, 200, 300), Vector2i(200 * n, 300 * row))
		sheet.save_png("%s/%s_%s.png" % [OS.get_environment("SHOT_DIR"), clip, who[1]])
		m.visible = false
