extends Node3D
## All sound of the city. Recordings are in assets/audio/sfx, made by tools/make_audio.py.
## play("door_open") plays one of door_open_0, door_open_1 … All of them come once before any comes again, and pitch and
## strength always differ from the time before, so that nothing sounds the same twice in a row.
## With a place, the sound comes from there and fades with distance.
## Plays a real adhan if one of the files in ADHAN_FILES exists; the city grows quiet for it.

const Options := preload("res://scripts/options.gd")
const Acoustics := preload("res://scripts/systems/acoustics.gd")
const Layers := preload("res://scripts/systems/layers.gd")
const DIR := "res://assets/audio/sfx/"
const ADHAN_FILES := ["res://assets/audio/adhan.ogg", "res://assets/audio/adhan.mp3", "res://assets/audio/adhan.wav"]
const NAMES := {"till": "coins", "water": "splash", "bump": "thud", "step": "cloth", "door": "door_open", "thunder": "thunder"}
const SOFT := ["step_", "cloth", "page", "bag", "swallow", "breath"]  # The city does not step back for these.
const INTERFACE := ["note", "good", "wrong", "click", "open", "close", "coins", "page"]
# Loops: bus and level. Where they are heard is decided in _process.
const LOOPS := {"city": -4.0, "birds": -7.0, "crickets": -3.0, "wind": -6.0, "rain": 0.0, "crowd": -4.0, "river": 0.0, "breath": -4.0}

var banks := {}
var last := {}  # Name: the recording and pitch of the last time.
var left := {}  # Name: the recordings that have not been heard yet in this round.
var flat: Array[AudioStreamPlayer] = []
var placed: Array[AudioStreamPlayer3D] = []
var loops := {}
var goals := {}
var adhan_player: AudioStreamPlayer
var place: Node  # Echo, walls and tone: systems/acoustics.gd.
var layers: Node  # Rain on roofs, tyres, wind, people and the far city: systems/layers.gd.
var since := 0.0
var player: Node3D
var world: Node3D
var indoors := true
var hush := 0.0
var calm := 0.0  # Stillness in prayer, from 0 to 1. The city fades and slow breathing is heard.
var rain_now := 0.0
var wind_now := 0.3
var slow := 0.0
var ground := "stone"
var wet := 0.0
var engine: AudioStreamPlayer
var tap: AudioStreamPlayer

static func make_buses() -> void:
	if AudioServer.get_bus_index("World") >= 0:
		return
	for id: String in ["World", "Steps", "Ambience", "Interface"]:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, id)
		AudioServer.set_bus_send(i, "Master")
	Acoustics.make_buses()
	var limit := AudioEffectHardLimiter.new()
	limit.ceiling_db = -1.0
	AudioServer.add_bus_effect(0, limit)

func _ready() -> void:
	make_buses()
	Options.load_all()
	for f: String in ResourceLoader.list_directory(DIR):
		if f.ends_with(".ogg"):
			var id := f.get_basename()
			var cut := id.rfind("_")
			banks.get_or_add(id.left(cut) if cut > 0 and id.substr(cut + 1).is_valid_int() else id, []).append(load(DIR + f))
	place = Acoustics.new()
	add_child(place)
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		flat.append(p)
	for i in 12:
		var p := AudioStreamPlayer3D.new()
		p.max_distance = 45.0
		p.unit_size = 5.0
		p.attenuation_filter_cutoff_hz = 9000.0
		p.panning_strength = 0.7
		add_child(p)
		placed.append(p)
	for id: String in LOOPS:
		loops[id] = _loop(id, "World" if id == "breath" else "Outside")
		goals[id] = -60.0
	for id: String in Layers.LOOPS:
		loops[id] = _loop("crowd" if id == "murmur" else id, Layers.LOOPS[id][0])
		goals[id] = -60.0
	loops["murmur"].pitch_scale = 0.93
	layers = Layers.new()
	layers.sound = self
	add_child(layers)
	engine = _loop("engine", "World")
	tap = _loop("tap", "World")
	for path: String in ADHAN_FILES:
		if ResourceLoader.exists(path):
			adhan_player = AudioStreamPlayer.new()
			adhan_player.stream = load(path)
			add_child(adhan_player)
			break

func _loop(id: String, bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = looped(id)
	p.bus = bus
	p.volume_db = -60.0
	add_child(p)
	return p

static func looped(id: String) -> AudioStream:
	if Layers.LOOPS.has(id) and id != "murmur":
		var w: AudioStreamWAV = load(Layers.DIR + id + ".wav").duplicate()
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = roundi(w.get_length() * w.mix_rate)
		return w
	var s: AudioStreamOggVorbis = load(DIR + id + ".ogg").duplicate()
	s.loop = true
	return s

# --- Single sounds -----------------------------------------------------------

func play(id: String, at: Variant = null, db := 0.0, pitch := 1.0) -> void:
	id = NAMES.get(id, id)
	if not banks.has(id):
		push_warning("No sound called " + id)
		return
	var list: Array = banks[id]
	var plain := id in INTERFACE
	var was: Array = last.get(id, [-1, 0.0])
	var i := _pick(id, list.size(), was[0])
	var bend := _bend(was[1], 0.012 if plain else (0.06 if list.size() > 1 else 0.08))
	last[id] = [i, bend]
	var p: Node = _free(flat if at == null else placed)
	p.stream = list[i]
	# Thunder comes from outside, unless it is told where.
	p.bus = "Interface" if plain else ("Steps" if id.begins_with("step_") else ("Outside" if id == "thunder" and at == null and pitch == 1.0 else "World"))
	p.volume_db = db + (randf_range(-0.6, 0.0) if plain else randf_range(-1.5, 0.5))
	p.pitch_scale = pitch * bend
	if at != null:
		p.global_position = at
		var wall: float = place.behind(at)
		Acoustics.veil(p, wall)
		if wall < 0.5 and db > -7.0 and not plain and not SOFT.any(func(s: String) -> bool: return id.begins_with(s)) and player and player.global_position.distance_to(at) < 9.0:
			place.close_by = maxf(place.close_by, minf(p.stream.get_length(), 1.2))
	p.play()

func _pick(id: String, many: int, was: int) -> int:
	var rest: Array = left.get_or_add(id, [])
	if rest.is_empty():
		rest.assign(range(many))
		rest.shuffle()
		if many > 1 and rest[-1] == was:
			rest.push_front(rest.pop_back())
	return rest.pop_back()

## A pitch within `reach` of 1, and at least half of `reach` away from the last one.
func _bend(was: float, reach: float) -> float:
	var to := randf_range(1.0 - reach, 1.0 + reach)
	if absf(to - was) < reach * 0.5:
		to = was + reach * (0.5 + randf() * 0.4) * (-1.0 if was > 1.0 else 1.0)
	return to

## A player that is silent, or the one that has played longest.
func _free(pool: Array) -> Node:
	for p: Node in pool:
		if not p.playing:
			return p
	var p: Node = pool.pop_front()
	pool.append(p)
	return p

func later(id: String, seconds: float, at: Variant = null) -> void:
	await get_tree().create_timer(seconds, false).timeout
	if is_inside_tree():
		play(id, at)

## A step of the player. `force` is how hard the foot comes down: 0.5 when creeping, 1 walking, 1.6 running.
func step(force: float, barefoot := false) -> void:
	var on := "carpet" if barefoot else ground
	play("step_" + on, null, linear_to_db(clampf(force, 0.3, 1.8)) - 3.0, 1.06 - 0.06 * force)

## A step of somebody close by.
func step_at(at: Vector3, force := 1.0) -> void:
	play("step_floor" if indoors else ("step_wet" if ground == "wet" else "step_stone"), at + Vector3(0, 0.1, 0), linear_to_db(force) - 5.0)

# --- What is under the feet --------------------------------------------------

func _feel_ground() -> void:
	var p := player.global_position
	if indoors:
		ground = "floor"
		if world.places.has("carpet") and p.distance_to(world.places["carpet"]["pos"]) < 7.0 and p.z < -14.0:
			ground = "carpet"
		return
	var green := p.z > 144.0
	var here := Vector2(p.x, p.z)
	for s: Dictionary in world.map_shapes:
		if absf(here.x - s["at"].x) < s["size"].x / 2.0 and absf(here.y - s["at"].y) < s["size"].y / 2.0:
			var c: Color = s["color"]
			green = c.g > c.r * 1.08 and c.g > c.b * 1.08
	if world.wide and p.z < -226.0:  # The island has no list of flat pieces.
		green = world.ground.at(p) == "grass"
	ground = "grass" if green else ("wet" if wet > 0.45 else "stone")

# --- The sound of the place --------------------------------------------------

func _process(delta: float) -> void:
	hush = maxf(hush - delta, 0.0)
	place.adhan = hush > 0.0
	slow -= delta
	since += delta
	if slow <= 0.0:
		slow = 0.25
		_listen()
		_drift()
	for id: String in loops:
		var p: AudioStreamPlayer = loops[id]
		var goal: float = goals[id]
		if goal <= -50.0 and p.volume_db < -45.0:
			if p.playing:
				p.stop()
			continue
		if not p.playing:
			p.volume_db = -45.0
			p.play(randf() * p.stream.get_length())
		p.volume_db = lerpf(p.volume_db, goal, minf(1.0, delta * 1.8))

func _listen() -> void:
	var hour: float = PrayerClock.hour
	var day := smoothstep(4.8, 6.5, hour) * (1.0 - smoothstep(18.2, 19.6, hour))
	var still := (12.0 if hush > 0.0 else 0.0) + 18.0 * calm
	var quiet: float = place.goal["loss"] + still
	var town := 1.0
	var water := 0.0
	var busy := 0.0
	if player and world:
		if place.world == null:
			place.game = get_parent()
			place.player = player
			place.world = world
		_feel_ground()
		var p := player.global_position
		layers.listen(since)
		since = 0.0
		town = layers.town
		water = clampf(1.0 - absf(p.z - 118.0) / 26.0, 0.0, 1.0)
		busy = clampf(1.0 - p.distance_to(Vector3(60, 0, 14)) / 26.0, 0.0, 1.0)
		if GameState.explore:
			busy = maxf(busy, clampf(1.0 - p.distance_to(Vector3(-44, 0, -120)) / 34.0, 0.0, 1.0))
		busy = busy * 0.6 * smoothstep(7.0, 10.0, hour) * (1.0 - smoothstep(20.0, 21.5, hour))
		for id: String in Layers.LOOPS:
			goals[id] = level(layers.amount[id], Layers.LOOPS[id][1]) - (quiet if Layers.LOOPS[id][0] == "Outside" else still)
	# High above the streets the near sounds fall away and the far city remains.
	var low: float = 1.0 - 0.75 * layers.high
	_aim("city", Layers.busy(hour) * town * low, quiet)
	_aim("birds", day * (1.0 - clampf(rain_now * 2.0, 0.0, 1.0)) * lerpf(1.0, 0.55, town) * low, quiet)
	_aim("crickets", (1.0 - day) * (1.0 - clampf(rain_now * 3.0, 0.0, 1.0)) * lerpf(1.0, 0.4, town), quiet)
	_aim("wind", clampf(wind_now, 0.1, 1.5) * 0.7, quiet)
	_aim("rain", 0.0 if rain_now < 0.03 else 0.25 + rain_now, quiet + (3.0 if float(layers.amount["brolly"]) > 0.0 else 0.0))
	_aim("crowd", maxf(busy, layers.crowd) * low, quiet)
	_aim("river", water, quiet)
	goals["breath"] = -60.0 if calm < 0.02 else lerpf(-24.0, LOOPS["breath"], calm)

## The long loops slowly change their pace, each in its own time, so that their round is never heard.
func _drift() -> void:
	var t := Time.get_ticks_msec() * 0.001
	for id: String in ["city", "birds", "wind", "rain", "river", "crowd", "roof", "metal", "brolly", "gust", "far"]:
		loops[id].pitch_scale = 1.0 + 0.03 * sin(t * (0.05 + float(id.length()) * 0.007) + float(id.unicode_at(0)))

func _aim(id: String, amount: float, less: float) -> void:
	goals[id] = level(amount, LOOPS[id]) - less

static func level(amount: float, db: float) -> float:
	return -60.0 if amount < 0.02 else db + linear_to_db(amount)

func weather(rain: float, wind: float) -> void:
	rain_now = rain
	wind_now = wind

## The engine while the player drives: speed from 0 to 1 of the top speed. Below zero is off.
func motor(speed: float, load := 0.5, small := false, turns := -1.0) -> void:
	if speed < 0.0:
		engine.stop()
		return
	if not engine.playing:
		engine.volume_db = -30.0
		engine.play()
	var gear := fmod(speed * 3.2, 1.0) * 0.35 if speed > 0.12 else 0.0
	# With `turns` it follows the gears of the vehicle.
	engine.pitch_scale = lerpf(engine.pitch_scale, (0.75 + speed * 0.7 + gear if turns < 0.0 else 0.62 + speed * 0.45 + turns * 0.62) * (1.7 if small else 1.0), 0.12)
	engine.volume_db = lerpf(engine.volume_db, -9.0 + load * 4.0, 0.1)

func water(on: bool) -> void:
	if on and not tap.playing:
		tap.volume_db = -2.0
		tap.play()
	elif not on:
		tap.stop()

func adhan() -> void:
	hush = 40.0
	if adhan_player:
		hush = maxf(hush, adhan_player.stream.get_length())
		adhan_player.play()

func pray(on: bool) -> void:
	calm = 0.0
	if not on:
		goals["breath"] = -60.0
