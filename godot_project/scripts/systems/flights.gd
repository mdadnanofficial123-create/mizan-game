extends Node
## Aeroplanes: one that comes and goes, a flight over the city, and lessons in the small one.
## In a lesson you fly yourself. The instructor has a second stick and takes over before anything breaks.

const Airport := preload("res://scripts/world/airport.gd")
const Soundscape := preload("res://scripts/soundscape.gd")
const LESSON := 30
const TOUR := 15
const CRUISE := 34.0
const LIFT := 21.0  # Below this speed the small wing does not carry.

var game: Node3D
var jet: Node3D
var jet_hum: AudioStreamPlayer3D
var jet_speed := 0.0
var way: Array[Vector3] = []
var small: Node3D
var hum: AudioStreamPlayer3D
var flying := ""  # "", "lesson" or "tour"
var skip := false
var done := false
var speed := 0.0
var pitch := 0.0
var bank := 0.0
var aloft := false
var time_up := 0.0
var told := 0.0
var landings := 0
var tour_at := 0
var standing := false  # The passenger plane is on its stand with the engines off.
var taken := false  # Somebody else flies it now.

func start() -> void:
	jet = Airport.plane("jet", Color("2f6f7a"))
	small = Airport.plane("small", Color("c23b2e"))
	for n: Node3D in [jet, small]:
		game.world.add_child(n)
		var body := AnimatableBody3D.new()
		body.sync_to_physics = false
		for part: Vector3 in ([Vector3(3.2, 3.6, 22), Vector3(23, 0.5, 4)] if n == jet else [Vector3(1.3, 1.8, 6), Vector3(10, 0.3, 1.4)]):
			var cs := CollisionShape3D.new()
			cs.shape = BoxShape3D.new()
			(cs.shape as BoxShape3D).size = part
			cs.position.y = 2.3 if n == jet else (1.2 if part.x < 3.0 else 2.2)
			body.add_child(cs)
		n.add_child(body)
		var a := AudioStreamPlayer3D.new()
		a.stream = Soundscape.looped("engine")
		a.add_to_group("hum")
		a.unit_size = 26.0 if n == jet else 8.0
		a.max_distance = 420.0 if n == jet else 160.0
		n.add_child(a)
		n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
		if n == jet:
			jet_hum = a
		else:
			hum = a
	jet.position = Airport.STAND
	jet.rotation.y = -PI / 2.0
	_park()
	_line.call_deferred()
	game.place("airport_desk", game.world.venues["airport"]["at"], 1.8, func() -> String: return "Speak to the airport clerk", desk)
	game.place("lesson", Airport.SMALL + Vector3(2.0, 0, 0), 2.2, func() -> String: return "Take a flying lesson, %d coins" % LESSON if flying == "" and game.rides.mode == "" else "", lesson)

func heading() -> float:
	return small.rotation.y

func _park() -> void:
	small.position = Airport.SMALL
	small.rotation = Vector3(0, -PI / 2.0, 0)
	speed = 0.0
	pitch = 0.0
	bank = 0.0
	aloft = false
	hum.stop()

# --- The passenger plane -----------------------------------------------------

## Round and round: it stands, rolls out, flies off to the south, and later lands again.
func _line() -> void:
	var x := Airport.RUNWAY
	while is_inside_tree():
		standing = true
		await _pause(110.0)
		while taken:
			await get_tree().physics_frame
		standing = false
		jet.position = Airport.STAND
		jet.rotation = Vector3(0, -PI / 2.0, 0)
		jet_hum.play()
		await _pause(5.0)
		await _taxi([Vector3(-297, 0, 214), Vector3(-303, 0, 200), Vector3(-303, 0, 186), Vector3(-312, 0, 180), Vector3(x, 0, 172), Vector3(x, 0, 186)], 6.0)
		await _pause(3.0)
		# Take-off.
		var v := 6.0
		var climb := 0.0
		while jet.position.z < 1500.0:
			var d := await _tick()
			v = minf(v + d * 5.0, 75.0)
			jet.rotation.y = lerp_angle(jet.rotation.y, 0.0, minf(1.0, d * 3.0))
			jet.position.x = lerpf(jet.position.x, x, minf(1.0, d))
			if v > 36.0:
				climb = move_toward(climb, 0.24, d * 0.06)
			jet.rotation.x = -climb
			jet.position += Vector3(0, sin(climb) * v, cos(climb) * v) * d
			jet_speed = v
			_blow()
		jet.visible = false
		jet_hum.stop()
		await _pause(50.0)
		# Landing from the south, nose to the north.
		jet.visible = true
		jet_hum.play()
		jet.position = Vector3(x, 95.0, 1350.0)
		jet.rotation = Vector3(-0.05, PI, 0)
		v = 46.0
		while jet.position.z > 196.0:
			var d := await _tick()
			var left := jet.position.z - 372.0
			var high := maxf(0.0, left * 0.097) if left > 60.0 else 5.8 * pow(maxf(left, 0.0) / 60.0, 1.7)
			if left < 0.0:
				v = maxf(6.0, v - d * 6.0)
				jet.rotation.x = move_toward(jet.rotation.x, 0.0, d * 0.05)
			elif left < 60.0:
				jet.rotation.x = move_toward(jet.rotation.x, -0.10, d * 0.05)
			jet.position = Vector3(x, high, jet.position.z - v * d)
			jet_speed = v
			if left < 0.0 and left + v * d >= 0.0:
				game.sound.play("skid", jet.position, 2.0, 1.3)
			_blow()
		await _taxi([Vector3(x + 3, 0, 188), Vector3(-306, 0, 186), Vector3(-298, 0, 190), Vector3(-296, 0, 208), Airport.STAND], 6.0)
		jet.rotation = Vector3(0, PI / 2.0, 0)
		jet_hum.stop()
		if GameState.explore and game.player.global_position.distance_to(game.world.venues["airport"]["door"]) < 60.0:
			game.hud.show_toast("The plane from the coast has landed. Families press against the glass.")

signal never

func _tick() -> float:
	if is_inside_tree():
		await get_tree().physics_frame
	if not is_inside_tree():  # A new life has begun and this city is gone. Without a stop here the plane would fly on without time.
		await never
	return get_physics_process_delta_time()

func _pause(seconds: float) -> void:
	if is_inside_tree():
		await get_tree().create_timer(seconds, false, true).timeout
	if not is_inside_tree():
		await never

func _taxi(points: Array, v: float) -> void:
	for goal: Vector3 in points:
		while jet.position.distance_to(goal) > 1.0:
			var d := await _tick()
			var to := goal - jet.position
			jet.rotation.y = rotate_toward(jet.rotation.y, atan2(to.x, to.z), d * 0.5)
			jet_speed = move_toward(jet_speed, v if absf(angle_difference(jet.rotation.y, atan2(to.x, to.z))) < 0.7 else 2.0, d * 4.0)
			jet.position = jet.position.move_toward(goal, jet_speed * d)
			_blow()
	jet_speed = 0.0

## The sound of the engines, and what stands in the way on the ground.
func _blow() -> void:
	jet_hum.pitch_scale = 1.3 + jet_speed * 0.016
	jet_hum.volume_db = lerpf(-12.0, 3.0, minf(jet_speed / 60.0, 1.0))
	var p: CharacterBody3D = game.player
	if jet_speed > 4.0 and not p.down and game.rides.mode == "" and jet.position.y < 2.0:
		var q := jet.to_local(p.global_position)
		if absf(q.x) < 2.0 and absf(q.z) < 12.0:
			p.global_position += jet.basis.x * signf(q.x + 0.01) * 2.0
			game.city.body.throw(jet.basis.z * 5.0 + Vector3(0, 3, 0), 1.8)
			game.city.body.hurt(minf(jet_speed * 3.0, 80.0), "an aeroplane")

# --- The desk ----------------------------------------------------------------

func desk() -> void:
	var rows := [{"text": "A flight over the city", "note": "Ten minutes in the small aeroplane, as a passenger", "right": TOUR, "off": "" if GameState.coins >= TOUR else "Not enough coins"},
		{"text": "A flying lesson", "note": "You fly. The instructor sits beside you. Skill %d" % GameState.skill("flying"), "right": LESSON, "off": "" if GameState.coins >= LESSON else "Not enough coins"},
		{"text": "Send a parcel to your aunt abroad", "note": "Ties of kinship, by air mail", "right": 12, "off": "" if GameState.coins >= 12 else "Not enough coins"},
		{"text": "Help somebody who looks lost", "off": "" if not GameState.steps.get("used_today", {}).has("arrivals") else "Everybody has found their way today"}]
	var i: int = await game.sheet.open("City Airport", "\"Good day. Where would you like to be?\" You have %d coins." % GameState.coins, rows)
	match i:
		0:
			if GameState.spend(TOUR):
				await _begin("tour")
		1: await lesson()
		2:
			if GameState.spend(12):
				PrayerClock.advance(0.15)
				GameState.deed("people", "parcel_aunt", "Sent a parcel to family far away", 5.0, {"barakah": 3.0})
				game.city.phone.message("Aunt Salma", "A parcel! I cried before I had it open. Your cousin has already eaten the dates. May Allah keep you.")
		3:
			GameState.steps.get_or_add("used_today", {})["arrivals"] = true
			var k: int = await game.popup.ask("An old traveller", "He holds a paper with an address in the Old Quarter, and a suitcase tied with string. Taxi drivers circle him.", ["Walk him to the train and explain the stops", "Pay his ticket too, 2 coins", "Point, and go on"])
			if k == 2:
				return
			if k == 1 and not GameState.spend(2):
				k = 0
			PrayerClock.advance(0.3)
			GameState.deed("people", "helped_traveller", "Helped a traveller find the way", 4.0 if k == 0 else 6.0)
			game.hud.show_toast("\"May Allah make your roads easy.\" The dua of a traveller is not a small thing to be given.", 6.0)

func lesson() -> void:
	if not GameState.spend(LESSON):
		game.hud.show_toast("A lesson costs %d coins." % LESSON)
		return
	await _begin("lesson")

func _begin(what: String) -> void:
	var p: CharacterBody3D = game.player
	await game.hud.fade_to(1.0)
	_park()
	skip = false
	landings = 0
	time_up = 0.0
	told = 0.0
	flying = what
	done = false
	game.rides.mode = "fly"
	p.set_frozen(true)
	p.model.visible = false
	p.get_node("CollisionShape3D").set_deferred("disabled", true)
	p.spring_arm.add_excluded_object((small.find_children("*", "AnimatableBody3D", true, false)[0] as CollisionObject3D).get_rid())
	p.spring_arm.spring_length = 12.0
	p.pitch = -0.2
	small.position = Vector3(Airport.RUNWAY, 0, 172)
	small.rotation = Vector3.ZERO
	p.yaw = PI
	hum.play()
	await game.hud.fade_to(0.0)
	if what == "tour":
		tour_at = 0
		game.hud.show_lines("", "A flight over the city", "E skips the flight")
	else:
		game.hud.show_toast("Hold W to roll. When you are fast enough, hold S to lift the nose. A and D lean and turn, Space takes the power off.", 9.0)
	while flying != "":
		await get_tree().physics_frame

func finish() -> void:
	if done:
		return
	done = true
	var what := flying
	await game.hud.fade_to(1.0)
	flying = ""
	game.rides.mode = ""
	game.hud.meter("", 0.0)
	game.hud.hide_lines()
	var p: CharacterBody3D = game.player
	_park()
	p.global_position = Airport.SMALL + Vector3(2.6, 0.1, 2.4)
	p.model.visible = true
	p.get_node("CollisionShape3D").set_deferred("disabled", false)
	p.spring_arm.spring_length = p.zoom
	p.set_frozen(false)
	await game.hud.fade_to(0.0)
	PrayerClock.advance(0.25)
	if what == "tour":
		game.city.needs.add("stress", -18.0)
		game.hud.show_toast("From up there the whole city fits under one hand. \"Do they not see the birds, spreading and folding their wings?\"", 7.0)
	else:
		GameState.practise("flying", 4.0 + minf(time_up / 20.0, 8.0) + landings * 5.0)
		game.hud.show_toast("\"%s\" says the instructor, and lets go of the seat." % ("A real landing. I hardly had to pray." if landings > 0 else "Next time, all the way down by yourself."), 6.0)

func _physics_process(delta: float) -> void:
	if flying == "":
		return
	told = maxf(told - delta, 0.0)
	if flying == "tour":
		_tour(delta)
	else:
		_fly(delta, Input.get_vector("move_left", "move_right", "move_forward", "move_back"), Input.is_action_pressed("jump"))
	(small.get_node("Prop") as Node3D).rotate_z(delta * (12.0 + speed * 0.8))
	hum.pitch_scale = 0.9 + speed * 0.02
	var p: CharacterBody3D = game.player
	p.global_position = small.position + Vector3(0, 1.6, 0)
	game.rides._follow_behind(small.rotation.y, delta * 1.3)
	game.hud.meter("%d km/h    Height %d m" % [int(speed * 3.6), int(small.position.y)], clampf(speed / 45.0, 0.0, 1.0))
	if skip and (flying == "tour" or (not aloft and speed < 2.5)):
		skip = false
		finish.call_deferred()
	elif skip:
		skip = false
		_say("\"Not up here,\" says the instructor. Land and stop first.")

func _say(text: String) -> void:
	if told <= 0.0:
		told = 6.0
		game.hud.show_toast(text, 4.0)

func over_field(at: Vector3) -> bool:
	return absf(at.x - Airport.RUNWAY) < 26.0 and at.z > 146.0 and at.z < 560.0

## `stick`: x leans to the right, y pulls the nose up.
func _fly(delta: float, stick: Vector2, idle: bool) -> void:
	var at := small.position
	if not aloft:
		var push := 6.5 if stick.y < -0.1 and not idle else (-7.0 if idle else -1.6)
		if stick.y > 0.1 and speed > LIFT:
			push = 5.0
		speed = clampf(speed + push * delta, 0.0, 40.0)
		small.rotation.y -= stick.x * delta * clampf(speed / 6.0, 0.0, 1.0) * lerpf(1.0, 0.25, minf(speed / 30.0, 1.0))
		bank = move_toward(bank, 0.0, delta)
		pitch = move_toward(pitch, 0.16 if stick.y > 0.1 and speed > LIFT - 3.0 else 0.0, delta * 0.4)
		if stick.y > 0.1 and speed > LIFT and pitch > 0.08:
			aloft = true
		at += small.basis.z.slide(Vector3.UP).normalized() * speed * delta
		at.y = 0.0
		if not over_field(at) and speed > 8.0:
			speed = maxf(6.0, speed - delta * 18.0)
			_say("Grass. The instructor steps on the brakes.")
		at.x = clampf(at.x, -345.0, -268.0)
		at.z = clampf(at.z, 152.0, 700.0)
	else:
		time_up += delta
		var goal := (20.0 if idle else CRUISE) - sin(pitch) * 14.0
		speed = move_toward(speed, goal, delta * 4.0)
		pitch = move_toward(pitch, clampf(stick.y * 0.42, -0.36, 0.42), delta * (0.55 if absf(stick.y) > 0.1 else 0.3))
		bank = move_toward(bank, stick.x * 0.75, delta * (1.1 if absf(stick.x) > 0.1 else 0.7))
		small.rotation.y -= tan(bank) * 9.8 / maxf(speed, 12.0) * delta
		var sink := maxf(0.0, LIFT + 3.0 - speed) * 0.55
		var head := Vector3(sin(small.rotation.y), 0, cos(small.rotation.y))
		var fall := sin(pitch) * speed - sink
		at += (head * cos(pitch) * speed + Vector3(0, fall, 0)) * delta
		# The second stick.
		var low := 0.0 if over_field(at) else (92.0 if at.z < 146.0 and absf(at.x) < 330.0 else 22.0)
		if at.y < low:
			at.y = move_toward(small.position.y, low, delta * 16.0)
			pitch = maxf(pitch, 0.12)
			_say("\"I have it,\" says the instructor, and the nose comes up. Too low here.")
		if at.y > 420.0:
			at.y = 420.0
			_say("High enough. Any higher and we need another licence.")
		var mid := Vector3(-120, 0, 120)
		if Vector2(at.x - mid.x, at.z - mid.z).length() > 640.0:
			small.rotation.y = rotate_toward(small.rotation.y, atan2(mid.x - at.x, mid.z - at.z), delta * 0.6)
			_say("The instructor points back to the city.")
		if at.y <= 0.0:
			if fall < -4.5 or absf(bank) > 0.35:
				pitch = 0.16
				at.y = 0.4
				speed = maxf(speed, LIFT + 4.0)
				_say("The wheels hit hard and you jump. \"Again, and softer. Less nose, less speed.\"")
			else:
				at.y = 0.0
				aloft = false
				landings += 1
				game.sound.play("skid", at, -8.0, 1.5)
				_say("You are down. Space to brake, and E to get out when you stand still.")
	small.position = at
	small.rotation = Vector3(-pitch, small.rotation.y, 0)
	small.rotate_object_local(Vector3.BACK, bank)

## The way of the sightseeing flight, over every part of the city.
const ROUND := [Vector3(-318, 60, 520), Vector3(-200, 95, 420), Vector3(0, 105, 250), Vector3(148, 105, 180), Vector3(190, 125, -60), Vector3(120, 130, -200), Vector3(-44, 115, -190), Vector3(-160, 110, -140), Vector3(-80, 105, 0), Vector3(-160, 100, 200), Vector3(-250, 90, 480), Vector3(-318, 60, 640), Vector3(-318, 1, 400)]

func _tour(delta: float) -> void:
	if not aloft and tour_at < ROUND.size() - 1:
		_fly(delta, Vector2(0, -1) if speed < 25.0 else Vector2(0, 1), false)
		return
	if not aloft:
		_fly(delta, Vector2.ZERO, true)
		if speed < 1.0:
			skip = true
		return
	var goal: Vector3 = ROUND[tour_at]
	var to := goal - small.position
	if Vector2(to.x, to.z).length() < 40.0 and tour_at < ROUND.size() - 1:
		tour_at += 1
	var last := tour_at == ROUND.size() - 1
	var turn := angle_difference(small.rotation.y, atan2(to.x, to.z))
	speed = move_toward(speed, CRUISE if not last else 25.0, delta * 3.0)
	bank = move_toward(bank, clampf(-turn * 1.4, -0.55, 0.55), delta * 0.6)
	small.rotation.y -= tan(bank) * 9.8 / speed * delta
	var slope := clampf(to.y / maxf(Vector2(to.x, to.z).length(), 1.0), -0.3, 0.3)
	pitch = move_toward(pitch, slope, delta * 0.2)
	small.position += Vector3(sin(small.rotation.y) * cos(pitch), sin(pitch), cos(small.rotation.y) * cos(pitch)) * speed * delta
	if last and small.position.y < 1.4:
		small.position.y = 0.0
		aloft = false
		pitch = 0.0
	small.rotation = Vector3(-pitch, small.rotation.y, 0)
	small.rotate_object_local(Vector3.BACK, bank)

func _unhandled_input(event: InputEvent) -> void:
	if flying != "" and event.is_action_pressed("interact") and not event.is_echo():
		get_viewport().set_input_as_handled()
		skip = true
