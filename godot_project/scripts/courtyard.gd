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
const Cutscene := preload("res://scripts/world/cutscene.gd")
const Postures := preload("res://scripts/world/postures.gd")
const Look := preload("res://scripts/world/character_look.gd")
const Nature := preload("res://scripts/world/nature.gd")
const Weather := preload("res://scripts/world/weather.gd")
const CityLife := preload("res://scripts/systems/city_life.gd")
const Kit := preload("res://scripts/world/kit.gd")
const Loading := preload("res://scripts/ui/loading.gd")
const Style := preload("res://scripts/ui/style.gd")
const Soundscape := preload("res://scripts/soundscape.gd")

@onready var player: CharacterBody3D = $Player
@onready var hud: Control = $UI/HUD
@onready var popup: Control = $UI/EncounterPopup
var settings: Control

var world: Node3D
var missions: Node
var salah: Node
var scene: Node  # Prebuilt scenes: world/cutscene.gd.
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
var loose := 0.0  # How long the player has walked about although an action still runs.
var turn_no := 0
var toy: Node3D
var nature: Node3D
var city: Node  # The systems of the open city.
var sheet: Control
var hands: Control
var wires: Control
var marks := {}  # Extra places on the map: id to position.
var weather: Node
var light_node: Node

func _ready() -> void:
	world = World.new()
	world.wide = GameState.explore
	add_child(world)
	world.build()
	Loading.step(0.54, "Hanging up the sun")
	var light := DayLight.new()
	light_node = light
	add_child(light)
	light.setup($DirectionalLight3D, $WorldEnvironment)
	light.is_room = world.is_indoors
	missions = Missions.new()
	missions.game = self
	add_child(missions)
	hud.missions = missions
	salah = Salah.new()
	salah.game = self
	add_child(salah)
	scene = Cutscene.new()
	scene.game = self
	add_child(scene)
	settings = load("res://scripts/ui/settings.gd").new()
	$UI.add_child(settings)
	sound = Soundscape.new()
	add_child(sound)
	sound.player = player
	sound.world = world
	sound.add_to_group("sound")
	Loading.step(0.55, "Planting the trees")
	nature = Nature.new()
	add_child(nature)
	nature.setup(world, player)
	weather = Weather.new()
	add_child(weather)
	weather.setup(self, light, nature)
	player.world = world
	if world.island:
		world.island.game = self
		world.island.warm()
	player.splashed.connect(func() -> void: sound.play("splash"))
	player.fell.connect(_fell)
	player.stepped.connect(func() -> void: sound.step(0.45 if player.crouched else clampf(Vector2(player.velocity.x, player.velocity.z).length() / 3.4, 0.6, 1.6), player.model.get_meta("look").get("barefoot", false)))
	for l: Dictionary in world.ladders:
		for top: bool in [false, true]:
			var s := Interactable.new()
			s.place_id = "ladder"
			s.radius = 1.0
			s.minor = true
			s.position = l["foot"] + (Vector3(0, l["top"], 0) + l["out"] * 0.9 if top else -l["out"] * 0.2)
			s.prompt_source = func() -> String: return "Climb %s" % ("down" if top else "up") if not busy and absf(player.global_position.y - s.position.y) < 1.5 else ""
			s.used.connect(func(_s: Area3D) -> void: player.use_ladder(l))
			add_child(s)
	world.traffic.watch_out = _road_users
	world.traffic.hulks = func() -> Array: return city.wreck.solid() if GameState.explore and city and city.get("wreck") else []
	world.traffic.hooted.connect(func(at: Vector3) -> void: sound.play("horn", at + Vector3(0, 1, 0), 4.0))
	Loading.step(0.56, "Waking your family")
	_people()
	_spots()
	_objects()
	Loading.step(0.71, "Sending people out into the streets")
	crowd = Crowd.new()
	add_child(crowd)
	crowd.needed = func() -> Array: return missions.active_places()
	crowd.setup(world, player, people)
	crowd.footfall.connect(func(at: Vector3) -> void: sound.step_at(at))
	# Movement is worked out 60 times a second and shown as often as the screen allows.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for n: Node in [player, crowd, world.traffic] + people.values():
		n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	crowd.greeter.prompt_source = func() -> String: return "" if busy or crowd.nearby == null else "Say salam"
	crowd.greeter.used.connect(func(_s: Area3D) -> void: _guard(crowd.greet.bind(self)))
	Loading.step(0.90, "Putting out the chairs")
	var speech := preload("res://scripts/speech.gd").new()
	speech.game = self
	add_child(speech)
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
	hud.stands = _stands_here
	Loading.step(0.91, "Laying out your clothes")
	clothes = Clothes.new()
	clothes.game = self
	add_child(clothes)
	clothes.wear()
	city = CityLife.new()
	add_child(city)
	city.setup(self)
	Loading.step(0.94, "Parking the cars")
	rides = Rides.new()
	add_child(rides)
	rides.setup(self)
	Loading.step(0.95, "Opening the shops")
	if city.on:
		city.start()
	PrayerClock.seconds_per_hour = 75.0 if GameState.explore else 40.0
	player.focus_changed.connect(_on_focus)
	PrayerClock.prayer_started.connect(_on_prayer_started)
	PrayerClock.prayer_missed.connect(_on_prayer_missed)
	Loading.step(0.96)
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
		Loading.step(0.56 + 0.15 * people.size() / family.size(), "Waking your family")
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

## A spot anywhere in the city, made by one of the systems. An empty prompt hides it.
func place(id: String, at: Vector3, radius: float, prompt: Callable, use: Callable, small := true) -> Area3D:
	var s := Interactable.new()
	s.place_id = id
	s.radius = radius
	s.minor = small
	s.position = at
	s.prompt_source = func() -> String: return "" if busy else str(prompt.call())
	s.used.connect(func(_s: Area3D) -> void: _guard(use))
	add_child(s)
	return s

## Shows a place on the map and over the street until unmark().
func mark(id: String, at: Vector3) -> void:
	world.places[id] = {"pos": at, "radius": 1.8, "height": 2.0}
	marks[id] = at
	if not markers.has(id):
		var m := Node3D.new()
		Kit.put(m, Kit.lathe([Vector2(0, -0.16), Vector2(0.12, 0.02), Vector2(0, 0.14)], 4), Kit.mat(Style.BRASS, 0.4, false, 0.8))
		add_child(m)
		markers[id] = m
	markers[id].position = at + Vector3(0, 2.25, 0)

func unmark(id: String) -> void:
	marks.erase(id)
	world.places.erase(id)
	if markers.has(id):
		markers[id].queue_free()
		markers.erase(id)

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
		var d: Node3D = world.doors[id]
		d.moved.connect(func() -> void: sound.play("slide" if d.automatic else ("door_open" if d.is_open else "door_close"), d.global_position + Vector3(0, 1, 0)))

## Cats, and the football on the pitch.
func _park_life() -> void:
	for c: Array in [[Vector3(-27, 0.03, 13.6), 0], [Vector3(-25.2, 0.03, 17.0), 1], [Vector3(-32.5, 0.03, 70), 2], [Vector3(56, 0.03, 16), 3]]:
		var cat := Cat.new()
		cat.setup(c[0], c[1])
		cat.used.connect(func(_s: Area3D) -> void:
			if city.feeding.offer(cat):
				return
			player.act("pick_up")
			cat.stroke(hud)
			if city.feeding.hungry(cat):
				city.feeding.hint(true))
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
	var shut: Array = city.trains.shut() if city and city.get("trains") else []
	if rides.mode in ["bus", "lift"]:
		return crowd.on_road() + shut
	return [[player.global_position, 2.2 if rides.mode == "drive" else 0.4]] + crowd.on_road() + shut

## Places the player is needed now, for the markers and the minimap.
func goals() -> Array:
	var active: Array = missions.active_places()
	active.append_array(marks.keys())
	if not errands.active.is_empty():
		active.append(errands.active["to"])
	if not PrayerClock.due().is_empty():
		active.append_array(["carpet", "home_mat"] if GameState.wudu else ["wudu_area"])
	elif PrayerClock.is_bedtime():
		active.append("bed")
	return active

func _process(delta: float) -> void:
	_watch(delta)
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
	loose = 0.0
	turn_no += 1
	var mine := turn_no
	await action.call()
	if mine == turn_no:
		busy = false

## A safety net. Whoever walks about freely, with nothing on the screen, is not in the middle of anything: then no
## action may keep the doors, cars and people of the city shut.
func _watch(delta: float) -> void:
	var free: bool = not player.frozen and not popup.visible and not sheet.visible and not salah.active and not sport.racing
	loose = loose + delta if busy and free and Vector2(player.velocity.x, player.velocity.z).length() > 1.0 else (0.0 if not busy or not free else loose)
	if loose > 6.0:
		loose = 0.0
		busy = false
		push_warning("An action left the player busy")
		print("STUCK busy while walking")

## A long fall knocks you down. Nobody dies of it here, but it hurts.
func _fell(speed: float) -> void:
	sound.play("bump")
	fight.tumble()
	hud.comment("You land badly and lie there for a moment. Nothing is broken, alhamdulillah." if speed < 13.0 else "That was much too high. You lie still until the pain passes.", 5.0)

# --- Places -----------------------------------------------------------------

func _prompt_for(id: String) -> String:
	if busy:
		return ""
	var due := PrayerClock.due()
	if id in ["carpet", "home_mat"] or id.begins_with("mat_"):
		if due.is_empty():
			if city.owed().is_empty():
				return ""
			return "Make up " + str(city.owed()["name"]) if GameState.wudu else "You need wudu to make up " + str(city.owed()["name"])
		return "Pray " + str(due["name"]) if GameState.wudu else "You need wudu first. The taps are beside the masjid"
	if id == "bed" and city.on:
		return "Lie down"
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
	if id in ["carpet", "home_mat"] or id.begins_with("mat_"):
		if not due.is_empty() and GameState.wudu:
			await _pray(id, due)
		elif due.is_empty() and GameState.wudu and not city.owed().is_empty():
			await _pray(id, city.owed(), true)
		return
	if id == "bed" and city.on:
		await city.bed()
		return
	if id == "bed" and PrayerClock.is_bedtime() and due.is_empty():
		await _sleep()
		return
	if id == "litter":
		player.act("pick_up")
		player.touch(spot.global_position)
		sound.play("cloth")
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
	elif id == "shop" and city.on:
		await city.trade.visit("shop")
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
	see_both(n)
	await _speak(id, n)
	n.busy = false
	if n.route.is_empty():
		n.settle_down()

## Two people who talk are both in the picture, seen from the side to which the camera has the shorter way.
func see_both(n: Node3D) -> void:
	var line := player.global_position - n.global_position
	if Vector2(line.x, line.z).length() > 3.0:
		return
	var from := atan2(line.x, line.z)
	var by := 0.75 if angle_difference(from, player.yaw) >= 0.0 else -0.75
	player.spring_arm.ask("talk", {"at": func() -> Vector3: return player.get_global_transform_interpolated().origin.lerp(n.global_position, 0.45) if is_instance_valid(n) else Vector3.INF,
		"yaw": from + by, "pitch": -0.08, "turn": 0.9, "of": n, "as_long": func() -> bool: return busy and is_instance_valid(n)})

func _speak(id: String, n: Node3D) -> void:
	if await fight.sorry(n):
		return
	if city.on and id == "mother" and city.promises.bring_home():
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
	if city.on:
		city.harm.wash()
	hud.comment("Your wudu is complete.")
	hud.refresh_tasks()

## Where the camera looks from while somebody prays: as wished when nothing is in the way, else the nearest place round them with a free
## view of head, hands and forehead, so that no sofa and no wall fills the picture. [yaw, pitch, distance]
func _clear_view(yaw: float, pitch: float, wish := 2.7) -> Vector3:
	var space := get_world_3d().direct_space_state
	var at := player.global_position
	var ahead := Vector3(sin(player.model.rotation.y), 0, cos(player.model.rotation.y))
	var see := [at + Vector3(0, player.tall * 0.92, 0), at + Vector3(0, 0.25, 0), at + ahead * 0.75 + Vector3(0, 0.2, 0)]
	var best := Vector3(deg_to_rad(yaw), deg_to_rad(pitch), wish)
	var most := -1.0
	var middle := at + Vector3(0, player.tall * 0.68, 0)
	for far: float in [wish, wish * 0.82]:
		for by: float in [0.0, 25.0, -25.0, 50.0, -50.0, 80.0, -80.0, 115.0, -115.0, 150.0, -150.0]:
			for down: float in [pitch, pitch - 14.0]:
				var way := Basis.from_euler(Vector3(deg_to_rad(down), deg_to_rad(yaw + by), 0)).z
				var free: float = player.spring_arm.reach(middle, way, far)
				var eye := middle + way * free
				var clear := 0.0
				for p: Vector3 in see:
					for off: Vector3 in [Vector3.ZERO, Vector3(0, -0.22, 0)]:  # The lower edge of the picture as well.
						if space.intersect_ray(PhysicsRayQueryParameters3D.create(eye + off, p, 1, [player.get_rid()])).is_empty():
							clear += 1.0
				var good := clear * 2.0 + free / far * 3.0 + far * 0.4 - absf(by) * 0.006 - absf(down - pitch) * 0.01
				if good > most:
					most = good
					best = Vector3(deg_to_rad(yaw + by), deg_to_rad(down), minf(far, maxf(free, 1.6)))
	return best

func _pray(id: String, prayer: Dictionary, late := false) -> void:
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
	# In the masjid from the front, between the imam and the row, so that nobody hides the player.
	var front: bool = id == "carpet" and not GameState.is_girl()
	var view := _clear_view(143.0 if front else 62.0, -15.0 if front else -20.0, 3.6 if front else 2.7)
	player.spring_arm.ask("scene", {"far": view.z, "yaw": view.x, "pitch": view.y, "turn": 0.0, "creep": 0.006, "back": true})
	player.spring_arm.cut()
	salah.far = view.z
	player.anim.stop(true)
	Look.shoes(player.model, false)
	# The very first prayer is taught, posture by posture. From then on it is a scene that can be skipped. (User, 28 December 2026.)
	var seen: String = "salah_seen_" + GameState.stage_id
	var first: bool = not Cutscene.taught("salah_seen")
	if not first:
		GameState.steps[seen] = true
		scene.begin(player.model, rows)
		scene.shot(Salah.SHOTS["takbir"], 3.0)
	await hud.fade_to(0.0)
	var short: bool = not first and bool(GameState.steps.get("short_salah", false))
	var imam: Node3D = people["father"] if id == "carpet" else null
	var behind := rows.filter(func(n: Node3D) -> bool: return n != imam).map(func(n: Node3D) -> Node3D: return n.model)
	var khushu: float = await salah.perform(prayer, imam.model if imam else null, behind, short)
	await hud.fade_to(1.0)
	scene.end()
	for n: Node3D in rows:
		Postures.release(n.model)
		Look.show_stick(n.model, true)
		Look.shoes(n.model, true)
		if people.values().has(n):
			n.transform = n.home
			n.visible = n.get_meta("shown")
			n.busy = false
	crowd.rows_done()
	player.spring_arm.leave("scene", true)
	if carried:
		carried.visible = true
	player.set_frozen(false)
	PrayerClock.running = true
	await hud.fade_to(0.0)
	if late:
		city.paid_back(prayer)
	else:
		GameState.mark_prayed(prayer["id"], 5.0 if khushu >= 0.7 else 2.5)
	if city.on:
		city.needs.add("stress", -14.0 if khushu >= 0.7 else -7.0)
	if first:
		GameState.steps[seen] = true
		var pick: int = await popup.ask("How prayers are shown", "You prayed every rak'ah of %s. All of them are always prayed. How should they be shown from now on? You can change this in the pause menu." % prayer["name"], ["Show every rak'ah", "Show the first and the last rak'ah"])
		GameState.steps["short_salah"] = pick == 1
	hud.show_toast("%s is prayed. %s" % [prayer["name"], ("You were still and present." if first else "May it be accepted.") if khushu >= 0.7 else "Try to settle in each posture before moving on."], 5.0)
	hud.refresh_tasks()

## Stands everyone facing the qibla (-Z). Men and boys in front, women and girls behind.
func _line_up(id: String) -> Array:
	var rows: Array = [player]
	var origin: Vector3 = world.places[id]["pos"]
	player.model.rotation.y = PI
	if id == "home_mat" or id.begins_with("mat_"):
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
		rows.append(n)
	rows.append_array(crowd.stand_in_rows())
	return rows

func _rest() -> void:
	var due := PrayerClock.due()
	var next := PrayerClock.upcoming()
	if next.is_empty():
		return
	if not due.is_empty():
		var pick: int = await popup.ask("Rest on the bench", "%s has not been prayed yet. If you rest now its time may pass." % due["name"], ["Pray first", "Rest anyway"])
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
	if world.has_meta("bed"):
		await player.lie_on(world.get_meta("bed"))
	await hud.fade_to(1.0)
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
	if city.on and GameState.city.has("hour"):
		await _back_again()
		return
	GameState.save_game()
	rides.park_all()
	errands.drop()
	fight.drop()
	player.global_position = world.spawn
	if player.bed_spot != Vector3.INF:
		player.bed_spot = Vector3.INF
		Look.shoes(player.model, true)
	player.set_frozen(false)
	player.model.rotation.y = 0.6
	player.model.scale = Vector3.ONE * (1.0 + GameState.day * float(GameState.stage()["growth_per_year"]))
	player.spring_arm.look(0.35)
	player.spring_arm.cut()
	show_carried(missions.carrying())
	PrayerClock.start_day()
	weather.new_day()
	hud.refresh()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if GameState.explore:
		city.morning()
		var words: Array = GameState.stage()["title_cards"]["25"] if GameState.day == 0 else [city.date_text(), "%s. %d coins in your pocket." % [weather.KINDS[weather.now]["name"], GameState.coins]]
		await hud.title_card(words[0], words[1])
		if GameState.day == 0:
			hud.show_toast(GameState.stage()["opening"], 9.0)
		return
	var words: Array = GameState.stage()["title_cards"][str(GameState.age())]
	await hud.title_card(words[0], words[1])
	if GameState.day == 0:
		hud.show_toast(GameState.stage()["opening"], 8.0)

## Opens a saved moment of the open city.
func _back_again() -> void:
	rides.park_all()
	player.global_position = world.spawn
	PrayerClock.start_day()
	weather.new_day()
	city.resume()
	hud.refresh()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await hud.title_card(city.date_text(), PrayerClock.clock_text())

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
	Loading.go(get_tree(), "res://scenes/main_menu.tscn")

# --- Prayer times and pause --------------------------------------------------

func _on_prayer_started(p: Dictionary) -> void:
	hud.refresh_tasks()
	sound.adhan()
	crowd.call_to_prayer()
	hud.adhan(p["id"])

func _on_prayer_missed(p: Dictionary) -> void:
	if GameState.explore:
		city.missed(p)
		hud.refresh_tasks()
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
	elif event is InputEventKey and event.pressed and not event.echo and event.is_action("head") and not busy and not player.frozen and rides.mode == "":
		clothes.toggle_head()

## Whether the houses round the player are there: the picture does not open before (hud.gd fade_to).
func _stands_here() -> bool:
	return world.island == null or world.island.near_ready()

func _pause() -> void:
	var options := ["Continue", "Settings"]
	if not GameState.profile["ironman"] and not GameState.explore:
		options.append("Start this day again")
	options.append("Save and leave the city" if GameState.explore else "Save this morning and quit to the menu")
	var about := "Your life is saved each morning when you wake." if not GameState.explore else ""
	if GameState.profile["ironman"]:
		about += " This is a single life: days cannot be replayed."
	var pick: int = await popup.menu("Paused", about.strip_edges(), options)
	if pick == 0:
		return
	if pick == 1:
		await settings.open(self)
		await _pause()
		return
	if pick == options.size() - 1:
		if city.on:
			city.save()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		Loading.go(get_tree(), "res://scenes/main_menu.tscn")
	else:
		GameState.load_game()
		Loading.go(get_tree(), "res://scenes/courtyard.tscn")
