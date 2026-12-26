extends Node3D
## Runs childhood in the home quarter: builds the world, places the family, and connects
## places to missions, wudu, salah, rest and sleep. One day in play is one year of age.

const World := preload("res://scripts/world/city_world.gd")
const DayLight := preload("res://scripts/world/day_light.gd")
const Npc := preload("res://scripts/npc.gd")
const Wudu := preload("res://scripts/wudu.gd")
const Errands := preload("res://scripts/errands.gd")
const Cat := preload("res://scripts/world/cat.gd")
const Football := preload("res://scripts/world/football.gd")
const Rides := preload("res://scripts/rides.gd")
const Clothes := preload("res://scripts/clothes.gd")
const Crowd := preload("res://scripts/world/crowd.gd")
const Interactable := preload("res://scripts/interactable.gd")
const Seats := preload("res://scripts/seats.gd")
const Actions := preload("res://scripts/actions.gd")
const Fight := preload("res://scripts/fight.gd")
const Sport := preload("res://scripts/sport.gd")
const Props := preload("res://scripts/props.gd")
const Missions := preload("res://scripts/missions.gd")
const Salah := preload("res://scripts/salah.gd")
const Postures := preload("res://scripts/world/postures.gd")
const Look := preload("res://scripts/world/character_look.gd")
const Kit := preload("res://scripts/world/kit.gd")
const Style := preload("res://scripts/ui/style.gd")
const Soundscape := preload("res://scripts/soundscape.gd")

@onready var player: CharacterBody3D = $Player
@onready var hud: Control = $UI/HUD
@onready var popup: Control = $UI/EncounterPopup

var world: Node3D
var missions: Node
var salah: Node
var props: Node
var sound: Node
var people := {}
var crowd: Node3D
var rides: Node3D
var clothes: Node
var errands: Node
var seats: Node
var actions: Node
var fight: Node
var sport: Node
var football: Area3D
var markers := {}
var spots := {}
var carried: Node3D
var busy := false
var toy: Node3D

func _ready() -> void:
	world = World.new()
	add_child(world)
	world.build()
	var light := DayLight.new()
	add_child(light)
	light.setup($DirectionalLight3D, $WorldEnvironment)
	missions = Missions.new()
	missions.game = self
	add_child(missions)
	hud.missions = missions
	salah = Salah.new()
	salah.game = self
	add_child(salah)
	sound = Soundscape.new()
	add_child(sound)
	world.traffic.watch_out = _road_users
	world.traffic.hooted.connect(func(_at: Vector3) -> void: sound.play("horn"))
	_people()
	_spots()
	_objects()
	crowd = Crowd.new()
	add_child(crowd)
	crowd.needed = func() -> Array: return missions.active_places()
	crowd.setup(world, player, people)
	crowd.greeter.prompt_source = func() -> String: return "" if busy or crowd.nearby == null else "Say salam"
	crowd.greeter.used.connect(func(_s: Area3D) -> void: _guard(crowd.greet.bind(self)))
	seats = Seats.new()
	seats.game = self
	add_child(seats)
	fight = Fight.new()
	fight.game = self
	actions = Actions.new()
	actions.game = self
	add_child(actions)
	add_child(fight)
	sport = Sport.new()
	add_child(sport)
	sport.setup(self)
	errands = Errands.new()
	errands.game = self
	add_child(errands)
	_park_life()
	hud.setup_map(world, player, people, goals)
	clothes = Clothes.new()
	clothes.game = self
	add_child(clothes)
	clothes.wear()
	rides = Rides.new()
	add_child(rides)
	rides.setup(self)
	player.focus_changed.connect(_on_focus)
	PrayerClock.prayer_started.connect(_on_prayer_started)
	PrayerClock.prayer_missed.connect(_on_prayer_missed)
	begin_day()

func _exit_tree() -> void:
	PrayerClock.running = false

func _people() -> void:
	var family: Dictionary = GameState.load_json(GameState.stage()["people"])
	for id: String in family:
		var n := Npc.new()
		add_child(n)
		n.setup(id, family[id])
		n.watch = player
		people[id] = n
		world.places[id] = {"pos": n.position, "radius": 1.9, "height": 1.75 if family[id]["model"] == "child" else 2.3}

func _spots() -> void:
	for id: String in world.places:
		var p: Dictionary = world.places[id]
		_spot(id, p["pos"], p["radius"])
		var m := Node3D.new()
		Kit.put(m, Kit.lathe([Vector2(0, -0.16), Vector2(0.12, 0.02), Vector2(0, 0.14)], 4), Kit.mat(Style.BRASS, 0.4, false, 0.8))
		m.position = p["pos"] + Vector3(0, p["height"] + 0.25, 0)
		m.visible = false
		add_child(m)
		markers[id] = m
	for i: int in world.litter.size():
		if GameState.explore or i < int(GameState.steps.get("litter_count", 0)) or ChapterManager.find_task("s1_clean_courtyard")["completed"]:
			continue
		var s := _spot("litter", world.litter[i], 1.4)
		var paper := Kit.blob(s, Vector3(0, 0.09, 0), Vector3(0.13, 0.09, 0.11), Kit.mat(Color("f7f3ea")), 7, 0.35)
		paper.rotation.y = i
		Kit.box(s, Vector3(0.16, 0.03, 0.1), Vector3(0.16, 0.03, 0.08), Kit.mat(Color("c8452f"))).rotation.y = i * 1.3
		var dot := Kit.put(s, Kit.lathe([Vector2(0, -0.09), Vector2(0.07, 0.01), Vector2(0, 0.08)], 4), Kit.mat(Style.BRASS, 0.4, false, 0.8), Vector3(0, 0.55, 0))
		dot.name = "Dot"
	toy = Missions.carried_mesh("toy")
	toy.position = world.places["toy"]["pos"] + Vector3(0, 0.14, 0)
	toy.scale = Vector3.ONE * 1.6
	add_child(toy)

func _spot(id: String, pos: Vector3, radius: float) -> Area3D:
	var s := Interactable.new()
	s.place_id = id
	s.radius = radius
	s.position = pos
	s.prompt_source = _prompt_for.bind(id)
	s.used.connect(_on_used)
	add_child(s)
	spots[id] = s
	return s

## Doors work at once. Other objects run one at a time, like every interaction.
func _objects() -> void:
	props = Props.new()
	props.game = self
	add_child(props)
	for id: String in world.props:
		var p: Area3D = world.props[id]
		p.prompt_source = func() -> String: return "" if busy else props.prompt(p)
		p.used.connect(func(_s: Area3D) -> void: _guard(props.use.bind(p)))
	for id: String in world.doors:
		world.doors[id].moved.connect(sound.play.bind("door"))

## Cats, and the football on the pitch.
func _park_life() -> void:
	for c: Array in [[Vector3(-27, 0.03, 13.6), "d98a45", "b5642e"], [Vector3(-25.2, 0.03, 17.0), "3a3a3e", "f1eee6"], [Vector3(-32.5, 0.03, 70), "b9b2a6", "7a746a"], [Vector3(56, 0.03, 16), "f1eee6", "d98a45"]]:
		var cat := Cat.new()
		cat.setup(c[0], Color(c[1]), Color(c[2]))
		cat.used.connect(func(_s: Area3D) -> void:
			player.act("pick_up")
			cat.stroke(hud))
		add_child(cat)
	football = Football.new()
	add_child(football)
	football.setup(player, crowd.strangers.filter(func(n: Node3D) -> bool: return n.get_meta("post", {}).get("plays", false)))
	football.used.connect(func(_s: Area3D) -> void:
		player.act("interact")
		var ahead := Vector3(sin(player.yaw + PI), 0, cos(player.yaw + PI))
		football.kick(ahead, 13.0, 3.0))
	football.scored.connect(func() -> void: hud.show_toast("Goal!"))

## Everyone the traffic must stop for: [position, radius].
func _road_users() -> Array:
	if rides.mode in ["bus", "lift"]:
		return crowd.on_road()
	return [[player.global_position, 2.2 if rides.mode == "drive" else 0.4]] + crowd.on_road()

## Places the player is needed now, for the markers and the minimap.
func goals() -> Array:
	var active: Array = missions.active_places()
	if not errands.active.is_empty():
		active.append(errands.active["to"])
	if not PrayerClock.due().is_empty():
		active.append_array(["carpet", "home_mat"] if GameState.wudu else ["wudu_area"])
	elif PrayerClock.is_bedtime():
		active.append("bed")
	return active

func _process(_delta: float) -> void:
	player.indoors = world.is_indoors(player.global_position)
	sound.indoors = player.indoors
	var bob := sin(Time.get_ticks_msec() * 0.003) * 0.07
	var active := goals()
	for id: String in people:
		var at: Vector3 = people[id].global_position
		world.places[id]["pos"] = at
		spots[id].position = at
		markers[id].position = Vector3(at.x, markers[id].position.y, at.z)
	for id: String in markers:
		var m: Node3D = markers[id]
		m.visible = id in active and not busy
		m.position.y = world.places[id]["pos"].y + world.places[id]["height"] + 0.25 + bob
		m.rotation.y += 0.02
	var t := ChapterManager.find_task("m1_honest_lost_item")
	toy.visible = not GameState.explore and not t["completed"] and GameState.age() >= int(t["age"]) and int(GameState.steps.get(t["id"], 0)) == 0
	if not busy and not player.frozen and PrayerClock.running:
		var found := ChapterManager.encounters_now(PrayerClock.hour)
		if found.size() > 0 and player.is_on_floor():
			_guard(missions.encounter.bind(found[0]))

## Runs one interaction at a time.
func _guard(action: Callable) -> void:
	if busy:
		return
	busy = true
	await action.call()
	busy = false

# --- Places -----------------------------------------------------------------

func _prompt_for(id: String) -> String:
	if busy:
		return ""
	var due := PrayerClock.due()
	if id in ["carpet", "home_mat"]:
		if due.is_empty():
			return ""
		return "Pray " + str(due["name"]) if GameState.wudu else "You need wudu first. The taps are beside the masjid"
	if id == "bed" and PrayerClock.is_bedtime() and due.is_empty():
		return "Go to sleep"
	if id == "litter":
		return "Pick up litter" if missions.at_place("litter").size() > 0 else ""
	var t: Dictionary = missions.at_place(id)
	if not t.is_empty():
		return missions.current_step(t)["prompt"]
	if missions.hands_full_at(id):
		return "Your hands are full"
	if people.has(id):
		if not people[id].visible:
			return ""
		return "Talk to " + str(people[id].data["name"])
	if not errands.active.is_empty() and errands.active["to"] == id:
		return "Hand over the parcel"
	if id == "shop" and PrayerClock.hour >= 6.0 and PrayerClock.hour < 22.0:
		return "Talk to the shopkeeper"
	if id.begins_with("stop_"):
		return "Take the bus" if rides.mode == "" else ""
	match id:
		"wudu_area": return "" if GameState.wudu or not GameState.wudu_learned else "Make wudu"
		"bench": return "Rest until the next prayer" if not PrayerClock.upcoming().is_empty() else ""
		"bed": return "Pray Isha, then you can sleep" if PrayerClock.is_bedtime() else ""
	return ""

func _on_used(spot: Area3D) -> void:
	var id: String = spot.place_id
	_guard(_use.bind(id, spot))

func _use(id: String, spot: Area3D) -> void:
	var due := PrayerClock.due()
	if id in ["carpet", "home_mat"]:
		if not due.is_empty() and GameState.wudu:
			await _pray(id, due)
		return
	if id == "bed" and PrayerClock.is_bedtime() and due.is_empty():
		await _sleep()
		return
	if id == "litter":
		player.act("pick_up")
		sound.play("step")
		spot.remove_from_group("interactable")
		spot.queue_free()
		missions.picked_litter()
		return
	var t: Dictionary = missions.at_place(id)
	if not t.is_empty():
		await missions.run(t)
	elif missions.hands_full_at(id):
		hud.show_toast("Finish carrying what you have first.")
	elif people.has(id):
		await _talk(id)
	elif id == "wudu_area" and GameState.wudu_learned and not GameState.wudu:
		await _wudu()
	elif not errands.active.is_empty() and errands.active["to"] == id:
		await errands.deliver()
	elif id == "shop":
		await errands.talk()
	elif id.begins_with("stop_"):
		await rides.take_bus(id)
	elif id == "bench":
		await _rest()

func _on_focus(_spot: Node) -> void:
	if player.focus_prompt == "":
		hud.hide_prompt()
	else:
		hud.show_prompt(player.focus_prompt)

func show_carried(item: String) -> void:
	player.carrying = item != ""
	if carried:
		carried.queue_free()
		carried = null
	if item != "":
		carried = Missions.carried_mesh(item)
		carried.position = Vector3(0, 0.60, 0.21) * player.tall
		player.model.add_child(carried)

# --- Actions ----------------------------------------------------------------

func _talk(id: String) -> void:
	var n: Node3D = people[id]
	n.busy = true
	n.play("talk")
	await _speak(id, n)
	n.busy = false
	if n.route.is_empty():
		n.settle_down()

func _speak(id: String, n: Node3D) -> void:
	if await fight.sorry(n):
		return
	var faults := GameState.open_faults()
	if id == "mother" and faults.size() > 0:
		var pick: int = await popup.ask("Mother", "She can tell something is on your heart. \"Whatever it is, Allah loves those who turn back to Him.\"",
			["Tell her the truth and put it right", "Say that nothing is wrong"])
		if pick == 0:
			GameState.make_amends()
			GameState.remember("tawbah", "told_the_truth", true, ["mother"])
			hud.show_toast("You make tawbah, say sorry and repair what you can. Much of what was lost returns, and the lesson stays with you.", 6.0)
		return
	var step: String = clothes.remark(id)
	if step == "":
		step = n.next_line()
	await popup.ask(n.data["name"], "\"" + step + "\"", ["As-salamu alaykum"])

func _wudu() -> void:
	player.stand_up()
	await Wudu.perform(self, clothes.at_home())
	GameState.wudu = true
	hud.show_toast("Your wudu is complete.")
	hud.refresh_tasks()

func _pray(id: String, prayer: Dictionary) -> void:
	fight.drop()
	hud.hide_lines()
	clothes.cover()
	PrayerClock.running = false
	player.stand_up()
	player.set_frozen(true)
	hud.hide_prompt()
	await hud.fade_to(1.0)
	if carried:
		carried.visible = false
	var rows := _line_up(id)
	var old := [player.yaw, player.pitch, player.spring_arm.spring_length]
	# In the masjid from the front, between the imam and the row, so that nobody hides the player.
	var front: bool = id == "carpet" and not GameState.is_girl()
	player.yaw = deg_to_rad(143 if front else 62)
	player.pitch = deg_to_rad(-15 if front else -20)
	player.spring_arm.spring_length = 3.6
	player.anim.stop(true)
	Look.shoes(player.model, false)
	await hud.fade_to(0.0)
	# The first prayer of a life stage is always shown in full.
	var seen: String = "salah_seen_" + GameState.stage_id
	var first: bool = not GameState.steps.has(seen)
	var short: bool = not first and bool(GameState.steps.get("short_salah", false))
	var imam: Node3D = people["father"] if id == "carpet" else null
	var behind := rows.filter(func(n: Node3D) -> bool: return n != imam).map(func(n: Node3D) -> Node3D: return n.model)
	var khushu: float = await salah.perform(prayer, imam.model if imam else null, behind, short)
	await hud.fade_to(1.0)
	for n: Node3D in rows:
		Postures.release(n.model)
		Look.show_stick(n.model, true)
		Look.shoes(n.model, true)
		if people.values().has(n):
			n.transform = n.home
			n.visible = n.get_meta("shown")
			n.busy = false
			n.get_node("Tag").visible = true
	crowd.rows_done()
	player.yaw = old[0]
	player.pitch = old[1]
	player.spring_arm.spring_length = old[2]
	if carried:
		carried.visible = true
	player.set_frozen(false)
	PrayerClock.running = true
	await hud.fade_to(0.0)
	GameState.mark_prayed(prayer["id"], 5.0 if khushu >= 0.7 else 2.5)
	if first:
		GameState.steps[seen] = true
		var pick: int = await popup.ask("How prayers are shown", "You prayed every rak'ah of %s. All of them are always prayed. How should they be shown from now on? You can change this in the pause menu." % prayer["name"], ["Show every rak'ah", "Show the first and the last rak'ah"])
		GameState.steps["short_salah"] = pick == 1
	hud.show_toast("%s is prayed. %s" % [prayer["name"], "You were still and present." if khushu >= 0.7 else "Try to settle in each posture before moving on."], 5.0)
	hud.refresh_tasks()

## Stands everyone facing the qibla (-Z). Men and boys in front, women and girls behind.
func _line_up(id: String) -> Array:
	var rows: Array = [player]
	var origin: Vector3 = world.places[id]["pos"]
	player.model.rotation.y = PI
	if id == "home_mat":
		player.global_position = origin + Vector3(0, 0.02, 0.35)
		return rows
	var girl := GameState.is_girl()
	player.global_position = origin + (Vector3(0.5, 0, 1.7) if girl else Vector3(0.0, 0, -1.0))
	var seats := {"father": Vector3(0, 0, -2.75), "grandfather": Vector3(-1.05, 0, -1.0), "yusuf": Vector3(1.0, 0, -1.0)}
	if girl:
		seats["grandfather"] = Vector3(-0.5, 0, -1.0)
		seats["yusuf"] = Vector3(0.5, 0, -1.0)
	seats["mother"] = Vector3(-0.6, 0, 1.7)
	for who: String in seats:
		var n: Node3D = people[who]
		n.busy = true
		n.home = n.transform
		n.crossing = null
		n.set_meta("shown", n.visible)
		n.visible = true
		Look.show_stick(n.model, false)
		Look.shoes(n.model, false)
		n.global_position = origin + seats[who]
		n.rotation.y = PI
		n.get_node("Tag").visible = false
		rows.append(n)
	rows.append_array(crowd.stand_in_rows())
	return rows

func _rest() -> void:
	var due := PrayerClock.due()
	var next := PrayerClock.upcoming()
	if next.is_empty():
		return
	if not due.is_empty():
		var pick: int = await popup.ask("Rest on the bench", "%s has not been prayed yet. If you rest now its time may pass." % due["name"], ["Get up and pray first", "Rest anyway"])
		if pick == 0:
			return
	player.sit(seats.nearest(2.4))
	await get_tree().create_timer(0.8).timeout
	await hud.fade_to(1.0)
	PrayerClock.advance(float(next["start"]) - PrayerClock.hour + 0.001)
	player.stand_up()
	await hud.fade_to(0.0)

func _sleep() -> void:
	PrayerClock.running = false
	player.set_frozen(true)
	var pick: int = await popup.ask("Before you sleep", "The house is quiet. You think back over the day.",
		["Thank Allah for three things, and ask Him to forgive the rest", "Fall straight asleep"])
	if pick == 0:
		ChapterManager.complete_task("d1_evening_reflection", true)
		GameState.record("Evening gratitude and reflection", 5.0, 2.0)
	if GameState.prayed.size() == 5:
		GameState.record("Prayed all five prayers", 5.0, 3.0)
	await hud.fade_to(1.0)
	if GameState.explore:
		GameState.prayed = []
		GameState.wudu = false
		player.set_frozen(false)
		await begin_day()
		return
	if GameState.is_last_day():
		await _review()
		return
	GameState.next_day()
	ChapterManager.reset_daily()
	for t: Dictionary in ChapterManager.get_current_chapter()["daily_activities"]:
		GameState.steps.erase(t["id"])
	player.set_frozen(false)
	await begin_day()

func begin_day() -> void:
	hud.fade.modulate.a = 1.0
	GameState.save_game()
	rides.park_all()
	errands.drop()
	fight.drop()
	player.global_position = world.spawn
	player.model.rotation.y = 0.6
	player.model.scale = Vector3.ONE * (1.0 + GameState.day * float(GameState.stage()["growth_per_year"]))
	player.yaw = 0.35
	show_carried(missions.carrying())
	PrayerClock.start_day()
	hud.refresh()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if GameState.explore:
		await hud.title_card("Explore the city", "No missions, and nothing is saved.")
		hud.show_toast("The car is by the front door and the bicycle is beside it. Buses run on every main road. M opens the map.", 9.0)
		return
	var words: Array = GameState.stage()["title_cards"][str(GameState.age())]
	await hud.title_card(words[0], words[1])
	if GameState.day == 0:
		hud.show_toast(GameState.stage()["opening"], 8.0)

func _review() -> void:
	PrayerClock.running = false
	var good := GameState.ledger.filter(func(e: Dictionary) -> bool: return e["good"])
	var slips := GameState.ledger.filter(func(e: Dictionary) -> bool: return not e["good"])
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 260)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(v)
	v.add_child(Style.label("Deen %+d     Barakah %d     Prayers %d of 20     Coins %d" % [int(HonorManager.honor_score), int(GameState.barakah), GameState.prayer_total, GameState.coins], 14, Style.BRASS, true))
	v.add_child(Style.label("Good that was written for you", 14, Style.TILE))
	var tally := {}
	for e: Dictionary in good:
		tally[e["label"]] = int(tally.get(e["label"], 0)) + 1
	for k: String in tally:
		v.add_child(Style.label(k if tally[k] == 1 else "%s, %d times" % [k, tally[k]], 13, Style.CREAM, true))
	if slips.size() > 0:
		v.add_child(Style.label("Lessons of childhood, not held against you", 14, Style.ROSE))
		for e: Dictionary in slips:
			v.add_child(Style.label(str(e["label"]) + ("  (put right)" if e["repaired"] else ""), 13, Style.SOFT, true))
	GameState.clear_save()
	await popup.menu("Childhood is complete", "The pen is lifted from a child until they come of age. From here it begins to write. Youth is the next chapter. It is not built yet.", ["Return to the menu"], scroll)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")

# --- Prayer times and pause --------------------------------------------------

func _on_prayer_started(p: Dictionary) -> void:
	hud.refresh_tasks()
	sound.adhan()
	crowd.call_to_prayer()
	hud.adhan(p["id"])

func _on_prayer_missed(p: Dictionary) -> void:
	if GameState.explore:
		return
	GameState.remember("prayer_missed", p["id"], false)
	var cost := GameState.rule("missed_salah_at_ten") if GameState.age() >= 10 else 0.0
	if cost < 0.0:
		GameState.record("Missed " + str(p["name"]), cost / float(GameState.stage()["deen_scale"]))
	hud.show_toast("The time for %s has passed. %s" % [p["name"], "You are still learning. Try for the next one." if cost == 0.0 else "At ten, prayer is taken seriously."], 5.0)
	hud.refresh_tasks()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not busy:
		_guard(_pause)
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_C and not busy and not player.frozen and rides.mode == "":
		clothes.toggle_head()

func _pause() -> void:
	var options := ["Continue"]
	if not GameState.profile["ironman"] and not GameState.explore:
		options.append("Start this day again")
	var views := ["Prayers: every rak'ah shown. Change to the shorter view", "Prayers: shorter view. Change to every rak'ah"]
	options.append(views[1 if GameState.steps.get("short_salah", false) else 0])
	options.append("Leave the city" if GameState.explore else "Save this morning and quit to the menu")
	var pick: int = await popup.menu("Paused", "WASD move, Shift run, Space jump, Ctrl crouch, E use, Q actions, C cap or scarf, M map, Tab all goals.\nLeft mouse strike, right mouse block, X push, V hold back. Harming someone has a cost." + ("" if GameState.explore else "\nYour life is saved each morning when you wake.") + (" This is a single life: days cannot be replayed." if GameState.profile["ironman"] else ""), options)
	if pick == 0:
		return
	if pick == options.size() - 2:
		GameState.steps["short_salah"] = not GameState.steps.get("short_salah", false)
		return
	if pick == options.size() - 1:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
	else:
		GameState.load_game()
		get_tree().reload_current_scene()
