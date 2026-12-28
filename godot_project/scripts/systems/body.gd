extends Node
## Health and stamina, the two bars. Running, jumping and fighting cost breath, and breath comes back. With none left you
## walk, until a fifth is back. Rest makes it last longer. Food and drink heal at once, time and a seat slowly. At nothing you faint, and wake up in the hospital. A single great blow, a blast
## or drowning ends the life (peril.gd).
## Running on wet ground can end on your back.

const Options := preload("res://scripts/options.gd")
const Tumble := preload("res://scripts/world/tumble.gd")

signal hurt_by(amount: float, why: String)

var game: Node3D
var stamina := 1.0
var rest_for := 0.0
var slip_wait := 6.0
var turned := 0.0
var flash := 0.0
var fainting := false
var rng := RandomNumberGenerator.new()
var health: float:
	get: return float(GameState.city.get("health", 100.0))
	set(x): GameState.city["health"] = clampf(x, 0.0, 100.0)

func start() -> void:
	rng.randomize()
	game.player.fell.connect(func(speed: float) -> void:
		if speed > 10.5:
			hurt((speed - 10.0) * 7.0, "a hard fall"))
	game.player.tipped.connect(func(way: Vector3) -> void:
		var from: float = game.player.global_position.y
		var t := throw(way * 1.5 + Vector3(0, 0.2, 0), 1.0)
		if t:
			t.landed.connect(func() -> void:
				var deep: float = from - game.player.global_position.y
				if deep > 1.6:  # As fast as one is after falling so far.
					hurt((sqrt(19.6 * deep) - 4.0) * 5.0, "a hard fall"), CONNECT_ONE_SHOT))
	game.player.jumped.connect(func() -> void: spend(0.09))

## Uses breath. Returns false when there was not enough of it.
func spend(share: float) -> bool:
	if not GameState.explore:
		return true
	var enough := stamina >= share * 0.6
	stamina = maxf(0.0, stamina - share)
	rest_for = 0.7
	return enough

func hurt(amount: float, why := "") -> void:
	if not GameState.explore or fainting or amount <= 0.0:
		return
	amount *= [1.0, 0.6, 0.35][clampi(int(GameState.city.get("ease", 0)), 0, 2)]
	amount *= game.city.physique.felt()
	health -= amount
	flash = 1.0
	rest_for = 1.2
	game.city.needs.add("stress", amount * 0.3)
	hurt_by.emit(amount, why)
	shake(clampf(amount / 40.0, 0.1, 0.6))
	if health <= 0.0:
		fainting = true
		if game.city.peril.deadly(amount, why):
			game.city.peril.die(why)
			return
		_fall_faint()

## Something else may hold the player just now, like a train ride or a talk. The faint comes right after it.
func _fall_faint() -> void:
	while game.busy:
		await get_tree().physics_frame
	game._guard(_faint)

func heal(amount: float) -> void:
	health += amount

## Shakes the view for a moment.
func shake(force: float) -> void:
	if not Options.on("shake"):
		return
	var cam: Camera3D = game.player.spring_arm.get_child(0)
	var t := create_tween()
	for i in 6:
		var k := force * (1.0 - i / 6.0) * 0.12
		t.tween_property(cam, "h_offset", rng.randf_range(-k, k), 0.035)
		t.parallel().tween_property(cam, "v_offset", rng.randf_range(-k, k), 0.035)
	t.tween_property(cam, "h_offset", 0.0, 0.05)
	t.parallel().tween_property(cam, "v_offset", 0.0, 0.05)

func _physics_process(delta: float) -> void:
	if not GameState.explore:
		return
	var p: CharacterBody3D = game.player
	var moving := Vector2(p.velocity.x, p.velocity.z).length()
	var fit: float = (1.0 + 0.12 * GameState.skill("fitness")) / game.city.physique.breath()
	var rested: bool = game.city.needs.rested() > 0.0
	fit *= 1.5 if rested else 1.0
	var running: bool = p.sprint and moving > 0.8 and not p.frozen
	rest_for = maxf(0.0, rest_for - delta)
	if running:
		stamina = maxf(0.0, stamina - delta / (14.0 * fit) * (1.5 if game.city.bag.weight() > game.city.bag.most() else 1.0))
		rest_for = 0.5
		GameState.practise("fitness", delta * 0.02)
	elif p.swimming and moving > 1.7 or p.ride and moving > 6.0:
		stamina = maxf(0.0, stamina - delta / (26.0 * fit))
		rest_for = 0.4
	elif rest_for <= 0.0:
		stamina = minf(1.0, stamina + delta / (8.0 if moving < 0.3 else 12.0) * (1.4 if rested or not p.seat.is_empty() else 1.0))
	if stamina <= 0.0 and not p.winded and not game.sport.racing:
		p.winded = true
		game.sound.play("breath")
	elif p.winded and stamina > 0.2 and not game.sport.racing:
		p.winded = false
	# Wounds close slowly, and faster on a seat.
	var hours := delta / PrayerClock.seconds_per_hour * PrayerClock.pace if PrayerClock.running else 0.0
	health += hours * (5.0 if p.seat.is_empty() else 11.0)
	p.limp = health < 25.0
	flash = maxf(0.0, flash - delta * 1.6)
	_wet_ground(delta, running, moving)

func morning() -> void:
	health += 35.0
	stamina = 1.0

## A wet pavement, a fast step and a sharp turn.
func _wet_ground(delta: float, running: bool, moving: float) -> void:
	var p: CharacterBody3D = game.player
	var turn := absf(angle_difference(turned, p.model.rotation.y)) / delta
	turned = p.model.rotation.y
	slip_wait = maxf(0.0, slip_wait - delta)
	if not running or slip_wait > 0.0 or p.indoors or p.down or game.busy or game.nature.wet < 0.45:
		return
	var risk: float = 0.055 * game.nature.wet + (0.55 if turn > 5.0 else 0.0) + (0.12 if p.winded else 0.0)
	risk *= 0.6 if game.nature.wet < 0.7 else 1.0
	risk *= 1.0 - 0.12 * GameState.skill("fitness")
	if rng.randf() < risk * delta:
		slip()

func slip() -> void:
	var p: CharacterBody3D = game.player
	slip_wait = 14.0
	game.sound.play("slide")
	var way := Vector3(p.velocity.x, 0, p.velocity.z)
	# The feet shoot forward and the back meets the ground.
	throw(way * 0.75 + Vector3(0, 1.6, 0), 0.9, true)
	hurt(6.0, "wet ground")
	if not GameState.steps.get("slipped", false):
		GameState.steps["slipped"] = true
		game.hud.comment("The wet ground takes your feet away. Walk in the rain, or turn gently when you run.", 5.0)

## The player is thrown. `back` lands them on their back whatever the direction.
func throw(push: Vector3, lie := 1.4, back := false) -> Node:
	var p: CharacterBody3D = game.player
	if p.down:
		return null
	if p.ride or game.rides.saddle:
		game.rides.off_saddle()
	p.stand_up()
	p.lose_hold()
	p.down = true
	p.set_frozen(true)
	var t := Tumble.fling(p, push, lie, func(hard: float) -> void:
		game.sound.play("thud", p.global_position, clampf(hard - 6.0, -8.0, 2.0)))
	if back and not t.loose:
		t.forward = false
		p.Postures.apply(p.model, "flung_back", 0.16)
	t.up.connect(func() -> void:
		p.down = false
		if not game.busy or game.sport.racing:
			p.set_frozen(false))
	return t

func _faint() -> void:
	var p: CharacterBody3D = game.player
	await game.hud.fade_to(1.0, 0.9)
	for t in p.get_children():
		if t.get_script() == Tumble:
			t.queue_free()
	game.rides.let_go()
	p.down = false
	game.fight.drop()
	p.Postures.release(p.model)
	p.global_position = game.world.venues["hospital"]["door"] + Vector3(0, 0.1, 0)
	p.velocity = Vector3.ZERO
	health = 55.0
	stamina = 0.7
	PrayerClock.advance(3.0)
	game.city.needs.pass_time(3.0, true)
	var bill := mini(GameState.coins, 12)
	GameState.coins -= bill
	GameState.stats_changed.emit()
	fainting = false
	await game.hud.fade_to(0.0, 0.8)
	p.set_frozen(false)
	game.hud.show_toast("You wake up in the hospital, three hours later. \"Rest, eat, and thank Allah that it was not worse.\"%s" % (" The medicine costs %d." % bill if bill > 0 else ""), 7.0)
