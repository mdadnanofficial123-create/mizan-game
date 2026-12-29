extends CharacterBody3D
## A vehicle the player drives: car, van, pickup or motorbike. It has weight, springs, gears and tyres that hold only so much on
## each surface, slides on wet roads and mud, wears out, burns fuel, breaks part by part, and brakes by itself for children.

const Car := preload("res://scripts/world/car.gd")
const Roads := preload("res://scripts/world/roads.gd")
const Kit := preload("res://scripts/world/kit.gd")
const Player := preload("res://scripts/player.gd")
const Ground := preload("res://scripts/world/ground.gd")
const Trail := preload("res://scripts/world/trail.gd")
const LowBeam := preload("res://scripts/world/low_beam.gd")
const GEARS := {"car": 5, "sport": 6, "pickup": 5, "van": 5, "truck": 6, "tuktuk": 4, "motorbike": 5, "scooter": 1, "quad": 3}
const Panels := preload("res://scripts/world/panels.gd")
## How high the middle of its weight lies, in metres, with whoever and whatever is in it. With half the distance between the wheels this
## gives everything about tipping: the inner wheels lift when the push to the side is more than g x half the track / height, and it goes
## over once the weight is past the outer wheels. So a car slides before it lifts and only a kerb, a slope or a blow throws it over,
## while a loaded truck lifts its wheels in a bend taken too fast. On a quad the rider leans into the bend, which counts as lower.
const HIGH := {"truck": 1.28, "bus": 1.16, "van": 0.88, "pickup": 0.76, "tuktuk": 0.64, "quad": 0.45, "car": 0.55, "sport": 0.45}
const TRACK := 0.85  # Where the outer edge of the tyre stands, as a part of half the width.
## Which wheels the engine turns. In front: pulls itself wide when one presses on in a bend. At the back: the tail comes round. All four:
## away from mud and wet ground without spinning.
const DRIVES := {"car": "front", "pickup": "all", "quad": "all"}
const SOFT := {"sport": 0.55, "pickup": 1.15, "van": 1.25, "truck": 1.3, "tuktuk": 1.2, "quad": 0.9}  # How far the springs give way.
const ROUGH := {"pickup": 0.55, "quad": 0.35, "truck": 0.75, "motorbike": 0.8, "sport": 1.35}  # How much bad ground bothers it.

signal ran_red
signal crashed(force: float)

var room := Vector2(INF, INF)  # Metres ahead and behind until the open part of the island ends, see bigger/edge.gd.
signal ran_dry
signal sliding
signal dressed
signal goes_over(side: float)
signal splashed
signal landed(force: float)
signal lay_down(at: Vector3, way: Vector3)  # A machine on two wheels has hit the ground, still sliding that way.
signal worn_out(part: String)
signal ticked(on: bool)  # The relay of the indicators.

var spec := {"model": "car", "top": 26.0, "push": 5.0, "grip": 1.0, "brake": 8.8, "tank": 40.0, "thirst": 1.0, "half": 2.1, "wide": 0.86, "steer": 1.0}
var state := {}  # Fuel, wear and paint. Empty for the family car of the story, which needs no care.
var alone := false:  # The driver has jumped out: it rolls on by itself, off the accelerator, until it stands.
	set(yes):
		alone = yes
		show_lamps()
var driving := false:
	set(yes):
		driving = yes
		if yes:
			alone = false
			held = 0.0
		else:
			blink = 0
			lights = -1.0
		_stand_out()
		show_lamps()
var water := Callable()  # What water lies at a place.
const LYING := 1.25  # Radians. A machine on two wheels that lies on its side rests on bar and peg.
var fallen := 0.0  # Two wheels and nobody on them: -1 or 1 is the side it falls to or lies on, 0 it stands. Only topple and lift_up change it.
var topples := 0.0  # How fast it tips over.
var slides := Vector3.ZERO
var flood := 0.0  # How much of it has run in, from 0 to 1. Then it goes down.
var surface := 0.0  # Height of that water.
var look := 0.0
var speed := 0.0  # Along the vehicle. `slip` is the speed sideways.
var slip := 0.0
var people := Callable()  # Everyone in the street, as [position, radius].
var traffic: Node3D
var road_grip := Callable()  # From the weather, 1 on a dry road.
var ground_at := Callable()  # Which surface lies at a place, see ground.gd.
var under := "asphalt"
var wet := 0.0
var gear := 1
var rpm := 0.0  # From 0 to 1 of what the engine can turn.
var shifting := 0.0
var pull := 0.0  # How the speed changes, in metres a second each second.
var locks := 0.0  # How hard the wheels rub because they are braked, from 0 to 1. `by_hand`: only those at the back.
var by_hand := false
var drift := 0.0  # From 0 to 1: the back has let go, and the accelerator and the wheel keep it out there.
var spin := 0.0  # A blow beside the middle turns it round.
var weight := 1300.0
var slope := Vector2.ZERO  # The ground under it: forward and to the side.
var lean := Vector3.ZERO  # What the springs give: nose down, side up, height. `sway` is how fast they move.
var sway := Vector3.ZERO
var trail: CPUParticles3D
var junction: Variant = null
var braking := false
var off_road := false
var shape: CollisionShape3D
var hull: Node3D
var leans := 0.0  # On the foot of the rider, or on its stand.
var above: Array[CollisionShape3D] = []  # The solid pieces of it, all but the first.
var bulk := Vector3.ONE  # All of it, from a hand above the road.
var beam: MeshInstance3D
var own_light: SpotLight3D  # The real one, only while somebody drives: low_beam.gd.
var glazing: Node3D
var last_speed := 0.0
var fall := 0.0
var skid_wait := 0.0
var hit_at := Vector3.ZERO  # Where it was hit last, and by what.
var hit_on: Node
var hit_way := Vector3.ZERO  # Away from what was hit.
var felt := 0.0  # What wreck.gd worked out for a blow against another vehicle, and how both go on from there.
var knocked: Variant = null
var tumbling: RigidBody3D  # While it is thrown about, see rollover.gd.
var over := false  # It lies on its side or roof.
var tip := 0.0  # Two wheels in the air: how far, and how fast it goes, in radians.
var tip_v := 0.0
var came_over := ""  # The ground a moment ago.
var wheel := 0.0  # Where the steering stands, -1 to 1. It takes a moment to turn, longer when it is fast.

func _init() -> void:
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	hull = Node3D.new()
	add_child(hull)
	shape = CollisionShape3D.new()
	add_child(shape)
	dress(Color("4f7a8c"))

## The driver is seen: nothing closes them in.
func open_air() -> bool:
	return bool(spec.get("open", spec["model"] == "motorbike"))

## Two wheels fall over.
func two_wheels() -> bool:
	return spec["model"] in ["motorbike", "scooter"]

## The side stand is out while nobody rides.
func _stand_out() -> void:
	var wheels := Car.Wheels.of(hull)
	if wheels:
		wheels.stands = not driving

func dress(color: Color) -> void:
	for c in hull.get_children():
		hull.remove_child(c)
		c.queue_free()
	var made := Car.build(spec["model"], color, true)
	beam = made.get_node_or_null("beam")
	if made.has_node("driver"):
		made.get_node("driver").visible = false  # Whoever drives it sits there in person, see drivers.gd.
	glazing = made.get_node_or_null("body_glass")
	hull.add_child(made)
	made.get_node("Wheels").set_stand(not driving)
	windows()
	show_lamps()
	var tall: float = maxf(1.25, Car.SIZE[spec["model"]].y) - 0.3
	weight = float(load("res://scripts/systems/breakage.gd").WEIGHT.get(spec["model"], 1300.0))
	bulk = Vector3(spec["wide"] * 2.0, tall, spec["half"] * 2.0)
	# As it is seen, but it begins a little over the ground, so that kerbs do not stop it.
	for cs in above:
		cs.queue_free()
	above.clear()
	var all := Car.hulls(spec["model"], 0.3)
	shape.shape = all[0]
	for i in range(1, all.size()):
		var cs := CollisionShape3D.new()
		cs.shape = all[i]
		cs.disabled = shape.disabled
		add_child(cs)
		above.append(cs)
	lay(Transform3D.IDENTITY)
	dressed.emit()

func show_car(on: bool) -> void:
	visible = on
	solid(on)

func solid(on: bool) -> void:
	for cs: CollisionShape3D in [shape] + above:
		cs.set_deferred("disabled", not on)

## Turns what is solid with the vehicle: along a hill, or on its side.
func lay(t: Transform3D) -> void:
	for cs: CollisionShape3D in [shape] + above:
		cs.transform = t

func ups(id: String) -> int:
	return int(state.get("ups", {}).get(id, 0))

func wear(id: String) -> float:
	return float(state.get(id, 100.0)) / 100.0

## Broken ones are out until the garage puts in new ones.
func windows() -> void:
	if is_instance_valid(glazing):
		Panels.show_glass(hull.get_child(-1), wear("glass") >= 0.6)
	if state.has("pane") and hull.get_child_count() > 0:  # Somebody came in by this window.
		if wear("glass") >= 1.0:
			state.erase("pane")
		elif Panels.split(hull.get_child(-1), spec["model"]) and Panels.pane(hull.get_child(-1), state["pane"]):
			Panels.pane(hull.get_child(-1), state["pane"]).visible = false

func lamps_work() -> bool:
	return wear("lamps") > 0.4

func _surface() -> void:
	under = ground_at.call(global_position) if ground_at.is_valid() else "asphalt"
	# The weather makes the ground 0.6 wet at most, and then its grip is 0.77.
	wet = clampf((1.0 - float(road_grip.call())) / 0.228, 0.0, 1.0) if road_grip.is_valid() else 0.0
	off_road = not under in ["asphalt", "paving"]

func rough() -> float:
	return float(ROUGH.get(spec["model"], 1.0))

func grip() -> float:
	var g: float = spec["grip"] * (0.7 + 0.3 * wear("tyres")) * (1.0 + 0.08 * ups("tyres"))
	var holds := Ground.grip(under, wet)
	return g * (lerpf(holds, maxf(holds, 0.85), clampf(1.0 - rough(), 0.0, 1.0)) if off_road else holds)

## The gearbox works by itself. Gives how hard the engine pulls, 1 on average.
func _engine(delta: float, top: float) -> float:
	var count: int = GEARS.get(spec["model"], 5)
	var v := absf(speed)
	var reach := func(i: int) -> float: return top * 1.04 * pow(float(i) / count, 0.85)
	gear = clampi(gear, 1, count)
	shifting = maxf(0.0, shifting - delta)
	if shifting <= 0.0:
		var other := gear
		if gear < count and v > reach.call(gear) * 0.92:
			other += 1
		elif gear > 1 and v < reach.call(gear - 1) * 0.70:
			other -= 1
		if other != gear:
			gear = other
			shifting = 0.14 + 0.5 * (1.0 - wear("gearbox"))
	rpm = lerpf(rpm, clampf(v / reach.call(gear), 0.16, 1.0), minf(1.0, delta * 9.0))
	var turns := 1.0 if count == 1 else 1.12 - 0.6 * (rpm - 0.65) * (rpm - 0.65)
	return turns * (0.7 + 0.3 * wear("gearbox")) * (0.3 if shifting > 0.0 else 1.0)

## A blow of this force at this place. What sits there suffers most, and the marks it leaves are in wreck.gd.
func take(force: float, at: Vector3) -> void:
	if two_wheels():
		at.x = 0.0
	spin = clampf(spin + at.x / float(spec["wide"]) * signf(at.z) * force * 0.05, -0.9, 0.9)
	if state.is_empty():
		return
	state["dents"] = minf(100.0, float(state["dents"]) + minf(force * 2.2, 34.0))  # Never from whole to burning in one blow.
	var half: float = spec["half"]
	var hurt := {"engine": 0.4, "steering": 0.4}
	if at.z > half * 0.5:
		hurt = {"engine": 0.6, "steering": 0.8, "lamps": 3.0, "glass": 4.0}
	elif at.z < -half * 0.5:
		hurt = {"engine": 0.2, "gearbox": 1.2, "glass": 4.0}
	else:
		hurt = {"engine": 0.3, "steering": 1.2, "tyres": 0.5, "glass": 5.0}
	if absf(at.x) > 0.15 and hurt.has("steering"):
		state["pulls"] = signf(at.x)
	for part: String in hurt:
		var was := float(state.get(part, 100.0))
		state[part] = maxf(10.0, was - force * float(hurt[part]))
		if part != "engine" and part != "tyres" and was >= 60.0 and float(state[part]) < 60.0:
			worn_out.emit(part)
	windows()
	show_lamps()

var scraped := 0.0  # Seconds until scraping over the next kerb is heard and felt again.

## Does it only touch something low that has come in between its wheels, like the kerb of a quay it tips over? That scrapes and slows,
## it does not stop the car like a wall. Everything it touches has to be of that kind.
func _on_belly() -> bool:
	var many := get_slide_collision_count()
	for i in many:
		var c := get_slide_collision(i)
		if c.get_normal().y > 0.7:
			continue
		var at := to_local(c.get_position())
		if not c.get_collider() is StaticBody3D or at.y > 0.45 or absf(at.z) > float(spec["half"]) * 0.72 or absf(to_local(global_position + c.get_normal()).z) < 0.7:
			return false
	return many > 0


## A push from below, as from something under the wheels.
func jolt(hard: float) -> void:
	sway.z += hard

# --- Lamps ---------------------------------------------------------------------

const FLASH := Vector2(0.38, 0.72)  # Lit for so long, of so long.
var lights := -1.0  # The headlights: -1 by themselves after dark, 0 off by hand, 1 on by hand.
var blink := 0  # 1 the left indicator, -1 the right one, as the steering counts.
var hazard := false
var lit := false  # Whether the indicators are in the bright half of a flash.
var flash := 0.0
var held := 0.0  # Seconds the wheel has been held over at the pace of a corner.
var turned := 0.0  # How far it has come round since the indicator was set, and for how long it has gone straight since.
var faced := 0.0
var straight := 0.0
var brakes := false

func has_indicators() -> bool:
	return spec["model"] != "quad"

func has_power() -> bool:
	return lamps_work() and flood < 0.6 and not state.get("burnt", false)

## The headlights the other way round from how they are now.
func switch_lights() -> void:
	var on := lights > 0.0 or (lights < 0.0 and Kit.night > 0.05)
	lights = 0.0 if on else 1.0
	show_lamps()

## Sets the indicator of this side, or takes it back.
func indicate(side: int) -> void:
	blink = 0 if blink == side or not has_indicators() else side
	_begin_flash()

func switch_hazard() -> void:
	hazard = not hazard and has_indicators()
	_begin_flash()

func _begin_flash() -> void:
	flash = 0.0
	turned = 0.0
	faced = rotation.y
	straight = 0.0
	lit = false
	show_lamps()

## The indicators and the brake lamps, only while somebody drives or the hazard lights are on.
func _mind_lamps(delta: float) -> void:
	if driving:
		_mind_turn(delta)
		if lights < 0.0:
			_shine(lights if has_power() else 0.0)  # They come on by themselves as it gets dark.
	var stops := driving and (braking or Input.is_action_pressed("jump") or (speed > 0.3 and Input.is_action_pressed("move_back")))
	var now := false
	if (blink != 0 or hazard) and has_power():
		now = fmod(flash, FLASH.y) < FLASH.x
		flash += delta
	if now != lit or stops != brakes:
		if now != lit and driving:
			ticked.emit(now)
		lit = now
		brakes = stops
		show_lamps()

## Whoever steers hard at the pace of a corner means to turn, so the indicator comes on by itself. It goes out when the turn is done.
func _mind_turn(delta: float) -> void:
	if blink == 0:
		held = held + delta if absf(wheel) > 0.9 and speed > 1.5 and speed < 9.0 and not hazard else 0.0
		if held > 0.35 and has_indicators():
			blink = 1 if wheel > 0.0 else -1
			_begin_flash()
			turned = 0.3
		return
	turned += angle_difference(faced, rotation.y) * blink
	faced = rotation.y
	straight = straight + delta if absf(wheel) < 0.15 and absf(speed) > 1.0 else 0.0
	if turned > 0.45 and straight > 0.5:
		blink = 0
		held = 0.0

## The real light at the front of the vehicle one drives.
func _shine(head: float) -> void:
	var how := (Kit.night if head < 0.0 else head) if driving else 0.0
	if own_light == null:
		if how <= 0.01:
			return
		own_light = LowBeam.new()
		hull.add_child(own_light, false, Node.INTERNAL_MODE_FRONT)
		own_light.position = Vector3(0, 0.72, float(spec["half"]) + 0.05)
		own_light.rotation = Vector3(0.10, PI, 0)
	own_light.shine(how)

## Hands the state of all lamps to the model.
func show_lamps() -> void:
	if not is_instance_valid(hull) or hull.get_child_count() == 0:
		return
	var power := has_power()
	var head := (lights if driving or alone else 0.0) if power else 0.0
	if is_instance_valid(beam):
		beam.visible = head != 0.0
	_shine(head)
	Car.lamps(hull.get_child(-1), Vector4(head, 1.0 if lit and (hazard or blink > 0) else 0.0, 1.0 if lit and (hazard or blink < 0) else 0.0, 1.0 if brakes and power else 0.0))

func _physics_process(delta: float) -> void:
	if driving or hazard:
		_mind_lamps(delta)
	if is_instance_valid(tumbling):
		return
	if over:
		speed = 0.0
		slip = 0.0
		if trail:
			trail.emitting = false
		return
	if flood > 0.0:
		_sink(delta)
		return
	if fallen != 0.0:
		_topple(delta)
		return
	if alone and two_wheels() and absf(speed) < 4.0:  # Slow and without a rider it does not stay up.
		topple(signf(wheel) if absf(wheel) > 0.05 else 1.0, velocity * 0.6)
		return
	if alone and absf(speed) < 0.2:
		alone = false
	if not driving and not alone:
		speed = 0.0
		slip = 0.0
		if trail:
			trail.emitting = false
		if lean != Vector3.ZERO:
			_settle()
		look -= delta
		if look <= 0.0:  # A parked one may have been left or pushed in.
			look = 1.5
			if visible and _afloat():
				flood = 1.0
			elif visible and not hull.get_child_count() == 0:
				_stand_down()
		return
	if _afloat():
		flood = 0.01
		splashed.emit()
		return
	_surface()
	var g := grip()
	var drag: float = float(Ground.surface(under)["drag"]) * rough() * (1.0 + 0.5 * wet)
	var top: float = spec["top"] * (0.65 + 0.35 * wear("engine")) * (1.0 + 0.07 * ups("engine")) * (1.0 - 0.18 * drag)
	var lame: float = state.get("lame", 0.0)  # A wheel is gone: it drags itself along, to that side.
	if lame != 0.0:
		top = minf(top, 4.5)
	var push: float = spec["push"] * (1.0 + 0.15 * ups("engine"))
	var dry: bool = state.has("fuel") and float(state["fuel"]) <= 0.0
	var pedal := Input.get_action_strength("move_forward") - Input.get_action_strength("move_back") if driving else 0.0
	var drives: String = DRIVES.get(spec["model"], "back")
	var hand_brake := driving and Input.is_action_pressed("jump")
	var stop: float = spec["brake"] * minf(g, 1.0) * (0.6 + 0.4 * wear("brakes")) * (1.0 + 0.12 * ups("brakes"))
	var strong := _engine(delta, top)
	if hand_brake:
		speed = move_toward(speed, 0.0, delta * stop * 0.8)
	elif pedal > 0.0:
		if speed < 0.0:
			speed = move_toward(speed, 0.0, delta * stop)
		elif not dry:
			speed = move_toward(speed, top, delta * push * maxf(0.25, 1.15 - speed / top) * minf(g * (1.6 if drives == "all" else 1.1), 1.0) * strong)
		else:
			speed = move_toward(speed, 0.0, delta * 2.4)
	elif pedal < 0.0:
		speed = move_toward(speed, 0.0 if speed > 0.0 or dry else -4.0, delta * (stop if speed > 0.0 else 3.0))
	else:
		# Off the accelerator the engine holds it back, and the air does when it is fast.
		speed = move_toward(speed, 0.0, delta * ((1.7 + 1.9 * rpm) * minf(1.0, 0.4 + absf(speed) / 5.0) + 0.0035 * speed * speed if not dry else 2.4))
	by_hand = hand_brake
	var rubs := absf(speed) > 2.5 and (hand_brake or pedal * speed < 0.0)
	locks = move_toward(locks, 1.0 if rubs else 0.0, delta * (3.2 if rubs else 6.0))
	speed = move_toward(speed, 0.0, delta * drag * minf(absf(speed) / 3.0, 1.0))
	if state.has("fuel") and not dry:
		state["fuel"] = maxf(0.0, float(state["fuel"]) - delta * (0.004 + absf(speed) * 0.0022 * (1.3 if pedal > 0.0 else 0.6)) * float(spec["thirst"]))
		if float(state["fuel"]) <= 0.0:
			ran_dry.emit()
	var left := room.x if speed >= 0.0 else room.y
	if left < INF:  # The open part of the island ends there: it rolls to a stop before the rails, and can always go back.
		speed = signf(speed) * minf(absf(speed), sqrt(14.0 * maxf(left - float(spec["half"]) - 8.2, 0.0)))
	_mind_people()
	var steer := Input.get_action_strength("move_left") - Input.get_action_strength("move_right") if driving else 0.0
	var home := absf(steer) < absf(wheel) or steer * wheel < 0.0  # Going back to the middle is quicker.
	wheel = move_toward(wheel, steer, delta * (8.0 if home else lerpf(6.5, 3.4, clampf(absf(speed) / 18.0, 0.0, 1.0))))
	var turn: float = wheel * clampf(speed / 5.0, -1.0, 1.0) * lerpf(1.5, 0.7, clampf(absf(speed) / 18.0, 0.0, 1.0)) * float(spec["steer"]) * (1.25 if hand_brake else 1.0)
	# Fast, nobody turns the wheel farther than the tyres can follow, apart from a little.
	var most_ := 13.0 * float(spec["steer"]) * (1.4 if hand_brake else 1.0) / maxf(absf(speed), 1.0)
	turn = clampf(turn, -most_, most_)
	# Steering that took a blow pulls to one side.
	turn += float(state.get("pulls", 1.0)) * clampf(0.7 - wear("steering"), 0.0, 0.6) * 0.14 * clampf(speed / 8.0, -1.0, 1.0)
	turn += lame * 0.16 * clampf(speed / 4.0, -1.0, 1.0)
	# The wheels hold only so much. What they cannot hold becomes a slide. Braking presses the front wheels down and lifts the
	# back ones, pulling away does the opposite, and a tyre that is busy braking has less left for the bend.
	var front := clampf(0.5 - pull * 0.02, 0.25, 0.75)
	var busy := 1.0 - 0.3 * pow(clampf(absf(pull) / maxf(12.0 * g, 1.0), 0.0, 1.0), 2.0)
	var hangs := absf(slip) > absf(speed) * 0.1
	var lets_go := speed > 6.0 and not two_wheels() and ((hand_brake and absf(steer) > 0.2) or (hangs and pedal > 0.0 and drives != "front" and (drift > 0.15 or absf(steer) > 0.8)))
	drift = move_toward(drift, 1.0 if lets_go else 0.0, delta * (5.0 if lets_go else 1.8))
	var loose := drift * (0.35 if spec["model"] in ["bus", "truck", "tuktuk"] else 1.0)
	var against := steer * slip < 0.0 and hangs  # Steering into the slide catches it.
	var hold := 11.0 * g * (0.4 if hand_brake else lerpf(1.0, 0.55, loose)) * busy
	var steers := hold * (0.6 + 0.8 * front) * (0.9 if drives == "front" and pedal > 0.0 else 1.0)
	hold *= 1.4 - 0.8 * front
	var wanted := absf(turn * speed)
	if wanted > hold and wanted > 0.1:
		slip += turn * speed * delta * (1.0 - hold / wanted) * 2.0
	# In the wet the nose runs wide before the back comes round, which a driver can feel and correct.
	if wanted > steers and wanted > 0.1:
		turn *= lerpf(1.0, steers / wanted, lerpf(0.55, 0.68, wet))
	rotation.y += (turn + spin) * delta
	spin = move_toward(spin, 0.0, delta * 2.2)
	slip = move_toward(slip, 0.0, delta * hold * 0.9 * lerpf(1.0, 2.6 if against else 0.6, loose))
	speed = move_toward(speed, 0.0, delta * absf(slip) * 0.3 * loose)
	# A slide has an end: past this angle the tyres scrub it off. Only the hand brake throws the car further round.
	var most := absf(speed) * (0.5 if hand_brake else lerpf(lerpf(0.14, 0.08, wet), lerpf(0.52, 0.4, wet), loose))  # Rain makes it slide sooner, not further.
	slip = move_toward(slip, clampf(slip, -most, most), delta * 16.0)
	skid_wait -= delta
	if absf(slip) > 1.6 and skid_wait <= 0.0:
		skid_wait = 0.6
		sliding.emit()
		if not state.is_empty():
			state["tyres"] = maxf(0.0, float(state["tyres"]) - 0.12)
	elif locks > 0.8 and absf(speed) > 8.0 and skid_wait <= 0.0 and wet < 0.3:
		skid_wait = 0.9
		sliding.emit()
	var flat := Basis(Vector3.UP, rotation.y)
	velocity = flat * Vector3(-slip, 0, speed)
	var before := global_position
	move_and_slide()
	global_position.y = before.y  # A sloping bonnet does not lift the other vehicle: only the ground says how high it is.
	_shove(flat * Vector3(-slip, 0, speed))
	_ground(delta)
	var moved := global_position - before
	moved.y = 0.0
	var real := moved.dot(flat.z) / delta
	var scrapes := absf(speed) > 0.5 and _on_belly()
	if scrapes:
		global_position += flat.z * (speed - real) * delta
		real = move_toward(speed, 0.0, delta * 6.0)
		if absf(speed) > 4.0 and scraped <= 0.0:
			crashed.emit(3.0)
			take(2.0, Vector3(0, 0.1, 0))
		scraped = 0.8
	scraped -= delta
	# A blow at an angle only turns it aside, but the sheets feel it all the same.
	var closing := 0.0
	var wall_ := Vector3.ZERO
	if get_slide_collision_count() > 0 and not scrapes:
		wall_ = (get_slide_collision(0).get_normal() * Vector3(1, 0, 1)).normalized()
		closing = -(flat * Vector3(-slip, 0, speed)).dot(wall_)
	var glances := absf(real) >= absf(speed) * 0.6 and closing > 3.0
	if glances or absf(real) < absf(speed) * 0.6:
		var force := closing if glances else absf(speed) - absf(real)
		if force > 3.0:
			hit_on = null
			hit_at = global_position + basis.z * float(spec["half"]) * signf(speed) + Vector3(0, 0.7, 0)
			if get_slide_collision_count() > 0:
				hit_at = get_slide_collision(0).get_position()
				hit_at.y = maxf(hit_at.y, global_position.y + 0.55)
				hit_on = get_slide_collision(0).get_collider()
				hit_way = get_slide_collision(0).get_normal()
				var level := (hit_way * Vector3(1, 0, 1)).normalized()
				# Touched in the middle of a step, it still rolled a part of the way. What is left of its speed along the wall tells the whole blow.
				var square := level.dot(flat.z)  # 1 or -1: head on. Near 0: along a wall.
				var rest := speed * (1.0 - square * square)
				if not glances and absf(rest) < absf(real) and not (hit_on is RigidBody3D and hit_on.mass < 25.0):
					real = rest
					force = absf(speed) - absf(real)
			if hit_on is Node and hit_on.has_meta("edge"):  # Nothing that anybody can see: no crash.
				force = 6.0
				speed = 0.0
			elif hit_on is RigidBody3D and hit_on.mass < 25.0:  # A cone, a ball, a box: it flies off, the car goes on.
				force = 0.0
			elif hit_on is Node and hit_on.get_parent() and "alive" in hit_on.get_parent():  # Somebody on foot is no wall.
				force = 0.0
				real = speed * 0.9
			else:
				felt = force
				knocked = null
				var gives := 1.0
				if hit_on is RigidBody3D and not hit_on.freeze:  # What is heavy but loose takes its share and is pushed along.
					gives = hit_on.mass / (hit_on.mass + weight)
					real = lerpf(speed, real, gives)
					felt = force * gives
				crashed.emit(felt)
				take(felt * (1.35 if hit_on is StaticBody3D and knocked == null else 1.0), to_local(hit_at))  # Nothing hurts like what does not move at all.
		if knocked != null:  # Two vehicles: both go on with what the blow left them.
			speed = (knocked[0] as Vector3).dot(flat.z)
			slip = -(knocked[0] as Vector3).dot(flat.x)
			spin = clampf(spin + float(knocked[1]), -1.6, 1.6)
			last_speed = speed
			knocked = null
		elif glances:  # On along the wall, a little slower for the scraping.
			if force > 0.0:
				var on := flat * Vector3(-slip, 0, speed)
				on -= wall_ * on.dot(wall_)
				speed = on.dot(flat.z) * 0.94
				slip = -on.dot(flat.x)
				spin = clampf(spin + signf(flat.z.cross(wall_).y) * signf(speed) * minf(force * 0.06, 0.8), -1.6, 1.6)
				last_speed = speed
		else:
			speed = real if force < 6.0 else -signf(speed) * minf(force * 0.07, 1.1)
	if not state.is_empty():
		var far := moved.length()
		state["km"] = float(state["km"]) + far / 100.0
		state["tyres"] = maxf(0.0, float(state["tyres"]) - far * 0.0012)
		state["brakes"] = maxf(0.0, float(state["brakes"]) - (far * 0.004 if hand_brake or pedal < 0.0 else 0.0))
		state["engine"] = maxf(10.0, float(state["engine"]) - far * 0.0006)
		state["dirt"] = minf(100.0, float(state["dirt"]) + far * float(Ground.surface(under)["dirt"]) * (1.0 + 1.5 * wet))
	pull = lerpf(pull, clampf((speed - last_speed) / delta, -16.0, 16.0), minf(1.0, delta * 9.0))
	_tip(delta, turn * speed)
	if is_instance_valid(tumbling):
		return  # From here on the loose body says where it is.
	_spring(delta, turn)
	last_speed = speed
	_leave_trail(g)
	_mind_lights()

## Loose things in the way take over the speed of the bumper, each by its own weight against that of the vehicle.
func _shove(v: Vector3) -> void:
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		var thing := hit.get_collider() as RigidBody3D
		if thing == null:
			continue
		thing.sleeping = false
		var way := -hit.get_normal()
		var lacks := v.dot(way) * 1.1 - thing.linear_velocity.dot(way)
		if lacks > 0.0:
			thing.apply_impulse(way * lacks * thing.mass * weight / (thing.mass + weight) + Vector3(0, minf(lacks * 0.05, 0.4) * thing.mass, 0), hit.get_position() - thing.global_position)

## The weight on the outer wheels: how far they stand from the middle, and how high it lies.
func balance() -> Vector2:
	return Vector2(float(spec["wide"]) * TRACK * (0.8 if spec["model"] == "tuktuk" else 1.0), HIGH.get(spec["model"], 0.55))

## In a bend that is too fast for a high vehicle the inner wheels leave the road. Steering back brings them down again. `aside`: the push
## to the side in m/s2. It turns about the outer wheels: the push lifts, the weight holds down, less and less the farther it leans.
func _tip(delta: float, aside: float) -> void:
	if not HIGH.has(spec["model"]) or fall > 0.0:
		tip = 0.0
		tip_v = 0.0
		return
	if absf(slip) > 5.0 and under in ["grass", "sand", "mud", "gravel"]:  # Sliding sideways the tyres dig in.
		aside += slip * 0.9
	aside += sin(slope.y) * 9.8
	var side := signf(tip) if absf(tip) > 0.001 else (signf(tip_v) if absf(tip_v) > 0.05 else signf(aside))
	var b := balance()
	var arm := b.length()
	var leans_ := atan2(b.x, b.y) - absf(tip)  # From the wheels up to the weight, against upright.
	var lifts := (aside * side * cos(leans_) - 9.8 * sin(leans_)) / (1.35 * arm)
	if absf(tip) <= 0.001 and lifts <= 0.0 and tip_v * side <= 0.05:
		tip = 0.0
		tip_v = 0.0
		return
	tip_v += lifts * side * delta
	tip += tip_v * delta
	if tip * side <= 0.0:
		if absf(tip_v) > 0.25:  # The wheels come down again.
			sway.z -= minf(absf(tip_v) * 1.6, 1.6)
			landed.emit(4.0 + absf(tip_v) * 3.0)
		tip = 0.0
		tip_v = 0.0
	elif leans_ < 0.04 or absf(tip) > 1.0:  # The weight is past the wheels: nothing holds it any more.
		goes_over.emit(side)

## Where the model stands while it leans over by `by`: on its outer wheels, with nothing of it in the ground.
func tipped(by: float) -> Vector3:
	if absf(by) < 0.0005:
		return Vector3.ZERO
	var low := 0.0
	for p in Car.outline(spec["model"]):
		low = minf(low, p.rotated(by).y)
	return Vector3(signf(by) * -(1.0 - cos(by)) * balance().x, -low, 0)

## Somebody rams it: it is thrown the way of the blow, and turned when it was hit off its middle.
func shoved(way: Vector3, at: Vector3) -> void:
	speed += way.dot(basis.z)
	slip -= way.dot(basis.x)
	last_speed = speed
	var arm := at - global_position
	spin = clampf(spin + arm.cross(way).y * 0.16, -1.1, 1.1)
	jolt(signf(way.dot(basis.x)) * way.length() * 0.12)
	if HIGH.has(spec["model"]):  # A blow into the side lifts a high one.
		tip_v += way.dot(basis.x) * (-0.16 if spec["model"] in ["car", "sport"] else -0.09)

## Left standing it touches the ground, not a finger's breadth above it. Otherwise it would hop when somebody starts it.
func _stand_down() -> void:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.5, 0), global_position - Vector3(0, 0.3, 0), 1, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty() and hit["normal"].y > 0.99 and absf(slope.x) < 0.01 and absf(float(hit["position"].y) - global_position.y) < 0.12:
		global_position.y = float(hit["position"].y)

## Left standing: the springs come to rest.
func _settle() -> void:
	if fallen != 0.0 or over:  # It has fallen over.
		lean = Vector3.ZERO
		return
	lean = Vector3.ZERO
	sway = Vector3.ZERO
	pull = 0.0
	wheel = 0.0
	spin = 0.0
	hull.rotation = Vector3(slope.x, 0.0, leans if two_wheels() else slope.y)
	hull.position = Vector3.ZERO
	tip = 0.0
	tip_v = 0.0
	var wheels := hull.get_child(0).get_node_or_null("Wheels") if hull.get_child_count() > 0 else null
	if wheels:
		wheels.rest = Transform3D.IDENTITY
		wheels.asked = NAN
		wheels.stands = not driving

## Nobody holds it up any more: it tips over like a pole, slides on over the ground and stays on its side.
func topple(side: float, way: Vector3) -> void:
	if fallen != 0.0 or not two_wheels():
		return
	alone = false
	speed = 0.0
	slip = 0.0
	tip = 0.0
	tip_v = 0.0
	fallen = -1.0 if side < 0.0 else 1.0
	topples = 0.7 * fallen
	slides = (way * Vector3(1, 0, 1)).limit_length(9.0)

func _topple(delta: float) -> void:
	if trail:
		trail.emitting = false
	var a := hull.rotation.z
	if absf(a) >= LYING and slides == Vector3.ZERO and topples == 0.0:
		return
	if slides != Vector3.ZERO:
		var hit := move_and_collide(slides * delta)
		if hit:
			slides = slides.bounce(hit.get_normal()) * Vector3(0.2, 0, 0.2)
		rotation.y += fallen * slides.length() * delta * 0.25  # It turns a little on its lower peg.
		slides = slides.move_toward(Vector3.ZERO, delta * (3.0 if absf(a) < LYING else 6.5))  # Steel over asphalt.
	if topples != 0.0:
		topples += fallen * 12.0 * sin(clampf(a * fallen, 0.1, LYING)) * delta
		a += topples * delta
		if a * fallen >= LYING:
			a = LYING * fallen
			if absf(topples) > 1.2:
				landed.emit(clampf(absf(topples), 2.0, 5.0))
				lay_down.emit(global_position + global_basis.x * -fallen * 0.7, slides)
			topples = topples * -0.16 if absf(topples) > 1.2 else 0.0
	hull.position = Vector3.ZERO
	hull.rotation = Vector3(slope.x, 0.0, a)
	if absf(a) >= LYING and topples == 0.0 and slides == Vector3.ZERO:
		lay(hull.transform)
		_stand_down()

## Somebody takes it by the bar and sets it on its stand.
func lift_up(seconds := 1.0) -> void:
	if fallen == 0.0:
		return
	slides = Vector3.ZERO
	topples = 0.0
	var t := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_trans(Tween.TRANS_SINE)
	t.tween_property(hull, "rotation:z", leans, seconds)
	await t.finished
	stand()

## Upright at once.
func stand() -> void:
	fallen = 0.0
	topples = 0.0
	slides = Vector3.ZERO
	lean = Vector3.ZERO
	hull.position = Vector3.ZERO
	hull.rotation = Vector3(slope.x, 0.0, leans)
	lay(Transform3D.IDENTITY)

## Deep water below both ends, and nothing in between such as a bridge.
func _afloat() -> bool:
	if not water.is_valid():
		return false
	var w: Dictionary = water.call(global_position)
	if w.is_empty() or float(w["level"]) - float(w["bed"]) < 0.8 or global_position.y > float(w["level"]) + 0.9:
		return false
	surface = w["level"]
	var ahead := basis.z * float(spec["half"]) * 0.8
	for p: Vector3 in [global_position + ahead, global_position - ahead]:
		var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.2, 0), p - Vector3(0, 9.0, 0), 1, [get_rid()])
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty() and float(hit["position"].y) > surface - 0.7:
			return false
	return true

## It drifts and fills, the engine dies, the nose goes under, and then it lies on the bottom.
func _sink(delta: float) -> void:
	var w: Dictionary = water.call(global_position)
	if w.is_empty() or global_position.y > float(w["level"]) + 1.2:  # Somebody pulled it out.
		flood = 0.0
		hull.rotation = Vector3.ZERO
		hull.position = Vector3.ZERO
		return
	surface = w["level"]
	var bed := float(w["bed"]) + 0.05
	if flood >= 1.0 and global_position.y <= bed + 0.02:
		speed = 0.0
		hull.rotation.x = lerpf(hull.rotation.x, 0.06, minf(1.0, delta * 2.0))
		hull.rotation.z = lerpf(hull.rotation.z, 0.10, minf(1.0, delta * 2.0))
		return
	var was := flood
	flood = minf(1.0, flood + delta / (1.6 if open_air() else 5.0))
	if was < 0.35 and flood >= 0.35 and not state.is_empty():
		state["engine"] = minf(float(state["engine"]), 26.0)
	var pedal := (Input.get_action_strength("move_forward") - Input.get_action_strength("move_back")) if driving and flood < 0.35 else 0.0
	speed = move_toward(speed, pedal * 1.6, delta * (2.0 + absf(speed) * 1.6))
	slip = move_toward(slip, 0.0, delta * 3.0)
	var flow: Vector2 = w.get("flow", Vector2.ZERO)
	var flat := Basis(Vector3.UP, rotation.y)
	velocity = flat * Vector3(-slip, 0, speed) + Vector3(flow.x, 0, flow.y) * 2.0
	var y := global_position.y
	move_and_slide()
	global_position.y = y
	if flood < 1.0:
		# The water stands at the bonnet first and at the windows at the end.
		var rest := surface - 0.55 - flood * flood * 0.75 + sin(Time.get_ticks_msec() * 0.0021) * 0.05 * (1.0 - flood)
		fall = move_toward(fall, 0.0, delta * 9.0)
		global_position.y = maxf(bed, lerpf(y - fall * delta, rest, minf(1.0, delta * 3.2)))
	else:
		global_position.y = maxf(bed, y - 0.75 * delta)
	hull.rotation.x = lerpf(hull.rotation.x, 0.30 * flood if global_position.y > bed + 0.5 else 0.06, minf(1.0, delta * 1.5))
	hull.rotation.z = lerpf(hull.rotation.z, sin(Time.get_ticks_msec() * 0.0013) * 0.05, minf(1.0, delta * 1.5))
	last_speed = speed

## Each wheel by itself: up on the kerb, down in the hole, hanging while it is in the air.
func _hang(ys: Array, delta: float) -> void:
	var wheels := hull.get_child(-1).get_node_or_null("Wheels") if hull.get_child_count() > 0 else null
	if wheels == null or ys.size() != 4:
		return
	var z := float(spec["half"]) * 0.7
	var x := float(spec["wide"]) * 0.8
	for i in 4:
		var plane := global_position.y + (z if i % 2 == 0 else -z) * sin(-slope.x) + (x if i < 2 else -x) * sin(slope.y)
		var to := -0.08 if fall > 0.5 or absf(tip) > 0.02 and (i < 2) == (tip > 0.0) else clampf(float(ys[i]) - plane, -0.09, 0.055)
		wheels.drop[i] = lerpf(wheels.drop[i], to, minf(1.0, delta * 18.0))

## Follows the ground, so that hills can be driven.
func _ground(delta: float) -> void:
	var ahead := basis.z * float(spec["half"]) * 0.7
	var side := basis.x * float(spec["wide"]) * 0.8
	var space := get_world_3d().direct_space_state
	var ys := []
	# One wheel at each corner, or two in line.
	for p: Vector3 in ([ahead, -ahead] if two_wheels() else [ahead + side, -ahead + side, ahead - side, -ahead - side]).map(func(o: Vector3) -> Vector3: return global_position + o):
		var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.2, 0), p - Vector3(0, 2.5, 0), 1, [get_rid()])
		var hit := space.intersect_ray(q)
		ys.append(float(hit["position"].y) if not hit.is_empty() and hit["normal"].y > 0.5 else global_position.y)
	var corners := ys
	var across := 0.0
	if ys.size() == 4:
		across = atan2((ys[0] + ys[1] - ys[2] - ys[3]) / 2.0, float(spec["wide"]) * 1.6)
		ys = [(ys[0] + ys[2]) / 2.0, (ys[1] + ys[3]) / 2.0]
	# The kerb at the edge of the road, under wheels that slide sideways: they stop, the body does not.
	var kerb := came_over == "asphalt" and under != "asphalt"
	came_over = under
	if kerb and absf(slip) > 3.0 and HIGH.has(spec["model"]) and absf(tip) < 0.01:
		var b := balance()
		tip_v = signf(slip) * absf(slip) * 0.8 * b.y / (1.35 * b.length_squared())  # The speed sideways turns into a turn about those wheels.
		slip *= 0.5
		landed.emit(5.0)
	var y: float = (ys[0] + ys[1]) / 2.0
	_hang(corners, delta)
	if y < global_position.y - 0.3:
		fall += delta * 9.8
		global_position.y = maxf(global_position.y - fall * delta, y)
	else:
		if fall > 2.0:
			sway.z -= minf(fall * 0.3, 2.4)
			landed.emit(fall)
			if fall > 6.0:
				take(fall - 5.0, Vector3.ZERO)
		fall = 0.0
		var from := global_position.y
		global_position.y = lerpf(global_position.y, y, minf(1.0, delta * 14.0)) if absf(y) > 0.05 else move_toward(global_position.y, y, delta * 0.6)
		var step := global_position.y - from - speed * sin(-slope.x) * delta  # A kerb, not the hill: the wheels go up at once, the body follows on its springs.
		if absf(step) > 0.002 and not two_wheels():
			lean.z = clampf(lean.z - step * 0.6, -0.09, 0.07)
	var tilt := atan2(ys[0] - ys[1], float(spec["half"]) * 1.4)
	if absf(tilt) < 0.9:
		slope = slope.lerp(Vector2(-tilt, clampf(across, -0.5, 0.5)), minf(1.0, delta * 8.0))
		# The box that touches things lies along the hill as well. Upright it would dig into the slope and hold the vehicle up.
		var level := Basis.from_euler(Vector3(slope.x, 0.0, 0.0 if two_wheels() else slope.y))
		var flat_ := slope.length() <= 0.02
		if not flat_ or shape.transform.basis != Basis.IDENTITY:
			lay(Transform3D.IDENTITY if flat_ else Transform3D(level, Vector3.ZERO))
		speed -= sin(tilt) * delta * 4.0

## The body hangs on springs: it leans in curves, nods when braking and trembles on bad ground. The wheels stay where they are.
func _spring(delta: float, turn: float) -> void:
	if two_wheels():
		slope.y = lerpf(slope.y, clampf(turn * speed * -0.035, -0.5, 0.5), minf(1.0, delta * 6.0))
	var soft := float(SOFT.get(spec["model"], 1.0))
	var goal := Vector3(-pull * 0.0032, 0.0 if two_wheels() else turn * speed * 0.0082, 0.0) * soft
	var bumps: float = float(Ground.surface(under)["bumps"]) * clampf(absf(speed) / 9.0, 0.0, 1.2)
	sway += Vector3(randfn(0.0, 1.0) * 1.2, randfn(0.0, 1.0) * 1.6, randfn(0.0, 1.0) * 3.0) * bumps
	# In small steps, so that the springs stay calm when the picture stutters.
	for i in 2:
		sway += ((goal - lean) * 95.0 - sway * 11.0) * delta * 0.5
		lean += sway * delta * 0.5
	lean = lean.clamp(Vector3(-0.09, -0.14, -0.10), Vector3(0.09, 0.14, 0.08))
	hull.rotation = Vector3(slope.x + lean.x, 0.0, slope.y + lean.y + leans)
	hull.rotation.z += tip
	hull.position = tipped(tip) + Vector3(0, lean.z, 0)
	var wheels := hull.get_child(0).get_node_or_null("Wheels") if hull.get_child_count() > 0 else null
	if wheels:
		wheels.asked = wheel if driving else NAN
		wheels.stands = not driving and absf(speed) < 0.5
		wheels.rest = Transform3D.IDENTITY if two_wheels() or absf(tip) > 0.02 else hull.transform.affine_inverse() * Transform3D(Basis.from_euler(Vector3(slope.x, 0.0, slope.y)), Vector3.ZERO)

## Dust from a dry track, spray from a wet road.
func _leave_trail(g: float) -> void:
	var dust: String = Ground.surface(under)["dust"]
	var wants := absf(speed) > 4.0 and fall <= 0.0 and ((dust != "" and wet < 0.3) or wet > 0.3 or ((absf(slip) > 1.6 or (locks > 0.7 and absf(speed) > 7.0)) and g > 0.8))
	if trail == null:
		if not wants:
			return
		trail = Trail.new()
		add_child(trail)
		trail.position = Vector3(0, 0.12, -float(spec["half"]) * 0.7)
		trail.emission_box_extents = Vector3(float(spec["wide"]) * 0.8, 0.05, 0.15)
	trail.show_as("spray" if wet > 0.3 else ("dust" if dust != "" else "smoke"), Color(dust) if dust != "" else Color("d9dbdd"), wants, absf(speed))

## Always brakes for children. In the open city it does not brake for anybody else.
func _mind_people() -> void:
	braking = false
	var pressing := driving and (Input.is_action_pressed("move_forward") if speed >= 0.0 else Input.is_action_pressed("move_back"))
	var way := basis.z * (1.0 if speed >= 0.0 else -1.0)
	for o: Array in people.call():
		if (pressing or not state.is_empty()) and not o[2]:
			continue
		var to: Vector3 = o[0] - global_position
		var ahead: float = to.dot(way) - float(spec["half"]) - o[1]
		if absf(to.dot(basis.x)) < float(spec["wide"]) + 0.3 + o[1] and to.dot(way) > 0.0 and ahead < 0.9 + speed * speed / 18.0:
			braking = true
			speed = signf(speed) * minf(absf(speed), sqrt(maxf(ahead - 0.7, 0.0) * 18.0))

func _mind_lights() -> void:
	var here: Variant = Roads.junction_at(global_position)
	if here != null and here != junction and speed > 1.0:
		var from: Variant = Roads.came_from(here, basis.z)
		var j: Dictionary = traffic.junctions[here]
		if j["lit"] and from != null and traffic._light(j, from) == "red":
			ran_red.emit()
	junction = here
