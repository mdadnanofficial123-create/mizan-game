extends Node
## People talk with each other. Two who meet stop, turn to each other and take turns: the one who speaks moves the mouth and the
## hands, the other listens and nods. Who stands close can read along at the bottom. What they say stands in data/talk.json.

const Names := preload("res://scripts/names.gd")
const Look := preload("res://scripts/world/character_look.gd")
const HEARD := 7.0  # Metres.
const MOST := 3  # Conversations at once.
const HANDS := ["talk", "talk_open", "talk_count"]

var game: Node3D
var words: Dictionary = GameState.load_json("res://data/talk.json")
var chats: Array[Dictionary] = []
var alone: Array[Dictionary] = []  # Somebody who speaks to nobody in particular: {speaks, text}. See keepers.gd.
var said := {}  # Which conversations were heard lately, so that they do not come back at once.
var spoke := {}  # Who talked, and when.
var wait := 2.0
var clock := 0.0
var had := 0

func start() -> void:
	pass

static func sort_of(n: Node3D) -> String:
	var t := str(n.get_meta("type", "man"))
	if t in ["boy", "girl"]:
		return "child"
	if t in ["elder", "grandmother"]:
		return "elder"
	return t if t in ["worker", "student", "trader"] else ("woman" if n.get_meta("female", false) else "man")

func _free(n: Node3D) -> bool:
	return is_instance_valid(n) and n.visible and not n.busy and n.crossing == null and n.waiting == null and n.rest_pose == "" and n.has_meta("type") \
		and not n.has_meta("scene") and not n.has_meta("down") and not n in game.crowd.jamaah and clock - float(spoke.get(n, -999.0)) > 70.0

func _process(delta: float) -> void:
	clock += delta
	for i in range(chats.size() - 1, -1, -1):
		_go_on(chats[i], delta)
	_subtitle()
	wait -= delta
	if wait <= 0.0:
		wait = 1.2
		if chats.size() < MOST and GameState.explore and not game.busy:
			_find()

## The talk closest to you can be read along at the bottom, as "who: words".
func _subtitle() -> void:
	var best := {}
	var far := HEARD
	for c in chats + alone:
		if c.has("speaks") and is_instance_valid(c["speaks"]):
			var d: float = game.player.global_position.distance_to(c["speaks"].global_position)
			if d < far:
				far = d
				best = c
	if best.is_empty() or game.busy or game.rides.mode != "":
		game.hud.overhear("", "", 0.0)
		return
	game.hud.overhear(Names.short(best["speaks"]), best["text"], clampf((HEARD - far) / 2.0, 0.0, 1.0))

## Two who stand or walk close to each other, near enough to the player to be seen.
func _find() -> void:
	var eye: Vector3 = game.player.global_position
	var near: Array = game.crowd.strangers.filter(func(n: Node3D) -> bool: return _free(n) and n.global_position.distance_squared_to(eye) < 900.0)
	for i in near.size():
		for j in range(i + 1, near.size()):
			var a: Node3D = near[i]
			var b: Node3D = near[j]
			var far: float = a.global_position.distance_to(b.global_position)
			if far > 2.6 or far < 0.5 or absf(a.global_position.y - b.global_position.y) > 0.3:
				continue
			# Grown-ups stop for each other, and children for children. Men with men and women with women, unless both stand there anyway.
			var ka := sort_of(a)
			var kb := sort_of(b)
			if (ka == "child") != (kb == "child"):
				continue
			if a.get_meta("female", false) != b.get_meta("female", false) and ka != "child" and not (a.route.is_empty() and b.route.is_empty()):
				continue
			begin(a, b)
			return

func begin(a: Node3D, b: Node3D) -> void:
	var lines := _choose(a, b)
	if lines.is_empty():
		return
	for n: Node3D in [a, b]:
		n.busy = true
		n.set_meta("chatting", true)
		spoke[n] = clock
	had += 1
	chats.append({"a": a, "b": b, "lines": lines, "at": -1, "left": 0.7})
	for n: Node3D in [a, b]:
		n.play("listen")

func _choose(a: Node3D, b: Node3D) -> Array:
	var kinds := [sort_of(a), sort_of(b)]
	var list: Array = words["chats"].duplicate()
	if game.nature.rain > 0.3:
		list = words["rain"] + list
	elif PrayerClock.hour > 20.5 or PrayerClock.hour < 4.0:
		list = words["night"] + list
	var women: bool = a.get_meta("female", false) and b.get_meta("female", false)
	var men: bool = not a.get_meta("female", false) and not b.get_meta("female", false)
	list = list.filter(func(c: Dictionary) -> bool:
		if clock - float(said.get(c["lines"][0], -999.0)) < 240.0:
			return false
		match c["who"]:
			"child": return kinds[0] == "child"
			"elder": return "elder" in kinds
			"man": return men and kinds[0] != "child"
			"woman": return women and kinds[0] != "child"
		return kinds[0] != "child")
	if list.is_empty():
		return []
	var c: Dictionary = list.pick_random()
	said[c["lines"][0]] = clock
	return c["lines"]

func _go_on(c: Dictionary, delta: float) -> void:
	if not is_instance_valid(c["a"]) or not is_instance_valid(c["b"]):
		_end(c)
		return
	var a: Node3D = c["a"]
	var b: Node3D = c["b"]
	# A prayer, a fight, a fright or you: then the talk is over.
	if not a.busy or not b.busy or not a.visible or not b.visible or a.has_meta("down") or b.has_meta("down") or a in game.crowd.jamaah or b in game.crowd.jamaah \
			or a.global_position.distance_to(b.global_position) > 4.0:
		_end(c)
		return
	for two: Array in [[a, b], [b, a]]:
		var to: Vector3 = two[1].global_position - two[0].global_position
		two[0].rotation.y = lerp_angle(two[0].rotation.y, atan2(to.x, to.z), minf(1.0, delta * 5.0))
	c["left"] -= delta
	if c["left"] <= 0.0:
		c["at"] += 1
		if c["at"] >= c["lines"].size():
			_end(c)
			return
		var line: String = c["lines"][c["at"]]
		c["left"] = clampf(1.3 + line.length() * 0.055, 2.0, 5.5)
		var speaks: Node3D = a if c["at"] % 2 == 0 else b
		var hears: Node3D = b if speaks == a else a
		speaks.play(HANDS[(c["at"] + chats.find(c)) % HANDS.size()])
		hears.play("listen")
		c["speaks"] = speaks
		c["text"] = line

func _end(c: Dictionary) -> void:
	chats.erase(c)
	for id: String in ["a", "b"]:
		if not is_instance_valid(c[id]):
			continue
		var n: Node3D = c[id]
		n.remove_meta("chatting")
		if n in game.crowd.jamaah or n.has_meta("down") or n.has_meta("scene"):
			continue
		n.busy = false
		if n.anim.current_animation in HANDS + ["listen"]:
			n.play("idle")
			if n.route.is_empty():
				n.settle_down()

## Leaves what these two say to the player.
func stop_for(n: Node3D) -> void:
	for c in chats.duplicate():
		if n in [c["a"], c["b"]]:
			_end(c)

# --- With you ----------------------------------------------------------------

## You ask, they answer. Up to three questions, then both have somewhere to go.
func with_you(n: Node3D, first: String) -> void:
	var kind := sort_of(n)
	var topics: Dictionary = words["topics"]
	var left := topics.keys()
	var text := first
	var known: bool = GameState.trust(n.get_meta("key", "")) > 4.0
	if known and randf() < 0.5:
		text = str(words["known"].pick_random()) + " " + text
	for turn in 4:
		var asks: Array = left.map(func(id: String) -> String: return topics[id]["ask"]) if turn < 3 else []
		n.play(HANDS[turn % HANDS.size()])
		var i: int = await game.popup.ask(Names.head(n), "\"" + text + "\"", asks + ["Say goodbye"], asks.size())
		if not is_instance_valid(n) or i < 0 or i >= asks.size():
			return
		var id: String = left[i]
		left.remove_at(i)
		var says: Array = topics[id].get(kind, topics[id]["woman" if n.get_meta("female", false) else "man"])
		var key := "talk_" + id
		var at: int = n.get_meta(key, absi(hash(n.get_meta("key", n.name))) % says.size())
		n.set_meta(key, at + 1)
		text = says[at % says.size()]
		if id == "help" and game.actions.first_today("offer", n):
			GameState.deed("people", "offer_help", "Asked somebody what they need", 1.0, {})
