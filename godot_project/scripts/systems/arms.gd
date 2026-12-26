extends Node
## Everyday things that can be held and swung: a walking stick, an umbrella, a pan, a pipe. They hurt more than a
## hand, wear out or break, and everybody can see that you carry one.

const Kit := preload("res://scripts/world/kit.gd")
const Look := preload("res://scripts/world/character_look.gd")
## Harm, extra reach, how readily it draws blood, and the chance that it breaks with each blow.
const KINDS := {
	"stick": [10.0, 0.45, 0.35, 0.04], "umbrella": [6.0, 0.40, 0.15, 0.10], "bat": [15.0, 0.42, 0.45, 0.01], "pan": [12.0, 0.18, 0.35, 0.0], "pipe": [17.0, 0.38, 0.65, 0.0],
	"bottle": [14.0, 0.14, 0.9, 1.0], "spade": [16.0, 0.55, 0.5, 0.02], "plank": [11.0, 0.45, 0.3, 0.16], "torch": [7.0, 0.10, 0.3, 0.03], "rod": [5.0, 0.6, 0.2, 0.2]}
const LOOSE := [["pipe", Vector3(76, 0, -60)], ["plank", Vector3(70.5, 0, -57)], ["bottle", Vector3(-12, 0, 47)], ["bottle", Vector3(50.6, 0, 9)], ["stick", Vector3(-60, 0, 168)], ["pipe", Vector3(150, 0, 60)], ["bat", Vector3(-8, 0, 62)], ["bottle", Vector3(133, 0, 84)]]

var game: Node3D
var hand := ""
var shown: Node3D
var body: Node3D  # The model it is fixed to.

func start() -> void:
	for id: String in KINDS:
		if not game.city.uses.has(id):
			game.city.uses[id] = ["Hold it in your hand", take_up.bind(id)]
	for l: Array in LOOSE:
		_lay(l[0], l[1])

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
		return "Pick up the %s" % game.city.bag.name_of(id).to_lower() if n.visible and game.rides.mode == "" else "", func() -> void:
		GameState.city.get_or_add("taken", {})[key] = GameState.day
		n.visible = false
		game.player.act("pick_up")
		game.city.bag.add(id)
		await game.actions.wait(0.6)
		take_up(id))

## [harm, reach, blood, breaks], or nothing when the hands are empty.
func now() -> Array:
	return KINDS[hand] if hand != "" and game.city.bag.has(hand) else []

func take_up(id: String) -> void:
	if hand == id:
		put_away()
		return
	put_away()
	hand = id
	game.sound.play("cloth", null, -4.0)
	game.hud.show_toast("%s in your hand. Left mouse swings it, B puts it away." % game.city.bag.name_of(id), 4.0)

func put_away() -> void:
	hand = ""
	if shown and is_instance_valid(shown):
		shown.queue_free()
	shown = null

func _process(_delta: float) -> void:
	if not GameState.explore:
		return
	if hand != "" and not game.city.bag.has(hand):
		put_away()
	var p: CharacterBody3D = game.player
	if hand != "" and (shown == null or not is_instance_valid(shown) or body != p.model):
		if shown and is_instance_valid(shown):
			shown.queue_free()
		body = p.model
		shown = hold(p.model, hand)
	if shown and is_instance_valid(shown):
		shown.visible = game.rides.mode == "" and not p.holds_brolly() and not p.swimming and p.ladder.is_empty() and p.seat.is_empty() and not game.salah.active and not game.city.grapple.active()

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
	var wood := Kit.mat(Color("8a5f38"), 0.6)
	var steel := Kit.mat(Color("8d9499"), 0.35)
	var dark := Kit.mat(Color("2a2c30"), 0.5)
	match id:
		"stick":
			Kit.limb(n, Vector3(0, -0.10, 0), Vector3(0, 0.74, 0), 0.015, 0.011, wood, 8)
			Kit.limb(n, Vector3(0, -0.10, -0.06), Vector3(0, -0.10, 0.03), 0.016, 0.016, wood, 8)
		"umbrella":
			Kit.limb(n, Vector3(0, -0.08, 0), Vector3(0, 0.16, 0), 0.013, 0.013, dark, 8)
			Kit.put(n, Kit.lathe([Vector2(0, 0.14), Vector2(0.036, 0.18), Vector2(0.028, 0.45), Vector2(0.008, 0.68), Vector2(0, 0.76)], 10), Kit.mat(Color("2f4a5f"), 0.8))
		"bat":
			Kit.put(n, Kit.lathe([Vector2(0, -0.09), Vector2(0.022, -0.09), Vector2(0.016, -0.05), Vector2(0.016, 0.20), Vector2(0.034, 0.48), Vector2(0.034, 0.68), Vector2(0, 0.72)], 12), wood)
		"pan":
			Kit.limb(n, Vector3(0, -0.06, 0), Vector3(0, 0.16, 0), 0.013, 0.013, dark, 8)
			var pan := Kit.put(n, Kit.lathe([Vector2(0, 0), Vector2(0.11, 0), Vector2(0.13, 0.04), Vector2(0.12, 0.04), Vector2(0.105, 0.01), Vector2(0, 0.01)], 18), dark, Vector3(0, 0.28, 0))
			pan.rotation.x = PI / 2.0
		"pipe":
			Kit.limb(n, Vector3(0, -0.10, 0), Vector3(0, 0.62, 0), 0.017, 0.017, steel, 8)
			Kit.limb(n, Vector3(0, 0.56, 0), Vector3(0, 0.64, 0), 0.026, 0.026, steel, 8)
		"bottle":
			Kit.put(n, Kit.lathe([Vector2(0, -0.06), Vector2(0.013, -0.06), Vector2(0.014, 0.03), Vector2(0.036, 0.08), Vector2(0.036, 0.23), Vector2(0, 0.24)], 12), Kit.mat(Color("3f7a4c"), 0.1))
		"spade":
			Kit.limb(n, Vector3(0, -0.22, 0), Vector3(0, 0.62, 0), 0.016, 0.016, wood, 8)
			Kit.box(n, Vector3(0.17, 0.25, 0.012), Vector3(0, 0.74, 0), steel)
		"plank":
			Kit.box(n, Vector3(0.09, 0.86, 0.022), Vector3(0, 0.33, 0), Kit.mat(Color("b98d5c"), 0.8))
		"torch":
			Kit.limb(n, Vector3(0, -0.06, 0), Vector3(0, 0.12, 0), 0.017, 0.017, dark, 10)
			Kit.limb(n, Vector3(0, 0.12, 0), Vector3(0, 0.18, 0), 0.027, 0.030, dark, 10)
		"rod":
			Kit.limb(n, Vector3(0, -0.15, 0), Vector3(0, 0.12, 0), 0.014, 0.012, Kit.mat(Color("b08a5a"), 0.8), 8)
			Kit.limb(n, Vector3(0, 0.12, 0), Vector3(0, 1.5, 0), 0.008, 0.003, dark, 6)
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
	game.hud.show_toast("The %s breaks." % game.city.bag.name_of(what).to_lower(), 2.5)

func _unhandled_input(event: InputEvent) -> void:
	if not GameState.explore or not event is InputEventKey or not event.pressed or event.echo or event.keycode != KEY_B or game.busy or game.player.frozen:
		return
	get_viewport().set_input_as_handled()
	if hand != "":
		put_away()
		return
	# The first useful thing in the bag.
	var best := ""
	for id: String in KINDS:
		if game.city.bag.has(id) and (best == "" or float(KINDS[id][0]) > float(KINDS[best][0])):
			best = id
	if best == "":
		game.hud.show_toast("There is nothing in your bag that you could use to defend yourself.")
	else:
		take_up(best)
