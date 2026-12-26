extends RefCounted
## Wudu, step by step, at the taps or at the basin at home. Every part is washed the full number of times.
## E moves on sooner. The first wudu of a life is slower, so there is time to read.

const Postures := preload("res://scripts/world/postures.gd")
const Look := preload("res://scripts/world/character_look.gd")
const Kit := preload("res://scripts/world/kit.gd")

## [poses of one wash, line, detail, times, bone the water runs from]
const STEPS := [
	[["w_hands"], "Bismillah. Both hands", "To the wrists, and between the fingers", 3, "hand.R"],
	[["w_mouth"], "The mouth", "Rinse it with water from the right hand", 3, "jaw"],
	[["w_nose"], "The nose", "Draw in a little water and blow it out", 3, "jaw"],
	[["w_face", "w_face_low"], "The face", "From the hairline to the chin, and from ear to ear", 3, "head"],
	[["w_right", "w_right_up"], "The right arm", "From the fingertips up to and with the elbow", 3, "hand.R"],
	[["w_left", "w_left_up"], "The left arm", "From the fingertips up to and with the elbow", 3, "hand.L"],
	[["w_head", "w_head_back", "w_head"], "The head", "Wipe once with wet hands, to the back and forward again", 1, ""],
	[["w_ears"], "The ears", "Inside and behind, with the same water", 1, ""],
	[["w_foot_right"], "The right foot", "Up to and with the ankle, and between the toes", 3, "foot.R"],
	[["w_foot_left"], "The left foot", "Up to and with the ankle, and between the toes", 3, "foot.L"],
]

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
		Postures.take(player.model, Postures.on_seat(id, tap["high"], player.tall), seconds)
	# The cap comes off and the sleeves go up. A scarf comes off only at home.
	var look: Dictionary = (player.model.get_meta("look") as Dictionary).duplicate()
	look["barefoot"] = true
	if at_home or not GameState.is_girl():
		look["bare"] = true
	if not GameState.is_girl() and not look.has("thobe") and look.get("wear", "shirt") == "shirt":
		look["wear"] = "tee"
	Look.apply(player.model, player.model.get_meta("kind"), look)
	put.call("bench", 0.05)
	tap["stream"].visible = true
	await game.hud.fade_to(0.0, 0.25)
	var known: bool = GameState.steps.get("wudu_seen", false)
	GameState.steps["wudu_seen"] = true
	var pace := 0.72 if known else 1.0
	var wet := _drops(player.model)
	var sk := Look.skeleton_of(player.model)
	for s: Array in STEPS:
		var washed: bool = s[4] != ""
		tap["stream"].visible = washed
		for n: int in s[3]:
			game.sound.water(washed)
			game.hud.show_lines("", s[1], s[2] + "      E to continue")
			game.hud.meter("%d of %d" % [n + 1, s[3]] if s[3] > 1 else "Once", (n + 1.0) / s[3])
			var skip := false
			for p: String in s[0]:
				put.call(p, 0.30 * pace)
				if await _pause(game, 0.42 * pace if washed else 0.52 * pace):
					skip = true
					break
				if washed:
					var at: Vector3 = sk.get_bone_global_pose(sk.find_bone(s[4])).origin
					wet.position = player.model.to_local(sk.global_transform * at) + Vector3(0, -0.02, 0.03)
					wet.emitting = true
			if skip or await _pause(game, 0.26 * pace):
				break
			# Back to the water for the next handful.
			if n < s[3] - 1:
				wet.emitting = false
				put.call("w_hands", 0.26 * pace)
				if s[0][0] != "w_hands" and await _pause(game, 0.3 * pace):
					break
		wet.emitting = false
	tap["stream"].visible = false
	game.sound.water(false)
	wet.queue_free()
	game.hud.meter("", 0.0)
	put.call("w_dua", 0.5)
	game.hud.show_lines("", "Ashhadu an la ilaha illa-llah", "wa ashhadu anna Muhammadan 'abduhu wa rasuluh")
	await _pause(game, 1.9)
	game.hud.hide_lines()
	await game.hud.fade_to(1.0, 0.25)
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
	var ball := SphereMesh.new()
	ball.radius = 0.007
	ball.height = 0.014
	ball.radial_segments = 5
	ball.rings = 3
	ball.material = Kit.mat(Color("cfeaf2"), 0.05)
	p.mesh = ball
	model.add_child(p)
	return p
