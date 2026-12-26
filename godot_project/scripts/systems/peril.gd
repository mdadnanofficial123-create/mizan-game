extends Node
## Water that swallows vehicles, air that runs out, and the end of a life in the open city.
## Fainting stays the rule for wounds. A great blow at once, a blast or drowning ends the life, unless the settings say no.

const Options := preload("res://scripts/options.gd")
const Loading := preload("res://scripts/ui/loading.gd")
const Style := preload("res://scripts/ui/style.gd")
const AIR := 14.0  # Seconds of breath below the surface.
const DEADLY := 70.0  # A single blow as hard as this can kill.
const WORDS := {"drowning": "The water closed over you, and nobody came in time.", "the blast": "The fire was quicker than any thought.",
	"a hard fall": "It was a very long way down.", "the crash": "Nothing in the car could stop a blow like that.", "a car": "The driver never saw you in time.",
	"the fall into the water": "From that height, water is as hard as stone."}

var game: Node3D
var air := AIR
var told := {}  # What was already said about this vehicle.
var tint: ColorRect
var bubble := 0.0
var calm := 0.0
var dead := false

func start() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	tint = ColorRect.new()
	tint.color = Color(0.05, 0.27, 0.32, 0.0)
	tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(tint)

func _physics_process(delta: float) -> void:
	if not GameState.explore or dead:
		return
	var p: CharacterBody3D = game.player
	var c: CharacterBody3D = game.rides.car
	var under := false
	if game.rides.mode == "bike" and p.swimming:
		game.rides.leave_bike()
		game.rides.bike.global_position.y = float(game.world.water_at(p.global_position).get("bed", 0.0)) + 0.1
		game.hud.show_toast("The bicycle goes to the bottom without you. It will be back at the door in the morning.", 5.0)
	if game.rides.mode == "drive" and c.flood > 0.0:
		if c.open_air():
			if c.flood > 0.22:
				_into_water(c)
		else:
			under = c.global_position.y + 1.25 < c.surface
			if not told.has(c):
				told[c] = 0
				game.city.body.shake(0.5)
				game.hud.show_toast("Water! It comes in through the doors. Press E and get out!", 5.0)
			elif under and told[c] == 0:
				told[c] = 1
				game.hud.show_toast("The car is under water. E opens the door. Swim up!", 5.0)
	elif told.size() > 0 and game.rides.mode != "drive":
		told.clear()
	if under and not game.city.body.fainting:
		air = maxf(0.0, air - delta)
		# The view goes down with the car.
		p.spring_arm.spring_length = lerpf(p.spring_arm.spring_length, 3.4, minf(1.0, delta * 8.0))
		if game.rides.mouse_rest <= 0.0:
			p.pitch = lerpf(p.pitch, 0.02, minf(1.0, delta * 1.5))
		game.hud.meter("Air", air / AIR)
		bubble -= delta
		if bubble <= 0.0:
			bubble = 0.9
			var puff: CPUParticles3D = game.city.wreck._puff(c.global_position + Vector3(0, 1.2, 0), Color(0.85, 0.96, 1.0, 0.7), 9, 1.6, 1.2, 0.10)
			puff.spread = 25.0
		if air <= 0.0:
			game.city.body.hurt(delta * 22.0, "drowning")
	else:
		air = minf(AIR, air + delta * 5.0)
	_keep(delta)

func _process(_delta: float) -> void:
	if not GameState.explore:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var at := cam.global_position
	var w: Dictionary = game.world.water_at(at) if at.y < 0.0 else {}
	var deep := float(w["level"]) - at.y if not w.is_empty() else 0.0
	tint.color.a = clampf(0.32 + deep * 0.16, 0.0, 0.62) if deep > 0.0 else 0.0

## Whoever sits in the open slides off into the water. The machine sinks alone.
func _into_water(c: CharacterBody3D) -> void:
	var p: CharacterBody3D = game.player
	var side: Vector3 = c.global_position + c.basis.x * 1.4
	game.rides.release(Vector3(side.x, c.surface - 0.7 * p.tall, side.z))
	game.sound.play("splash")
	game.hud.show_toast("The %s sinks under you. A tow truck may still get it out." % str(c.spec.get("name", "motorbike")).to_lower(), 5.0)

## Now and then, in a quiet moment, the day is written down.
func _keep(delta: float) -> void:
	calm += delta
	if calm < 180.0:
		return
	var p: CharacterBody3D = game.player
	if game.busy or p.frozen or p.down or p.swimming or p.indoors or not p.is_on_floor() or game.rides.mode != "" or game.city.body.health < 40.0 or GameState.city.has("wanted") or game.city.grapple.held != null:
		return
	calm = 0.0
	game.city.save()

# --- The end -----------------------------------------------------------------

## Whether this blow ends the life.
func deadly(amount: float, why: String) -> bool:
	return Options.on("mortal") and (amount >= DEADLY or why == "drowning")

func die(why: String) -> void:
	if dead:
		return
	dead = true
	var p: CharacterBody3D = game.player
	p.velocity = Vector3.ZERO
	game.sound.play("thud")
	await get_tree().create_timer(1.1).timeout
	if not is_inside_tree():
		return
	await game.hud.fade_to(1.0, 1.4)
	if game.sheet.visible:
		game.sheet.choose(-1)
	if game.rides.mode == "drive":
		game.rides.release(p.global_position)
	elif game.rides.mode in ["pilot", "chute"]:
		game.city.pilot.let_go()
	p.model.visible = false
	p.set_frozen(true)
	var saved := GameState.has_city()
	var ways := ["Go on from the last saved moment" if saved else "Begin again", "Main menu"]
	var i: int = await game.popup.ask("You have died", "%s\n\nTo Allah we belong, and to Him we return. Your account is closed with what is in it." % WORDS.get(why, "Your body could bear no more."), ways)
	if i == 0:
		if not saved or not GameState.load_game(true):
			GameState.start_exploring(GameState.profile.get("gender", "boy"), GameState.body)
		Loading.go(get_tree(), "res://scenes/courtyard.tscn")
	else:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		Loading.go(get_tree(), "res://scenes/main_menu.tscn")
