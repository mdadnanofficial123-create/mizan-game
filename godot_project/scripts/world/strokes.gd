extends RefCounted
## Movements that go round: swimming, treading water, climbing a ladder, pedalling. Each is a list of
## [seconds, pose] for moves.gd, which turns them into clips. Add a new one by adding it to IDS and frames().

const IDS := ["crawl", "breaststroke", "tread", "climb", "pedal", "moto"]
const STEPS := 24
const RUNG := 0.32  # Metres between the rungs of a ladder.

static func frames(id: String, tall: float, saddle: float) -> Array:
	var out := []
	var time: float = {"crawl": 1.5, "breaststroke": 1.9, "tread": 1.7, "climb": 1.0, "pedal": 1.0, "moto": 2.4}[id]
	for i in STEPS + 1:
		var k := float(i % STEPS) / STEPS
		var p: Dictionary
		match id:
			"crawl": p = _crawl(k)
			"breaststroke": p = _breast(k)
			"tread": p = _tread(k)
			"climb": p = _climb(k, tall)
			"pedal": p = _pedal(k, tall, saddle)
			_: p = _moto(k)
		out.append([time * i / STEPS, p])
	return out

## The body lies face down: up along the body is ahead, and forward of the chest is down into the water.
static func _crawl(k: float) -> Dictionary:
	var p := {"spine": Vector3(-6, 20.0 * cos(TAU * k), 0), "pelvis": Vector3(0, 9.0 * cos(TAU * k), 0)}
	# The face turns to the side to breathe once in a cycle.
	var breath := maxf(0.0, sin(TAU * (k + 0.05)))
	p["head"] = Vector3(-14, -20.0 * cos(TAU * k) - 52.0 * breath * breath, 0)
	for s: String in ["_l", "_r"]:
		var m := 1.0 if s == "_l" else -1.0
		var u := fposmod(k + (0.0 if s == "_l" else 0.5), 1.0)
		# Slow reach and pull under water, quick way back over it.
		var a := TAU * (0.5 * u / 0.58 if u < 0.58 else 0.5 + 0.5 * (u - 0.58) / 0.42)
		var over := maxf(0.0, -sin(a))
		var bend := 0.95 * absf(sin(a))
		p["arm" + s] = {"up": Vector3(m * (0.14 + 0.62 * over), cos(a), sin(a) * (1.0 if sin(a) > 0.0 else 0.72)), "fore": Vector3(m * (0.05 - 0.12 * maxf(0.0, sin(a)) + 0.2 * over), cos(a - bend * (1.0 if sin(a) > 0.0 else -0.9)), sin(a - bend * (1.0 if sin(a) > 0.0 else -0.9))), "curl": 0.08}
		var kick := TAU * 3.0 * k + (0.0 if s == "_l" else PI)
		p["leg" + s] = {"thigh": Vector3(m * 0.05, -1, 0.05 + 0.17 * sin(kick)), "shin": Vector3(m * 0.02, -1, -0.10 + 0.17 * sin(kick - 0.9)), "foot": Vector3(-m * 0.12, -1, 0.12 + 0.15 * sin(kick - 1.4)), "top": Vector3(0, 0.2, 1)}
	return p

static func _ease(a: float, b: float, x: float) -> float:
	return smoothstep(a, b, x)

## Glide, pull with both arms, lift the head, draw the feet up, kick.
static func _breast(k: float) -> Dictionary:
	var pull := _ease(0.12, 0.42, k) * (1.0 - _ease(0.52, 0.78, k))
	var tuck := _ease(0.38, 0.62, k) * (1.0 - _ease(0.64, 0.80, k))
	var wide := _ease(0.60, 0.70, k) * (1.0 - _ease(0.74, 0.88, k))
	var rise := _ease(0.25, 0.48, k) * (1.0 - _ease(0.55, 0.8, k))
	var out := pull * (1.0 - _ease(0.36, 0.52, k))
	return {"pelvis": Vector3(4.0 * tuck, 0, 0), "spine": Vector3(-6 - 16.0 * rise, 0, 0), "head": Vector3(-10 - 26.0 * rise + 16.0 * (1.0 - rise), 0, 0),
		"arm": {"up": Vector3(0.16 + 0.75 * out + 0.12 * pull, 1.0 - 1.15 * pull, 0.15 + 0.5 * pull), "fore": Vector3(-0.06 + 0.5 * out - 0.55 * (pull - out), 1.0 - 0.45 * pull, 0.1 + 0.65 * pull), "curl": 0.06},
		"leg": {"thigh": Vector3(0.06 + 0.42 * tuck + 0.2 * wide, -1.0 + 0.45 * tuck, 0.04 + 0.62 * tuck), "shin": Vector3(0.02 - 0.05 * tuck + 0.55 * wide, -1.0 + 0.55 * tuck, -0.06 - 0.95 * tuck), "foot": Vector3(0.1 + 0.9 * maxf(tuck, wide), -1.0 + 0.7 * maxf(tuck, wide), 0.1 + 0.2 * tuck), "top": Vector3(0, 0.2, 1)}}

## Upright on the spot: hands sweep in and out just under the surface, legs turn like an egg beater.
static func _tread(k: float) -> Dictionary:
	var p := {"spine": Vector3(5, 0, 0), "head": Vector3(-9, 0, 0)}
	for s: String in ["_l", "_r"]:
		var m := 1.0 if s == "_l" else -1.0
		var a := TAU * k * 1.0
		var out := 0.5 - 0.5 * cos(a * 2.0)
		p["arm" + s] = {"from": "chest", "to": Vector3(m * (0.11 + 0.14 * out), -0.035 + 0.012 * sin(a * 2.0), 0.19 - 0.05 * out), "elbow": Vector3(m * 0.8, -1, -0.3), "hand": Vector3(m * (0.1 + 0.5 * out), 0.0, 1), "palm": Vector3(m * 0.35 * sin(a * 2.0), -1, 0), "curl": 0.1}
		var b := a + (0.0 if s == "_l" else PI)
		p["leg" + s] = {"thigh": Vector3(m * (0.34 + 0.1 * sin(b)), -0.72, 0.62 + 0.12 * cos(b)), "shin": Vector3(m * 0.34 * sin(b), -1, -0.30 + 0.42 * cos(b)), "foot": Vector3(m * 0.35, -0.5, 0.7)}
	return p

## One turn is two rungs for each hand and foot. What holds on stays where it is while the body rises.
static func _climb(k: float, tall: float) -> Dictionary:
	var reach := RUNG * 2.0 / tall
	var p := {"pelvis": Vector3(5, 0, 0), "spine": Vector3(3, 0, 5.0 * sin(TAU * k)), "head": Vector3(-16, 0, 0), "dip": Vector3(0.012 * sin(TAU * k), 0, -0.012)}
	for s: String in ["_l", "_r"]:
		var m := 1.0 if s == "_l" else -1.0
		for part: String in ["arm", "leg"]:
			# The hand of one side moves with the foot of the other.
			var u := fposmod(k + (0.0 if (s == "_l") == (part == "arm") else 0.5), 1.0)
			var hold := 0.62
			var y := 0.0
			var back := 0.0
			if u < hold:
				y = 0.5 - u / hold
			else:
				var x := (u - hold) / (1.0 - hold)
				y = -0.5 + smoothstep(0.0, 1.0, x)
				back = sin(PI * x)
			y *= reach * hold
			if part == "arm":
				p["arm" + s] = {"from": "chest", "to": Vector3(m * 0.115, 0.115 + y, 0.215 - 0.05 * back), "elbow": Vector3(m * 0.7, -1, -0.2), "hand": Vector3(0, 1, 0.35), "palm": Vector3(0, -0.3, 1), "curl": 1.0 - 0.6 * back}
			else:
				p["leg" + s] = {"to": Vector3(m * 0.065, 0.195 + y, 0.150 - 0.07 * back), "knee": Vector3(m * 0.45, 0.2, 1), "foot": Vector3(m * 0.1, -0.12, 1)}
	return p

## Feet stay on the pedals and hands on the bar of the bicycle built in rides.gd.
static func _pedal(k: float, tall: float, size: float) -> Dictionary:
	var u := size / tall
	var p := {"hips": Vector3(0.006 * sin(TAU * k), 0.655 * u, -0.17 * u), "pelvis": Vector3(16, 0, 2.0 * sin(TAU * k)), "spine": Vector3(16, 0, 0), "head": Vector3(-26, 0, 0)}
	for s: String in ["_l", "_r"]:
		var m := 1.0 if s == "_l" else -1.0
		# The left pedal hangs down when the crank has not turned.
		var a := TAU * k + (0.0 if s == "_l" else PI)
		var at := Vector3(m * 0.095, 0.26 - 0.09 * cos(a), -0.06 - 0.09 * sin(a)) * u
		var tip := 0.22 * sin(a)
		p["leg" + s] = {"to": at + Vector3(0, 0.052, -0.052 - 0.01 * tip), "knee": Vector3(m * 0.16, 0.25, 1), "foot": Vector3(m * 0.04, -0.28 - tip, 1)}
		p["arm" + s] = {"to": Vector3(m * 0.20, 0.735, 0.215) * u + Vector3(0, 0.012, -0.035), "elbow": Vector3(m * 0.9, -0.7, -0.4), "hand": Vector3(-m * 0.05, -0.25, 1), "palm": Vector3(0, -1, -0.2), "curl": 0.85}
	return p

static func _moto(k: float) -> Dictionary:
	var sway := 0.4 * sin(TAU * k)
	return {"hips": Vector3(0, 0.468, -0.02), "pelvis": Vector3(10, 0, sway), "spine": Vector3(12, 0, 0), "head": Vector3(-18, 0, 0),
		"leg": {"to": Vector3(0.115, 0.185, -0.03), "knee": Vector3(0.35, 0.3, 1), "foot": Vector3(0.12, -0.12, 1)},
		"arm": {"to": Vector3(0.18, 0.585, 0.285), "elbow": Vector3(1, -0.3, -0.3), "hand": Vector3(-0.1, -0.1, 1), "palm": Vector3(0, -1, -0.15), "curl": 0.9}}
