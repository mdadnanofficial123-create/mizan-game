extends Node
## Quiet layers over the city: rain on whatever is above you, tyres by speed and ground, wind by height and speed, the murmur
## of people close by, and the far city by the hour. soundscape.gd plays them, this says how much of each is heard.
## The loops in assets/audio/layers are made from noise by tools/make_layers.py. Nothing in them is recorded.

const DIR := "res://assets/audio/layers/"
## Loop: the bus it plays on and its level.
const LOOPS := {"roof": ["Ambience", -1.0], "metal": ["Ambience", -2.0], "brolly": ["Ambience", -4.0], "gust": ["Ambience", -5.0], "far": ["Outside", -5.0],
	"murmur": ["World", -9.0], "tyre": ["World", -5.0], "tyre_rough": ["World", -5.0], "tyre_wet": ["World", -6.0]}
## How much rain a roof lets you hear.
const ROOFS := {"small": 0.8, "room": 1.0, "hall": 0.9, "masjid": 0.65, "stair": 0.35, "cabin": 0.0, "court": 0.3}
## How busy the city is: hour and amount.
const BUSY := [[0.0, 0.24], [4.5, 0.2], [6.5, 0.6], [8.0, 1.0], [10.0, 0.8], [14.0, 0.8], [17.0, 1.0], [19.5, 0.85], [22.5, 0.45], [24.0, 0.24]]
const SMOOTH := ["asphalt", "paving"]
const PASSING := 3  # Vehicles close by whose tyres are heard.
const NEAR := 13.0
const EDGE := 45.0

var sound: Node3D
var amount := {}  # Loop: how much of it is wanted, from 0 to about 1.
var speed := 0.0
var town := 1.0  # How many houses stand around, from 0.12 to 1.
var high := 0.0  # How far above the streets, from 0 to 1.
var crowd := 0.0  # People further off.
var was := Vector3.INF
var counted := Vector3.INF
var passing: Array[Dictionary] = []

func _ready() -> void:
	for id: String in LOOPS:
		amount[id] = 0.0
	for i in PASSING:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 4.0
		p.max_distance = 42.0
		p.volume_db = -60.0
		p.add_to_group("hum")
		add_child(p)
		passing.append({"p": p, "car": {}})

static func busy(hour: float) -> float:
	for i in BUSY.size() - 1:
		if hour <= BUSY[i + 1][0]:
			return lerpf(BUSY[i][1], BUSY[i + 1][1], (hour - BUSY[i][0]) / (BUSY[i + 1][0] - BUSY[i][0]))
	return BUSY[-1][1]

## Called by the soundscape four times a second. `since` is the time that has passed.
func listen(since: float) -> void:
	var place: Node = sound.place
	var p: Vector3 = sound.player.global_position
	var far := p.distance_to(was) / maxf(since, 0.05) if was.is_finite() else 0.0
	was = p
	if far < 110.0:  # More than that is a jump to another place, not a movement.
		speed = lerpf(speed, far, 0.6)
	if p.distance_to(counted) > 8.0:
		counted = p
		var houses := 0
		for b: Dictionary in sound.world.blocks:
			houses += int(absf(b["at"].x - p.x) < 70.0 and absf(b["at"].z - p.z) < 70.0)
		town = clampf(houses / 8.0, 0.12, 1.0)
	var inside: bool = place.room.has_area()
	var cabin: bool = place.kind == "cabin"
	high = 0.0 if inside else smoothstep(4.0, 60.0, p.y)
	_rain(place, inside, cabin)
	_air(place, inside, cabin)
	_tyres(place, p, cabin)
	_people(place, p, inside, cabin)
	amount["far"] = lerpf(0.4, 1.0, busy(PrayerClock.hour)) * lerpf(1.0, 0.5, town) * (1.0 + 0.6 * high)
	_passers(p)

func _rain(place: Node, inside: bool, cabin: bool) -> void:
	var rain: float = sound.rain_now if sound.rain_now > 0.03 else 0.0
	var roof := 0.0
	if inside:
		# In the flats and offices of a tall house there are other floors above.
		roof = 0.35 if place.room.position.x < -400.0 else float(ROOFS[place.kind])
	amount["roof"] = rain * (roof if inside else 0.5 * place.cover)
	amount["metal"] = rain if cabin else 0.0
	amount["brolly"] = rain if not inside and not cabin and place.cover < 0.5 and sound.player.has_method("holds_brolly") and sound.player.holds_brolly() else 0.0

func _air(place: Node, inside: bool, cabin: bool) -> void:
	var rush := smoothstep(6.0, 32.0, speed)
	if inside:
		amount["gust"] = 0.0
	elif cabin:
		amount["gust"] = 0.3 * rush
	else:
		amount["gust"] = minf(1.0, maxf(maxf(rush, high * clampf(sound.wind_now, 0.3, 1.0)), 0.7 if place._mode() == "chute" else 0.0))

func _tyres(place: Node, p: Vector3, cabin: bool) -> void:
	var share: float = {"drive": 1.0, "bus": 0.8, "lift": 0.8, "bike": 0.3}.get(place._mode(), 0.0)
	var roll := smoothstep(0.8, 15.0, speed) * share * (0.65 if cabin else 1.0)
	var smooth: bool = sound.world.ground.at(p) in SMOOTH
	var wet := clampf(sound.wet, 0.0, 1.0)
	amount["tyre"] = roll * (1.0 - 0.5 * wet) if smooth else 0.0
	amount["tyre_wet"] = roll * wet if smooth else 0.0
	amount["tyre_rough"] = 0.0 if smooth else roll

## Who is close by and in the same room makes a murmur. Who is further off belongs to the street.
func _people(place: Node, p: Vector3, inside: bool, cabin: bool) -> void:
	var near := 0.0
	var off := 0.0
	var everyone: Array = place.game.crowd.everyone() if place.game and place.game.crowd else []
	for n: Variant in everyone:  # Somebody may have left since the list was made.
		if not is_instance_valid(n) or not n.visible:
			continue
		var d: float = n.global_position.distance_to(p)
		if d > EDGE:
			continue
		if d < NEAR and place.room_at(n.global_position) == place.room:
			near += 1.0 - 0.6 * d / NEAR
		else:
			off += 1.0 - 0.7 * d / EDGE
	# One or two people on the pavement do not make a crowd.
	amount["murmur"] = 0.0 if cabin else clampf((near - 1.0) / 6.0, 0.0, 1.0) * (0.25 if place.kind == "masjid" else 1.0) * (1.0 if inside else 0.8)
	crowd = clampf((off - 1.5) / 14.0, 0.0, 1.0)

# --- Vehicles that pass ------------------------------------------------------

func _passers(p: Vector3) -> void:
	var close := []
	for c: Dictionary in sound.world.traffic.cars:
		var d: float = c["node"].global_position.distance_to(p)
		if d < 40.0 and float(c["v"]) > 1.0 and not c["rider"]:
			close.append([d, c])
	close.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var wanted := close.slice(0, PASSING).map(func(e: Array) -> Dictionary: return e[1])
	for one in passing:
		var held := -1
		for i in wanted.size():
			if is_same(wanted[i], one["car"]):
				held = i
		if held >= 0:
			wanted.remove_at(held)
		elif one["p"].volume_db < -45.0:
			one["car"] = {}
			one["p"].stop()
		else:
			one["leaves"] = true
			continue
		one["leaves"] = false
	for one in passing:
		if one["car"].is_empty() and not wanted.is_empty():
			one["car"] = wanted.pop_front()
			one["p"].stream = sound.loops["tyre_wet" if sound.wet > 0.4 else "tyre"].stream
			one["p"].global_position = one["car"]["node"].global_position
			one["p"].play(randf() * one["p"].stream.get_length())

func _process(delta: float) -> void:
	for one in passing:
		var c: Dictionary = one["car"]
		if c.is_empty():
			continue
		var p: AudioStreamPlayer3D = one["p"]
		var there := is_instance_valid(c["node"])
		if there:
			p.global_position = c["node"].global_position
			p.pitch_scale = clampf(0.8 + float(c["v"]) * 0.025, 0.7, 1.3)
		var goal := -60.0 if not there or one.get("leaves", false) else linear_to_db(clampf(float(c["v"]) / 11.0, 0.01, 1.0)) - 1.0
		p.volume_db = lerpf(p.volume_db, goal, minf(1.0, delta * 3.0))
	for id: String in ["tyre", "tyre_rough", "tyre_wet"]:
		sound.loops[id].pitch_scale = lerpf(sound.loops[id].pitch_scale, 0.8 + clampf(speed, 0.0, 30.0) * 0.016, minf(1.0, delta * 3.0))
