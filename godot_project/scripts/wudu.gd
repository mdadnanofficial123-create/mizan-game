extends RefCounted
## Wudu, step by step, at the taps or at the basin at home. E moves on sooner.

const Postures := preload("res://scripts/world/postures.gd")
const Look := preload("res://scripts/world/character_look.gd")
const Kit := preload("res://scripts/world/kit.gd")

## [pose, line, detail, times]
const STEPS := [
	["w_hands", "Bismillah", "Wash both hands to the wrists, three times", 3],
	["w_mouth", "Mouth and nose", "Rinse the mouth and the nose, three times", 3],
	["w_face", "The face", "From the hairline to the chin, three times", 3],
	["w_right", "The right arm", "To the elbow, three times", 3],
	["w_left", "The left arm", "To the elbow, three times", 3],
	["w_head", "Head and ears", "Wipe over them once, with wet hands", 1],
	["w_foot_right", "The right foot", "To the ankle, and between the toes, three times", 3],
	["w_foot_left", "The left foot", "To the ankle, and between the toes, three times", 3],
]

static func perform(game: Node3D, at_home: bool) -> void:
	var player: CharacterBody3D = game.player
	var tap := _tap(game, at_home)
	player.set_frozen(true)
	var old := [player.global_position, player.yaw, player.pitch, player.spring_arm.spring_length]
	await game.hud.fade_to(1.0, 0.25)
	player.global_position = tap["seat"] + Vector3(0, 0.05, 0)
	player.model.rotation.y = 0.0 if not at_home else PI
	if not at_home:
		player.model.rotation.y = PI / 2.0
	player.yaw = -0.45 if not at_home else 1.1
	player.pitch = -0.2
	player.spring_arm.spring_length = 2.3
	var base := "stand" if at_home else "bench"
	Look.shoes(player.model, false)
	Postures.apply(player.model, base, 0.05)
	tap["stream"].visible = true
	await game.hud.fade_to(0.0, 0.25)
	var wet := _drops(player.model)
	for i in STEPS.size():
		var s: Array = STEPS[i]
		if i % 3 == 0:
			game.sound.play("water")
		game.hud.show_lines("", s[1], s[2] + "      E to continue")
		tap["stream"].visible = s[0] != "w_head"
		var next := [false]
		for n: int in s[3]:
			Postures.apply(player.model, s[0], 0.26, base)
			wet.emitting = true
			if await _pause(game, 0.42):
				break
			if s[3] > 1:
				Postures.apply(player.model, "w_hands", 0.2, base)
				if await _pause(game, 0.26):
					break
			else:
				if await _pause(game, 0.8):
					break
		wet.emitting = false
	tap["stream"].visible = false
	wet.queue_free()
	Postures.apply(player.model, "w_dua", 0.4, base)
	game.hud.show_lines("", "Ashhadu an la ilaha illa-llah", "wa ashhadu anna Muhammadan 'abduhu wa rasuluh")
	await _pause(game, 1.9)
	game.hud.hide_lines()
	await game.hud.fade_to(1.0, 0.25)
	Postures.release(player.model)
	Look.shoes(player.model, true)
	player.global_position = old[0]
	player.yaw = old[1]
	player.pitch = old[2]
	player.spring_arm.spring_length = old[3]
	player.set_frozen(false)
	await game.hud.fade_to(0.0, 0.25)

static func _tap(game: Node3D, at_home: bool) -> Dictionary:
	if at_home:
		return game.world.home_tap
	for t: Dictionary in game.world.taps:
		if t["women"] == GameState.is_girl():
			return t
	return game.world.taps[0]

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
	p.amount = 16
	p.lifetime = 0.5
	p.emitting = false
	p.position = Vector3(0, 0.7, 0.32)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.1
	p.direction = Vector3.DOWN
	p.initial_velocity_min = 0.1
	p.initial_velocity_max = 0.5
	var ball := SphereMesh.new()
	ball.radius = 0.008
	ball.height = 0.016
	ball.radial_segments = 5
	ball.rings = 3
	ball.material = Kit.mat(Color("cfeaf2"), 0.05)
	p.mesh = ball
	model.add_child(p)
	return p
