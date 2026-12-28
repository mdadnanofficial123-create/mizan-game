extends Node
## Opening hours, for every room of the city that has a front door (world/shop_door.gd). It says which hour it is for each shop, brings
## the keeper to the last guest, dims the light, and moves the doors of those who are near. The hours stand in world.venues, nowhere else.

const Door := preload("res://scripts/world/shop_door.gd")
const NEAR := 24.0  # Metres in which leaves move. Farther off nobody sees one swing.
const SEEN := 90.0  # In which the shutter is seen going down.
const SOON := 0.25  # Hours before closing at which the keeper says so.
const PATIENCE := 0.2  # Hours a guest may still take after closing before it is held against them.
const DARK := 0.22  # The one lamp that stays on.
const SAYS := ["We close in a few minutes, my friend. Take your time, but not too much of it.", "I am about to close. Can I help you find something?", "The last minutes for today. Is there anything you still need?"]
const ASKS := ["I have to lock up now. Please, after you.", "It is late, and my family is waiting. Come again tomorrow, in sha' Allah."]

var game: Node3D
var doors: Dictionary:
	get: return game.world.shop_doors
var near: Array[Node3D] = []
var seen: Array[Node3D] = []
var tick := 0
var hour := -1.0
var said := {}  # Shop: the day on which its guest was told.
var late := {}  # Shop: the hour at which a guest was asked to go.

func _ready() -> void:
	(func() -> void:
		for id: String in doors:
			var d: Door = doors[id]
			d.used.connect(func(_s: Area3D) -> void: _hand(d))
			d.moved.connect(func(opens: bool) -> void: game.sound.play("door_open" if opens else "door_close", d.global_position + Vector3(0, 1, 0), -5.0, 1.12))
			d.rolled.connect(func(down: bool) -> void: _roll_sound(d, down))
		_look(true)).call_deferred()

func _roll_sound(d: Door, down: bool) -> void:
	for i in 5:
		if is_instance_valid(d):
			game.sound.play("slide", d.global_position + Vector3(0, 1.5, 0), -6.0, 0.72 + 0.04 * (i if down else 5 - i))
		await get_tree().create_timer(0.5).timeout

func keeper(id: String) -> Node3D:
	for n: Node3D in game.crowd.strangers:
		if n.get_meta("key") == "at_" + id:
			return n
	return null

## Something to do in there keeps the door open: a mission, a mark on the map, somebody with a story.
func _needed(d: Door) -> bool:
	for at: Vector3 in game.marks.values():
		if d.inside(at):
			return true
	for id: String in game.missions.active_places():
		if game.world.places.has(id) and d.inside(game.world.places[id]["pos"]):
			return true
	return game.crowd.around(d.global_position).any(func(n: Node3D) -> bool: return n.has_meta("scene") and d.inside(n.global_position))

func _open_now(d: Door) -> bool:
	return PrayerClock.hour >= float(d.hours[0]) and PrayerClock.hour < float(d.hours[1])

## What state the shop is in at this hour. `here`: the player is in it.
func _state(d: Door, here: bool) -> int:
	if d.never or not GameState.explore:
		return Door.OPEN
	if _open_now(d):
		return Door.CLOSING if PrayerClock.hour > float(d.hours[1]) - SOON and float(d.hours[1]) < 24.0 else Door.OPEN
	if d.state == Door.FORCED:
		return Door.FORCED
	if _needed(d) or (here and d.state in [Door.OPEN, Door.CLOSING] and hour >= 0.0):  # The guest first. Then the door is locked.
		return Door.CLOSING
	return Door.CLOSED

func _look(all := false) -> void:
	var p: Vector3 = game.player.global_position
	var jump := hour < 0.0 or absf(PrayerClock.hour - hour) > 0.25
	near.clear()
	seen.clear()
	for id: String in doors:
		var d: Door = doors[id]
		var far := d.global_position.distance_to(p)
		if far > 150.0 and not all and not jump:
			continue
		var here := d.inside(p)
		var was := d.state
		d.state = _state(d, here)
		d.away = far < 60.0 and _prays(id)
		d.turn_board()
		var share := 1.0 if d.state == Door.OPEN else (0.62 if d.state == Door.CLOSING else DARK)
		if d.never and not _open_now(d):
			share = 0.62
		d.shine(share, game.light_node.lit_shown)
		if far < NEAR:
			near.append(d)
		if far < SEEN and not jump:
			seen.append(d)
		elif d.side == 0.0 or far >= NEAR:
			d.at_once()
		var who := keeper(id) if far < 60.0 else null
		if who:
			if here and d.state == Door.CLOSING and not _open_now(d):
				who.set_meta("stays", true)
			elif who.has_meta("stays"):
				who.remove_meta("stays")
		if here and d.state == Door.CLOSING and GameState.explore and not game.busy:
			_speak(d, id, who)
		elif d.state != Door.CLOSING:
			late.erase(id)
		if was != d.state and d.state == Door.OPEN:
			said.erase(id)
	hour = PrayerClock.hour

func _prays(id: String) -> bool:
	return game.crowd.jamaah.any(func(n: Node3D) -> bool: return is_instance_valid(n) and n.get_meta("key") == "at_" + id)

func _speak(d: Door, id: String, who: Node3D) -> void:
	if who == null or not who.visible or who.has_meta("down") or who.has_meta("dead"):
		return
	if _open_now(d):
		if said.get(id, -1) != GameState.day:
			said[id] = GameState.day
			game.hud.show_toast("\"%s\"" % SAYS[absi(hash(id + str(GameState.day))) % SAYS.size()], 5.0)
		return
	if not late.has(id):
		late[id] = PrayerClock.hour
		who.play("wave" if who.anim.has_animation("wave") else "talk")
		game.hud.show_toast("\"%s\"" % ASKS[absi(hash(id + str(GameState.day))) % ASKS.size()], 5.0)
	elif float(late[id]) >= 0.0 and fposmod(PrayerClock.hour - float(late[id]), 24.0) > PATIENCE:
		late[id] = -1.0
		GameState.change_trust("shop_" + id, -4.0)
		game.hud.show_toast("\"Please. I asked you kindly.\"", 4.0)

## At a locked door: the handle does not give, or a hand goes in through the broken glass.
func _hand(d: Door) -> void:
	if not d.gap():
		game.sound.play("latch", d.global_position + Vector3(0, 1, 0), -4.0, 0.8)
		return
	d.state = Door.FORCED
	game.sound.play("latch", d.global_position + Vector3(0, 1, 0), 0.0, 1.1)
	game.city.law.offence("break_in", true)
	GameState.deed("people", "broke_in_shop", "Broke into a shop at night", -9.0, {"choice": "broke_in_shop", "who": ["shop_" + d.shop]})
	GameState.change_trust("shop_" + d.shop, -40.0)

func _physics_process(delta: float) -> void:
	tick += 1
	if tick % 15 == 0:
		_look()
	for d: Door in seen:
		if not d in near:
			d.attend([], delta)
	for d: Door in near:
		var people := [[game.player.global_position, game.player.velocity]]
		for n: Node3D in game.crowd.around(d.global_position):
			if n.visible and not n.has_meta("down"):
				people.append([n.global_position, n.global_basis.z * n.speed])
		d.attend(people, delta)
