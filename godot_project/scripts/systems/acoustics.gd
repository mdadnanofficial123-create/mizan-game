extends Node
## How a place sounds. Four times a second it feels what stands around the player: which room this is and how large, or
## how close the walls of the street are and whether something lies overhead. From that come the echo, the tone and how
## much of the city is heard. Everything moves slowly from one place to the next. soundscape.gd owns one of these.

const EVERY := 0.25
const FAR := 24.0  # How far the walls of a street are felt.
## Echo: how much, how large, how dull. `slap` is one clear answer from a wall, in dB. `tone` is how bright the
## sounds of the city still are, `loss` how many dB of them stay outside.
const PLACES := {
	"field": {"wet": 0.0, "size": 0.2, "damp": 0.9, "slap": -60.0, "tone": 15000.0, "loss": 0.0},
	"street": {"wet": 0.07, "size": 0.42, "damp": 0.75, "slap": -21.0, "tone": 11000.0, "loss": 0.0},
	"under": {"wet": 0.17, "size": 0.62, "damp": 0.6, "slap": -17.0, "tone": 5200.0, "loss": 2.0},
	"court": {"wet": 0.10, "size": 0.45, "damp": 0.7, "slap": -24.0, "tone": 4200.0, "loss": 5.0},
	"small": {"wet": 0.09, "size": 0.22, "damp": 0.8, "slap": -60.0, "tone": 750.0, "loss": 10.0},
	"room": {"wet": 0.13, "size": 0.40, "damp": 0.75, "slap": -60.0, "tone": 850.0, "loss": 9.0},
	"hall": {"wet": 0.20, "size": 0.66, "damp": 0.65, "slap": -34.0, "tone": 900.0, "loss": 9.0},
	"masjid": {"wet": 0.27, "size": 0.78, "damp": 0.6, "slap": -30.0, "tone": 700.0, "loss": 11.0},
	"stair": {"wet": 0.29, "size": 0.58, "damp": 0.45, "slap": -26.0, "tone": 600.0, "loss": 13.0},
	"cabin": {"wet": 0.02, "size": 0.12, "damp": 0.95, "slap": -60.0, "tone": 1300.0, "loss": 6.0},
}

var game: Node3D  # The running city. Null in the menu and at birth: then nothing is felt.
var player: Node3D
var world: Node3D
var kind := "room"  # The place that is nearest to what is heard now.
var room := Rect2()  # The room the player is in, without size when outside.
var narrow := 0.0  # How close the walls stand on both sides, from 0 to 1.
var cover := 0.0  # How much lies overhead outside, from 0 to 1.
var goal: Dictionary = PLACES["room"].duplicate()
var now: Dictionary = PLACES["room"].duplicate()
var wait := 0.0
var turn := 0

static func make_buses() -> void:
	# What is outside passes a wall first, then goes on to the volume the player has chosen for the city.
	AudioServer.add_bus()
	var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, "Outside")
	AudioServer.set_bus_send(i, "Ambience")
	var wall := AudioEffectLowPassFilter.new()
	wall.cutoff_hz = 850.0
	AudioServer.add_bus_effect(i, wall)
	for id: String in ["World", "Steps"]:
		i = AudioServer.get_bus_index(id)
		var echo := AudioEffectReverb.new()
		echo.dry = 1.0
		echo.wet = 0.0
		echo.hipass = 0.12
		echo.predelay_msec = 22.0
		echo.predelay_feedback = 0.15
		AudioServer.add_bus_effect(i, echo)
		var slap := AudioEffectDelay.new()
		slap.tap1_delay_ms = 95.0
		slap.tap1_level_db = -60.0
		slap.tap1_pan = 0.3
		slap.tap2_active = true
		slap.tap2_delay_ms = 140.0
		slap.tap2_level_db = -60.0
		slap.tap2_pan = -0.3
		AudioServer.add_bus_effect(i, slap)

static func effect(bus: String, i: int) -> AudioEffect:
	return AudioServer.get_bus_effect(AudioServer.get_bus_index(bus), i)

func _process(delta: float) -> void:
	wait -= delta
	if wait <= 0.0:
		wait = EVERY
		if is_instance_valid(player) and world:
			feel()
	var k := minf(1.0, delta * 2.6)
	for id: String in now:
		now[id] = lerpf(now[id], goal[id], k)
	_tune()

func _tune() -> void:
	(effect("Outside", 0) as AudioEffectLowPassFilter).cutoff_hz = now["tone"]
	for bus: String in ["World", "Steps"]:
		var echo: AudioEffectReverb = effect(bus, 0)
		echo.wet = now["wet"]
		echo.room_size = now["size"]
		echo.damping = now["damp"]
		var slap: AudioEffectDelay = effect(bus, 1)
		slap.tap1_level_db = now["slap"]
		slap.tap2_level_db = maxf(now["slap"] - 5.0, -60.0)

# --- Which place this is -----------------------------------------------------

func feel() -> void:
	var p := player.global_position
	room = room_at(p)
	if _cabin():
		kind = "cabin"
		goal = PLACES["cabin"].duplicate()
	elif room.has_area() and not _on_roof(p):
		kind = room_kind(room)
		goal = PLACES[kind].duplicate()
	else:
		room = Rect2()
		_look_around(p)
		goal = mix(mix(PLACES["field"], PLACES["street"], narrow), PLACES["under"], cover)
		kind = "under" if cover > 0.5 else ("street" if narrow > 0.4 else "field")

static func mix(a: Dictionary, b: Dictionary, k: float) -> Dictionary:
	var out := {}
	for id: String in a:
		out[id] = lerpf(a[id], b[id], k)
	return out

## The smallest room around this point, or one without size.
func room_at(p: Vector3) -> Rect2:
	var best := Rect2()
	var at := Vector2(p.x, p.z)
	for r: Rect2 in world.rooms:
		if r.has_point(at) and (not best.has_area() or r.get_area() < best.get_area()):
			best = r
	return best

func room_kind(r: Rect2) -> String:
	for id: String in world.halls:
		var at: Vector3 = world.halls[id]["in"]
		if r.has_point(Vector2(at.x, at.z)):
			return {"stair": "stair", "tower": "hall", "court": "court"}.get(id, "room")
	if r.has_point(world.landmarks["masjid"]):
		return "masjid"
	return "small" if r.get_area() < 60.0 else ("room" if r.get_area() < 170.0 else "hall")

## Behind the windows of a car, a bus, a train or an aircraft.
func _cabin() -> bool:
	var mode := _mode()
	return mode in ["bus", "lift", "train", "fly", "pilot"] or (mode == "drive" and not game.rides.car.open_air())

func _mode() -> String:
	return game.rides.mode if game and "rides" in game and game.rides else ""

## On top of a house, not in it.
func _on_roof(p: Vector3) -> bool:
	return p.y > 2.6 and not _ray(p + Vector3(0, 1.5, 0), Vector3(0, 9.0, 0)) < 1.0

## Three feelers go up at every look, and four of eight go round, so that a whole look takes half a second.
func _look_around(p: Vector3) -> void:
	var head := p + Vector3(0, 1.7, 0)
	var over := 0.0
	for side: float in [-0.9, 0.0, 0.9]:
		over += float(_ray(head + Vector3(side, 0, side * 0.5), Vector3(0, 9.0, 0)) < 1.0) / 3.0
	cover = over if over > 0.5 else 0.0
	turn = (turn + 1) % 2
	var close := 0.0
	for i in 2:
		var way := Vector3.RIGHT.rotated(Vector3.UP, (turn + i * 2) * PI / 4.0) * FAR
		var both := (_ray(head, way) + _ray(head, -way)) * FAR
		close = maxf(close, 1.0 - clampf((both - 7.0) / 21.0, 0.0, 1.0))
	narrow = maxf(close, narrow - 0.5) if close < narrow else close

## How far something solid is along the way, from 0 to 1. People and vehicles do not count.
func _ray(from: Vector3, way: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(from, from + way, 1)
	var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or not hit["collider"] is StaticBody3D or hit["collider"] is AnimatableBody3D:
		return 1.0
	return from.distance_to(hit["position"]) / way.length()
