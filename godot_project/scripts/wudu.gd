extends RefCounted
## Wudu, step by step, at the taps or at the basin at home. Every part is washed the full number of times.
## The first wudu of a life is taught: slower, with time to read, and E moves on sooner. After that it is a scene (world/cutscene.gd) that E skips;
## whoever skips it has made wudu just the same.

const Pour := preload("res://scripts/world/pour.gd")
const Postures := preload("res://scripts/world/postures.gd")
const Look := preload("res://scripts/world/character_look.gd")
const Kit := preload("res://scripts/world/kit.gd")

## [poses of one wash, line, detail, times, bone the water runs from, how the hands get their water]
const STEPS := [
	[["w_hands"], "Bismillah. Both hands", "To the wrists, and between the fingers", 3, "hand.R", ""],
	[["w_mouth"], "The mouth", "Rinse it with water from the right hand", 3, "jaw", "w_cup"],
	[["w_nose"], "The nose", "Draw in a little water and blow it out", 3, "jaw", "w_cup"],
	[["w_face", "w_face_low"], "The face", "From the hairline to the chin, and from ear to ear", 3, "head", "w_cups"],
	[["w_right", "w_right_up"], "The right arm", "From the fingertips up to and with the elbow", 3, "forearm.R", ""],
	[["w_left", "w_left_up"], "The left arm", "From the fingertips up to and with the elbow", 3, "forearm.L", ""],
	[["w_head", "w_head_back", "w_head"], "The head", "Wipe once with wet hands, to the back and forward again", 1, "", "w_cups"],
	[["w_ears"], "The ears", "Inside and behind, with the same water", 1, "", ""],
	[["w_foot_right", "w_foot_right_toes"], "The right foot", "Up to and with the ankle, and between the toes", 3, "foot.R", ""],
	[["w_foot_left", "w_foot_left_toes"], "The left foot", "Up to and with the ankle, and between the toes", 3, "foot.L", ""],
]

## The body and the small work of the hands are those of somebody recorded while washing (clip "wash"), round the right place for each step.
const LIVES := {"clip": "wash", "back": 0.8, "head": 0.6, "rub": 0.5}
const RUB := {"clip": "wash", "back": 0.8, "head": 0.6, "rub": 1.0}

## Shots of the scene for each step: left, up and ahead of the person, who sits facing the wall with the tap. Hands and face are both in the picture.
const SHOTS := [
	[Vector3(1.45, 1.20, 0.30), Vector3(1.30, 1.12, 0.40), Vector3(0, 0.80, 0.28), 44.0],
	[Vector3(-1.20, 1.26, 0.50), Vector3(-1.05, 1.22, 0.50), Vector3(0, 0.90, 0.22), 40.0],
	[],
	[Vector3(1.20, 1.24, 0.52), Vector3(1.05, 1.20, 0.50), Vector3(0, 0.92, 0.20), 39.0],
	[Vector3(-1.40, 1.20, 0.40), Vector3(-1.25, 1.14, 0.46), Vector3(0, 0.80, 0.26), 45.0],
	[Vector3(1.40, 1.20, 0.40), Vector3(1.25, 1.14, 0.46), Vector3(0, 0.80, 0.26), 45.0],
	[Vector3(1.20, 1.36, 0.42), Vector3(1.10, 1.34, 0.50), Vector3(0, 1.06, 0.08), 40.0],
	[],
	[Vector3(-1.45, 0.86, 0.46), Vector3(-1.30, 0.78, 0.52), Vector3(0, 0.55, 0.28), 48.0],
	[Vector3(1.45, 0.86, 0.46), Vector3(1.30, 0.78, 0.52), Vector3(0, 0.55, 0.28), 48.0],
	[Vector3(1.15, 1.16, 0.50), Vector3(1.05, 1.20, 0.50), Vector3(0, 1.0, 0.08), 40.0]]

static func perform(game: Node3D, at_home: bool) -> void:
	var player: CharacterBody3D = game.player
	var tap := _tap(game, at_home)
	player.set_frozen(true)
	var old := [player.global_position, player.yaw, player.pitch, player.spring_arm.spring_length]
	player.velocity = Vector3.ZERO
	await game.hud.fade_to(1.0, 0.25)
	var lift: float = Postures.seated("bench", tap["high"], player.tall)[1]
	player.global_position = tap["seat"] + Vector3(0, lift, 0)
	player.model.rotation.y = tap["yaw"]
	player.reset_physics_interpolation()
	# Seen from the open side, a little in front.
	player.yaw = tap["yaw"] + (0.75 if at_home else -1.15)
	player.pitch = -0.24
	player.spring_arm.spring_length = 2.2
	var put := func(id: String, seconds: float) -> void:
		Postures.take(player.model, Postures.on_seat(id, tap["high"], player.tall), seconds, "", RUB if id == "w_hands" else LIVES)
	# The cap comes off and the sleeves go up. A scarf comes off only at home.
	var look: Dictionary = (player.model.get_meta("look") as Dictionary).duplicate()
	look["barefoot"] = true
	if at_home or not GameState.is_girl():
		look["bare"] = true
	if not GameState.is_girl() and not look.has("thobe") and look.get("wear", "shirt") == "shirt":
		look["wear"] = "tee"
	elif GameState.is_girl() and at_home:  # Among herself the arms are bare for the water, as they have to be.
		look["wear"] = "tee"
		look["top"] = look.get("top", "#6b5a45")
	Look.apply(player.model, player.model.get_meta("kind"), look)
	put.call("bench", 0.05)
	tap["stream"].who = player.model
	tap["stream"].visible = true
	var known: bool = GameState.steps.get("wudu_seen", false)
	GameState.steps["wudu_seen"] = true
	var pace := 0.80 if known else 1.0
	var scene: Node = game.scene
	if known:
		scene.begin(player.model)
		scene.shot(scene.both(SHOTS[0]), 7.0)
	await game.hud.fade_to(0.0, 0.25)
	var wet := _drops(player.model)
	var sk := Look.skeleton_of(player.model)
	for i in STEPS.size():
		var s: Array = STEPS[i]
		if scene.skipped and known:
			break
		if known and i > 0 and not (SHOTS[i] as Array).is_empty():
			scene.shot(scene.both(SHOTS[i]), 4.0 if s[3] > 1 else 3.0)
		var washed: bool = s[4] != ""
		tap["stream"].visible = washed
		for n: int in s[3]:
			game.sound.water(washed)
			game.hud.show_lines("", s[1], s[2] + ("" if known else "      E to continue"))
			if not known:
				game.hud.meter("%d of %d" % [n + 1, s[3]] if s[3] > 1 else "Once", (n + 1.0) / s[3])
			var skip := false
			if s[5] != "":  # First the hand is filled.
				wet.emitting = false
				put.call(s[5], 0.46 * pace)
				if await _pause(game, 0.62 * pace):
					break
			for p: String in s[0]:
				var arrives := (0.46 if s[0].size() == 1 else 0.52) * pace
				put.call(p, arrives)
				if await _pause(game, arrives * 0.9):
					skip = true
					break
				if washed:
					var at: Vector3 = sk.get_bone_global_pose(sk.find_bone(s[4])).origin
					wet.position = player.model.to_local(sk.global_transform * at) + Vector3(0, -0.02, 0.03)
					wet.emitting = true
				if await _pause(game, (0.34 if s[0].size() > 1 else 0.62) * pace):
					skip = true
					break
			if skip:
				break
		wet.emitting = false
	tap["stream"].visible = false
	tap["stream"].who = null
	game.sound.water(false)
	wet.queue_free()
	game.hud.meter("", 0.0)
	put.call("w_dua", 0.5)
	if known:
		scene.shot(scene.both(SHOTS[10]), 2.5)
	game.hud.show_lines("", "Ashhadu an la ilaha illa-llah", "wa ashhadu anna Muhammadan 'abduhu wa rasuluh")
	await _pause(game, 1.9)
	game.hud.hide_lines()
	await game.hud.fade_to(1.0, 0.25)
	scene.end()
	Postures.release(player.model)
	game.clothes.wear()
	player.global_position = old[0]
	player.reset_physics_interpolation()
	player.yaw = old[1]
	player.pitch = old[2]
	player.spring_arm.spring_length = old[3]
	player.set_frozen(false)
	await game.hud.fade_to(0.0, 0.25)

static func _tap(game: Node3D, at_home: bool) -> Dictionary:
	if at_home:
		return game.world.home_tap
	var best := {}
	var near := 1e9
	for t: Dictionary in game.world.taps:
		var far: float = t["seat"].distance_to(game.player.global_position)
		if not t.has("home") and t["women"] == GameState.is_girl() or far < 6.0 and not t.has("home") and absf(t["seat"].x) > 40.0:
			if far < near:
				near = far
				best = t
	return best

## Waits, and returns true at once if E is pressed.
static func _pause(game: Node3D, seconds: float) -> bool:
	if game.scene.on:
		return await game.scene.wait(seconds)
	var left := seconds
	while left > 0.0:
		await game.get_tree().process_frame
		left -= game.get_process_delta_time()
		if Input.is_action_just_pressed("interact"):
			return true
	return false

static func _drops(model: Node3D) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 18
	p.lifetime = 0.45
	p.emitting = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.055
	p.direction = Vector3.DOWN
	p.initial_velocity_min = 0.1
	p.initial_velocity_max = 0.5
	p.particle_flag_align_y = true
	var ball := SphereMesh.new()  # Small and clear, and drawn out along their way.
	ball.radius = 0.0028
	ball.height = 0.012
	ball.radial_segments = 6
	ball.rings = 4
	ball.material = Pour.clear()
	p.mesh = ball
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.add_child(p)
	return p
