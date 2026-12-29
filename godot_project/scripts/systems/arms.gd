extends Node
## Everyday things that can be held and swung: a walking stick, an umbrella, a pan, a pipe. They hurt more than a
## hand, wear out or break, and everybody can see that you carry one.

const Kit := preload("res://scripts/world/kit.gd")
const Things := preload("res://scripts/world/things.gd")
const Controls := preload("res://scripts/controls.gd")
const Look := preload("res://scripts/world/character_look.gd")
## Harm, extra reach, how readily it draws blood, and the chance that it breaks with each blow.
const KINDS := {
	"stick": [10.0, 0.45, 0.35, 0.04], "umbrella": [6.0, 0.40, 0.15, 0.10], "bat": [15.0, 0.42, 0.45, 0.01], "pan": [12.0, 0.18, 0.35, 0.0], "pipe": [17.0, 0.38, 0.65, 0.0],
	"bottle": [14.0, 0.14, 0.9, 1.0], "spade": [16.0, 0.55, 0.5, 0.02], "plank": [11.0, 0.45, 0.3, 0.16], "torch": [7.0, 0.10, 0.3, 0.03], "rod": [5.0, 0.6, 0.2, 0.2]}
const LOOSE := [["pipe", Vector3(76, 0, -60)], ["plank", Vector3(70.5, 0, -57)], ["bottle", Vector3(-12, 0, 47)], ["bottle", Vector3(50.6, 0, 9)], ["stick", Vector3(-60, 0, 168)], ["pipe", Vector3(150, 0, 60)], ["bat", Vector3(-8, 0, 62)], ["bottle", Vector3(133, 0, 84)]]

## What can be in two states in the hand: [what the key does when it is off, when it is on].
const STATES := {"umbrella": ["opens it", "closes it"], "torch": ["switches it on", "switches it off"]}

var game: Node3D
var chosen := {}  # The state one chose for the thing in the hand: true is open or on. Without a choice the weather decides about the umbrella.
var hand := ""
var by_rain := false  # The umbrella came into the hand by itself, because it rains, and goes by itself too.
var folded := false  # Put away in the rain, by choice.
var shut := 0.0  # For so long it stays shut, because one strikes with it.
var last := ""
var shown: Node3D
var body: Node3D  # The model it is fixed to.

func start() -> void:
	for id: String in KINDS:
		if not game.city.uses.has(id):
			game.city.uses[id] = ["Hold it in your hand", take_up.bind(id)]
	for l: Array in LOOSE:
		_lay(l[0], l[1])
	hand = str(GameState.city.get("in_hand", ""))  # As one left the city.
	if not game.city.bag.has(hand):
		hand = ""

## Something that lies about until it is picked up. It is there again the next day.
func _lay(id: String, at: Vector3) -> void:
	var n := Node3D.new()
	game.world.add_child(n)
	var t := thing(id)
	t.rotation.z = PI / 2.0
	t.position.y = 0.05
	n.add_child(t)
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 1.5, 0), at - Vector3(0, 2, 0), 1)
	var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(q)
	n.position = hit["position"] if hit else at
	n.rotation.y = hash(id + str(at)) % 7
	var key := "loose_%d_%d" % [int(at.x), int(at.z)]
	var gone := func() -> bool: return int(GameState.city.get("taken", {}).get(key, -9)) == GameState.day
	n.visible = not gone.call()
	game.place(key, n.position, 1.1, func() -> String:
		n.visible = not gone.call()
		if n.visible and game.rides.mode == "" and not game.city.lift.hand_free():
			return words()
		return "Pick up the %s" % game.city.bag.name_of(id).to_lower() if n.visible and game.rides.mode == "" else "", func() -> void:
		if not game.city.lift.hand_free():
			game.hud.show_toast(words(), 3.0)
			return
		GameState.city.get_or_add("taken", {})[key] = GameState.day
		n.visible = false
		game.player.act("pick_up")
		game.city.bag.add(id)
		await game.actions.wait(0.6)
		take_up(id))

## [harm, reach, blood, breaks], or nothing when the hands are empty.
func now() -> Array:
	return KINDS[hand] if hand != "" and game.city.bag.has(hand) else []

## For a blow. An open umbrella is shut first, and an old man who leans on his stick lifts it.
func ready() -> Array:
	if hand == "" and game.city.stick.out():
		hand = "stick"
	if hand == "umbrella":
		shut = 1.6
		game.player.shelter(false, true)
		_show()
	return now()

## Whether the umbrella is to be open: by choice, or else by the rain.
func may_open() -> bool:
	if shut > 0.0 or not hand in ["", "umbrella"]:
		return false
	if hand == "umbrella" and chosen.has("umbrella"):
		return chosen["umbrella"]
	return game.weather.raining() and not folded

func is_on() -> bool:
	return game.player.holds_brolly() if hand == "umbrella" else bool(chosen.get(hand, false))

## Opens, closes or switches what is in the hand.
func handle() -> void:
	if not STATES.has(hand):
		return
	if hand == "umbrella" and game.player.indoors and not is_on():
		game.hud.show_toast("Not in here. An umbrella opens outside.", 2.5)
		return
	chosen[hand] = not is_on()
	by_rain = false
	shut = 0.0
	game.sound.play("cloth" if hand == "umbrella" else "click", game.player.global_position)
	_show()
	game.hud.comment(keys(), 3.0)

func keys() -> String:
	var more := "" if not STATES.has(hand) else "%s %s. " % [Controls.named("handle"), STATES[hand][1 if bool(chosen.get(hand, is_on())) else 0]]
	return more + "Left mouse strikes, %s throws, %s puts it into the bag." % [Controls.named("throw"), Controls.named("weapon")]

## Why nothing else can be picked up.
func words() -> String:
	if hand == "":
		return "Your hands are full. Put down what you carry first"
	return "Your hand is full: %s throws the %s, %s puts it into the bag" % [Controls.named("throw"), game.city.bag.name_of(hand).to_lower(), Controls.named("weapon")]

func throw() -> void:
	var p: CharacterBody3D = game.player
	var what := hand
	if game.actions.is_child(p) and what in ["bottle", "pipe"]:
		put_away()
		return
	shut = 1.6  # An open umbrella is shut first.
	p.shelter(false, true)
	_show()
	var ahead: Vector3 = p.model.global_basis.z.normalized()
	p.act("throw_far")
	await game.actions.wait(0.36)
	if hand != what or not is_instance_valid(shown):
		return
	var at: Transform3D = (shown if what == "umbrella" else shown.get_child(0)).global_transform.orthonormalized()
	game.city.bag.take(what)
	_empty()
	var b: RigidBody3D = game.city.belongings.thrown(what, at)
	b.add_collision_exception_with(p)
	var fast := clampf(10.0 / sqrt(maxf(b.mass, 0.6)), 4.0, 11.0) * (0.75 if game.actions.is_child(p) else 1.0)
	b.linear_velocity = ahead * fast + Vector3(0, 2.4, 0) + Vector3(p.velocity.x, 0, p.velocity.z) * 0.6
	b.angular_velocity = p.model.global_basis.x.normalized() * 7.0  # End over end.
	game.city.body.spend(0.04)
	game.sound.play("cloth", p.global_position)
	game.city.lift.flying = {"body": b, "left": 2.5}
	get_tree().create_timer(0.8, false).timeout.connect(func() -> void:
		if is_instance_valid(b):
			b.remove_collision_exception_with(p))

func take_up(id: String) -> void:
	if game.player.carrying:
		game.hud.show_toast(words(), 3.0)
		return
	if hand == id:
		put_away()
		return
	put_away()
	hand = id
	folded = false
	by_rain = false
	last = id
	game.sound.play("cloth", null, -4.0)
	game.hud.comment("%s in your hand. %s" % [game.city.bag.name_of(id), keys()], 4.0)

func put_away() -> void:
	if hand == "umbrella":
		folded = true
		game.player.shelter(false)
	_empty()

func _empty() -> void:
	hand = ""
	chosen.clear()
	by_rain = false
	_let(shown)
	shown = null

## The umbrella is shut first and then goes into the bag, everything else is gone at once.
func _let(what: Variant) -> void:
	if not is_instance_valid(what):
		return
	if what == game.player.brolly:
		what.leave()
	else:
		what.queue_free()

func _process(delta: float) -> void:
	if not GameState.explore:
		return
	shut = maxf(shut - delta, 0.0)
	if folded and (not game.weather.raining() or game.player.carrying):
		folded = false
	# The open umbrella is a thing in the hand like any other.
	if hand == "" and game.player.holds_brolly():
		hand = "umbrella"
		by_rain = true
	elif by_rain and shut <= 0.0 and not game.player.holds_brolly():
		_empty()
	_show()

func _show() -> void:
	if hand != "" and not game.city.bag.has(hand):
		put_away()
	if str(GameState.city.get("in_hand", "")) != hand and not by_rain:
		GameState.city["in_hand"] = hand
	var p: CharacterBody3D = game.player
	if hand != "" and (shown == null or not is_instance_valid(shown) or body != p.model):
		_let(shown)
		body = p.model
		shown = p.take_brolly() if hand == "umbrella" else hold(p.model, hand)
		if hand == "umbrella":
			shown.leaving = false
		if hand == "torch":
			var beam := SpotLight3D.new()
			beam.name = "Beam"
			beam.position.y = 0.2
			beam.spot_range = 22.0
			beam.spot_angle = 26.0
			beam.light_energy = 5.0
			beam.light_color = Color("fff0d2")
			shown.get_child(0).add_child(beam)
	var free: bool = game.rides.mode == "" and not p.carrying and not p.swimming and p.ladder.is_empty() and p.seat.is_empty() and not game.salah.active and not game.city.grapple.active()
	var rain: Node3D = p.brolly if is_instance_valid(p.brolly) else null
	if rain and rain.visible and not free:  # Also one that is just being shut.
		rain.visible = false
	if shown and is_instance_valid(shown):
		if shown == rain:
			rain.visible = free and (rain.want or rain.go > 0.0 or game.city.phone.held == null)
			rain.strikes = shut > 0.0 or p.stance != ""
			rain.set_process(true)
		else:
			shown.visible = free and game.city.phone.held == null and not (rain and rain.visible)
		if hand == "torch":
			var beam: SpotLight3D = shown.get_child(0).get_node("Beam")
			beam.visible = is_on()
			beam.global_basis = Basis.looking_at((p.model.global_basis.z.normalized() + Vector3(0, -0.22, 0)).normalized())  # The wrist holds it ahead, however the arm swings.

## Puts a thing into the right hand of any body. The shaft follows the thumb.
func hold(model: Node3D, id: String) -> Node3D:
	var sk := Look.skeleton_of(model)
	var wrist := sk.get_bone_global_rest(sk.find_bone("hand.R"))
	var tip := sk.get_bone_global_rest(sk.find_bone("fingers1.R")).origin
	var h := Look.attach(model, "hand.R", wrist.origin.lerp(tip, 0.85) + Vector3(0.030, 0, 0.0))
	var t := thing(id)
	t.rotation.x = PI / 2.0 + 0.45
	h.add_child(t)
	return h

## The handle is at the origin, and the thing points up.
static func thing(id: String) -> Node3D:
	var n := Node3D.new()
	if Things.has(id):
		n.add_child(Things.whole(id, Color("2f4a5f") if id == "umbrella" else Color.WHITE))
	return n

## After a blow that landed. A bottle breaks at once.
func used(at: Vector3) -> void:
	var k := now()
	if k.is_empty() or randf() > float(k[3]):
		return
	var what := hand
	game.city.bag.take(what)
	put_away()
	if what == "bottle":
		game.city.wreck._glass(at, 5.0)
	game.sound.play("thud", at, 2.0, 1.4)
	game.hud.comment("The %s breaks." % game.city.bag.name_of(what).to_lower(), 2.5)

func _unhandled_input(event: InputEvent) -> void:
	if not GameState.explore or event.is_echo() or game.busy or game.player.frozen:
		return
	if event.is_action_pressed("handle") and STATES.has(hand):
		get_viewport().set_input_as_handled()
		handle()
		return
	if event.is_action_pressed("throw") and hand != "" and game.fight._ready_to_act() and not game.city.grapple.active():
		get_viewport().set_input_as_handled()
		throw()
		return
	if not event.is_action_pressed("weapon"):
		return
	get_viewport().set_input_as_handled()
	if hand != "":
		put_away()
		return
	# What was in the hand last, or else the strongest thing in the bag.
	var best := last if game.city.bag.has(last) else ""
	if best != "":
		take_up(best)
		return
	for id: String in KINDS:
		if game.city.bag.has(id) and (best == "" or float(KINDS[id][0]) > float(KINDS[best][0])):
			best = id
	if best == "":
		game.hud.show_toast("There is nothing in your bag that you could use to defend yourself.")
	else:
		take_up(best)
