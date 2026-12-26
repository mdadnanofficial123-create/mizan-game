extends RefCounted
## Detailed equipment for public rooms: gym, hospital, butcher, police station, halls and shops.
## Every function draws one piece round the given node. Use them through Joinery.stamp, so that each is built once.
## A stamp key that starts with "open " gets no collision of its own.

const Kit := preload("res://scripts/world/kit.gd")
const J := preload("res://scripts/world/joinery.gd")

const IRON := Color("2a2e33")
const CHROME := Color("c9ced2")
const RED := Color("b03329")

## A square steel tube with welded feet and a rubber cap.
static func _post(n: Node3D, at: Vector3, high: float, wide := 0.06, c := IRON) -> void:
	J._box(n, Vector3(wide, high, wide), at + Vector3(0, high / 2.0, 0), c, 0.4, 0)
	J._box(n, Vector3(wide * 1.9, 0.012, wide * 1.9), at + Vector3(0, 0.006, 0), c.lightened(0.08), 0.4, 0)
	J._box(n, Vector3(wide * 1.08, 0.012, wide * 1.08), at + Vector3(0, high, 0), Color("17191c"), 0.8, 0)

static func _bolt(n: Node3D, at: Vector3, r := 0.009) -> void:
	Kit.blob(n, at, Vector3(r, r, r), Kit.mat(CHROME, 0.25), 8)

# --- Gym ---------------------------------------------------------------------

## A long bar with knurled grips, sleeves, collars and plates with a raised rim.
static func barbell(n: Node3D, p: Vector3, long: float, plates: int) -> void:
	J._rod(n, p - Vector3(long / 2.0 - 0.34, 0, 0), p + Vector3(long / 2.0 - 0.34, 0, 0), 0.014, CHROME, 0.2)
	for s: float in [-1.0, 1.0]:
		J._rod(n, p + Vector3(s * 0.16, 0, 0), p + Vector3(s * 0.46, 0, 0), 0.0152, CHROME.darkened(0.25), 0.6)
		J._rod(n, p + Vector3(s * (long / 2.0 - 0.34), 0, 0), p + Vector3(s * long / 2.0, 0, 0), 0.024, CHROME, 0.18)
		J._rod(n, p + Vector3(s * (long / 2.0 - 0.36), 0, 0), p + Vector3(s * (long / 2.0 - 0.34), 0, 0), 0.036, CHROME, 0.2)
		for i in plates:
			var r := 0.215 - i * 0.035
			var tone: Color = [Color("23262b"), Color("a63229"), Color("2f5880")][i % 3]
			var at := p + Vector3(s * (long / 2.0 - 0.31 + i * 0.045), 0, 0)
			J._turned(n, [Vector2(0.026, -0.016), Vector2(0.055, -0.018), Vector2(0.06, -0.008), Vector2(r * 0.80, -0.008), Vector2(r * 0.85, -0.019), Vector2(r * 0.98, -0.019), Vector2(r, -0.012), Vector2(r, 0.012), Vector2(r * 0.98, 0.019), Vector2(r * 0.85, 0.019), Vector2(r * 0.80, 0.008), Vector2(0.06, 0.008), Vector2(0.055, 0.018), Vector2(0.026, 0.016)], at, tone, 0.5, 30).rotation.z = PI / 2.0
		J._rod(n, p + Vector3(s * (long / 2.0 - 0.28 + plates * 0.045), 0, 0), p + Vector3(s * (long / 2.0 - 0.25 + plates * 0.045), 0, 0), 0.034, IRON, 0.4)

## Six-sided heads on a grip that swells in the middle.
static func dumbbell(n: Node3D, p: Vector3, r: float) -> void:
	J._turned(n, [Vector2(0.012, -0.075), Vector2(0.0155, 0), Vector2(0.012, 0.075)], p, CHROME, 0.3, 14).rotation.x = PI / 2.0
	for s: float in [-1.0, 1.0]:
		J._turned(n, [Vector2(0, -0.036), Vector2(r * 0.82, -0.036), Vector2(r, -0.024), Vector2(r, 0.024), Vector2(r * 0.82, 0.036), Vector2(0, 0.036)], p + Vector3(0, 0, s * 0.105), Color("23262b"), 0.65, 6).rotation.x = PI / 2.0
		J._turned(n, [Vector2(0, 0), Vector2(r * 0.45, 0), Vector2(r * 0.42, 0.003), Vector2(0, 0.003)], p + Vector3(0, 0, s * 0.141), CHROME, 0.4, 16).rotation.x = s * PI / 2.0

## A bench under a rack, with the bar resting in its hooks. The lifter's head is at -Z.
static func bench_press(n: Node3D) -> void:
	J.cushion(n, Vector3(0.31, 0.085, 1.28), Vector3(0, 0.42, 0), RED, 0.42)
	J._box(n, Vector3(0.27, 0.016, 1.2), Vector3(0, 0.37, 0), IRON, 0.4, 0)
	J._box(n, Vector3(0.07, 0.06, 1.12), Vector3(0, 0.335, 0), IRON, 0.4, 0)
	J._box(n, Vector3(0.07, 0.32, 0.07), Vector3(0, 0.16, 0.46), IRON, 0.4, 0)
	J._box(n, Vector3(0.56, 0.05, 0.07), Vector3(0, 0.03, 0.46), IRON, 0.4, 0)
	J._box(n, Vector3(1.1, 0.06, 0.06), Vector3(0, 0.20, -0.62), IRON, 0.4, 0)
	J._box(n, Vector3(0.07, 0.2, 0.07), Vector3(0, 0.27, -0.5), IRON, 0.4, 0)
	for s: float in [-1.0, 1.0]:
		_post(n, Vector3(s * 0.52, 0.0, -0.62), 1.08)
		J._box(n, Vector3(0.06, 0.045, 0.62), Vector3(s * 0.52, 0.025, -0.62), IRON, 0.4, 0)
		J._box(n, Vector3(0.05, 0.02, 0.09), Vector3(s * 0.52, 1.0, -0.565), CHROME, 0.25, 0)
		J._box(n, Vector3(0.05, 0.06, 0.012), Vector3(s * 0.52, 1.025, -0.52), CHROME, 0.25, 0)
		for k in 5:
			J._rod(n, Vector3(s * 0.52, 0.55 + k * 0.08, -0.5885), Vector3(s * 0.52, 0.55 + k * 0.08, -0.5870), 0.010, Color("0e0f11"), 0.9)
		J._box(n, Vector3(0.05, 0.05, 0.02), Vector3(s * 0.24, 0.03, 0.46), Color("17191c"), 0.9, 0)
		_bolt(n, Vector3(s * 0.52, 0.2, -0.585))
	barbell(n, Vector3(0, 1.03, -0.57), 1.9, 2)

## A cage of four posts with holes, safety arms, a grip bar on top and a loaded bar in front.
static func squat_rack(n: Node3D) -> void:
	for x: float in [-0.6, 0.6]:
		for z: float in [-0.5, 0.5]:
			_post(n, Vector3(x, 0.03, z), 2.28, 0.07)
			for k in 12:
				J._rod(n, Vector3(x, 0.45 + k * 0.14, z + 0.0355), Vector3(x, 0.45 + k * 0.14, z + 0.0365), 0.011, Color("0e0f11"), 0.9)
		for y: float in [0.09, 2.26]:
			J._box(n, Vector3(0.06, 0.06, 0.94), Vector3(x, y, 0), IRON, 0.4, 0)
		J._box(n, Vector3(0.05, 0.05, 1.02), Vector3(x, 0.82, 0), RED, 0.45, 0)
		J._box(n, Vector3(0.06, 0.025, 0.12), Vector3(x, 1.35, 0.58), CHROME, 0.25, 0)
		J._box(n, Vector3(0.06, 0.08, 0.014), Vector3(x, 1.385, 0.635), CHROME, 0.25, 0)
		for i in 3:  # Spare plates on pegs at the back.
			J._turned(n, [Vector2(0.02, -0.018), Vector2(0.17, -0.018), Vector2(0.18, 0), Vector2(0.17, 0.018), Vector2(0.02, 0.018)], Vector3(x + signf(x) * (0.07 + i * 0.04), 0.62, -0.5), [Color("23262b"), Color("2f5880"), Color("23262b")][i], 0.5, 26).rotation.z = PI / 2.0
		J._rod(n, Vector3(x, 0.62, -0.5), Vector3(x + signf(x) * 0.26, 0.62, -0.5), 0.02, CHROME, 0.2)
	J._box(n, Vector3(1.14, 0.06, 0.06), Vector3(0, 2.26, -0.5), IRON, 0.4, 0)
	J._box(n, Vector3(1.14, 0.06, 0.06), Vector3(0, 0.09, -0.5), IRON, 0.4, 0)
	J._rod(n, Vector3(-0.6, 2.26, 0.5), Vector3(0.6, 2.26, 0.5), 0.018, CHROME, 0.2)
	barbell(n, Vector3(0, 1.38, 0.58), 2.0, 3)

## The runner looks to +Z. The belt is 0.185 m high.
static func treadmill(n: Node3D) -> void:
	J.cushion(n, Vector3(0.76, 0.13, 1.66), Vector3(0, 0.095, 0), IRON, 0.45, 0)
	J._box(n, Vector3(0.50, 0.02, 1.58), Vector3(0, 0.168, 0), Color("17191c"), 0.95, 0)
	for i in 9:
		J._box(n, Vector3(0.50, 0.0015, 0.008), Vector3(0, 0.179, -0.7 + i * 0.17), Color("2e3238"), 0.95, 0)
	for z: float in [-0.8, 0.79]:
		J._rod(n, Vector3(-0.27, 0.14, z), Vector3(0.27, 0.14, z), 0.036, CHROME, 0.35)
	J.cushion(n, Vector3(0.72, 0.16, 0.36), Vector3(0, 0.22, 0.74), IRON.lightened(0.07), 0.42, 0)
	for s: float in [-1.0, 1.0]:
		J._box(n, Vector3(0.09, 0.02, 1.44), Vector3(s * 0.31, 0.168, -0.08), Color("6d757a"), 0.5, 0)
		J._rod(n, Vector3(s * 0.35, 0.12, 0.72), Vector3(s * 0.33, 1.12, 0.86), 0.032, CHROME, 0.25)
		J._rod(n, Vector3(s * 0.335, 0.98, 0.84), Vector3(s * 0.33, 0.96, 0.30), 0.021, IRON, 0.7)
		J._rod(n, Vector3(s * 0.33, 0.96, 0.30), Vector3(s * 0.33, 0.90, 0.25), 0.021, IRON, 0.7)
		J._rod(n, Vector3(s * 0.332, 0.965, 0.34), Vector3(s * 0.332, 0.973, 0.62), 0.025, Color("17191c"), 0.95)
		J._turned(n, [Vector2(0.045, 0), Vector2(0.042, 0.08), Vector2(0.036, 0.08), Vector2(0, 0.01)], Vector3(s * 0.25, 1.09, 0.72), Color("17191c"), 0.6, 16)
	var top := J._node(n, Vector3(0, 1.2, 0.84))
	top.rotation.x = 0.5
	J.cushion(top, Vector3(0.74, 0.34, 0.07), Vector3.ZERO, Color("22252a"), 0.42, 0)
	Kit.box(top, Vector3(0.34, 0.17, 0.006), Vector3(0, 0.04, -0.037), Kit.mat(Color("58c08a"), 0.3, false, 0.7))
	J._box(top, Vector3(0.38, 0.21, 0.004), Vector3(0, 0.04, -0.034), Color("0e0f11"), 0.2, 0)
	for i in 5:
		Kit.blob(top, Vector3(-0.12 + i * 0.06, -0.105, -0.036), Vector3(0.017, 0.017, 0.007), Kit.mat([Color("3f9a5c"), Color("c9ced2"), Color("b03329"), Color("c9ced2"), Color("c9ced2")][i], 0.4), 10)
	Kit.blob(n, Vector3(0, 0.98, 0.79), Vector3(0.022, 0.03, 0.018), Kit.mat(RED, 0.4), 10)

## Two posts 1.5 m apart along Z with a bar at 2.42 m, braces and grips.
static func pullup(n: Node3D) -> void:
	for s: float in [-1.0, 1.0]:
		var z := s * 0.75
		_post(n, Vector3(0, 0.03, z), 2.44, 0.08)
		J._box(n, Vector3(1.0, 0.06, 0.08), Vector3(0, 0.06, z), IRON, 0.4, 0)
		for x: float in [-1.0, 1.0]:
			J._rod(n, Vector3(x * 0.42, 0.09, z), Vector3(0, 0.62, z), 0.018, IRON)
			J._box(n, Vector3(0.05, 0.05, 0.1), Vector3(x * 0.49, 0.05, z), Color("17191c"), 0.9, 0)
		_bolt(n, Vector3(0.045, 2.42, z))
		J._rod(n, Vector3(0, 2.42, s * 0.26), Vector3(0, 2.42, s * 0.52), 0.024, Color("17191c"), 0.95)
	J._rod(n, Vector3(0, 2.42, -0.75), Vector3(0, 2.42, 0.75), 0.018, CHROME, 0.2)

## Two sloping shelves of hexagon weights, light to heavy.
static func weights(n: Node3D) -> void:
	for y in 2:
		for e: float in [-0.075, 0.075]:
			J._box(n, Vector3(3.6, 0.045, 0.06), Vector3(0, 0.40 + y * 0.42, e), IRON, 0.4, 0)
		J._box(n, Vector3(3.6, 0.05, 0.012), Vector3(0, 0.40 + y * 0.42, 0.18), RED, 0.4, 0)
		for i in 9:
			dumbbell(n, Vector3(-1.6 + i * 0.4, 0.475 + y * 0.42 + 0.004 * i, 0), 0.05 + 0.004 * i)
	for x: float in [-1.72, 0.0, 1.72]:
		_post(n, Vector3(x, 0, -0.12), 0.98)
		J._box(n, Vector3(0.06, 0.05, 0.44), Vector3(x, 0.03, 0.0), IRON, 0.4, 0)
		for y in 2:
			J._box(n, Vector3(0.05, 0.04, 0.32), Vector3(x, 0.36 + y * 0.42, 0.02), IRON, 0.4, 0)

static func cooler(n: Node3D) -> void:
	J._box(n, Vector3(0.34, 0.98, 0.36), Vector3(0, 0.51, 0), Color("eceeec"), 0.4, 0)
	for x: float in [-0.165, 0.165]:
		J._rod(n, Vector3(x, 0.03, 0.172), Vector3(x, 1.0, 0.172), 0.014, Color("d5d9d9"))
	J._box(n, Vector3(0.30, 0.34, 0.008), Vector3(0, 0.36, 0.182), Color("d5d9d9"), 0.4, 0)
	J._box(n, Vector3(0.24, 0.24, 0.01), Vector3(0, 0.80, 0.187), Color("3b4046"), 0.4, 0)
	for s: float in [-1.0, 1.0]:
		J._rod(n, Vector3(s * 0.055, 0.86, 0.18), Vector3(s * 0.055, 0.86, 0.235), 0.013, CHROME, 0.3)
		J._rod(n, Vector3(s * 0.055, 0.86, 0.23), Vector3(s * 0.055, 0.82, 0.235), 0.010, CHROME, 0.3)
		J._box(n, Vector3(0.03, 0.012, 0.04), Vector3(s * 0.055, 0.882, 0.225), Color("33608c") if s < 0.0 else Color("b03329"), 0.4, 0)
	J._box(n, Vector3(0.22, 0.012, 0.08), Vector3(0, 0.69, 0.21), CHROME, 0.4, 0)
	J._turned(n, [Vector2(0.06, 0), Vector2(0.135, 0.04), Vector2(0.14, 0.10), Vector2(0.132, 0.12), Vector2(0.14, 0.14), Vector2(0.14, 0.24), Vector2(0.132, 0.26), Vector2(0.14, 0.28), Vector2(0.135, 0.36), Vector2(0.10, 0.39), Vector2(0, 0.39)], Vector3(0, 1.0, 0), Color("8fc7dd"), 0.1, 28)
	for i in 5:
		J._turned(n, [Vector2(0.026, 0), Vector2(0.034, 0.08), Vector2(0.032, 0.08), Vector2(0, 0.01)], Vector3(0.24, 0.78 + i * 0.018, 0.0), Color("f7f6f1"), 0.7, 14)
	J._rod(n, Vector3(0.24, 0.72, 0), Vector3(0.24, 0.79, 0), 0.036, CHROME, 0.4)

## A steel locker with a vent, a number plate and a latch. Its door looks to +Z.
static func locker(n: Node3D, c: Color) -> void:
	J._box(n, Vector3(0.505, 1.84, 0.47), Vector3(0, 0.98, -0.01), c.darkened(0.12), 0.5, 0)
	J._box(n, Vector3(0.49, 0.06, 0.42), Vector3(0, 0.03, 0), IRON, 0.6, 0)
	J._box(n, Vector3(0.46, 1.78, 0.018), Vector3(0, 0.98, 0.235), c, 0.45, 0)
	for y: float in [1.62, 0.36]:
		for i in 5:
			J._box(n, Vector3(0.24, 0.010, 0.010), Vector3(0, y + i * 0.03, 0.247), c.darkened(0.45), 0.6, 0).rotation.x = 0.5
	J._box(n, Vector3(0.10, 0.045, 0.004), Vector3(0, 1.5, 0.246), Color("f1eee6"), 0.5, 0)
	J._box(n, Vector3(0.05, 0.16, 0.008), Vector3(0.17, 1.0, 0.247), CHROME, 0.3, 0)
	J._box(n, Vector3(0.022, 0.07, 0.022), Vector3(0.17, 1.0, 0.262), CHROME.darkened(0.2), 0.3, 0)
	for y: float in [0.3, 1.66]:
		J._rod(n, Vector3(-0.232, y - 0.05, 0.245), Vector3(-0.232, y + 0.05, 0.245), 0.008, CHROME)

static func plank_bench(n: Node3D, long := 1.6) -> void:
	for i in 4:
		J._wood(n, Vector3(long, 0.032, 0.085), Vector3(0, 0.455, -0.147 + i * 0.098), J.OAK)
	for x: float in [-1.0, 1.0]:
		var at := x * (long / 2.0 - 0.22)
		for z: float in [-0.13, 0.13]:
			J._box(n, Vector3(0.045, 0.43, 0.045), Vector3(at, 0.215, z), IRON, 0.4, 0)
			J._box(n, Vector3(0.06, 0.015, 0.06), Vector3(at, 0.008, z), Color("17191c"), 0.9, 0)
		J._box(n, Vector3(0.045, 0.035, 0.34), Vector3(at, 0.42, 0), IRON, 0.4, 0)
	J._box(n, Vector3(long - 0.44, 0.035, 0.035), Vector3(0, 0.17, 0), IRON, 0.4, 0)

## What stands at one corner of a ring: the post, a padded turnbuckle at each rope and its cover. Faces the middle at -Z.
static func ring_post(n: Node3D, pad: Color) -> void:
	J._turned(n, [Vector2(0.09, 0), Vector2(0.09, 0.03), Vector2(0.058, 0.05), Vector2(0.058, 1.44), Vector2(0.045, 1.48), Vector2(0, 1.49)], Vector3.ZERO, IRON, 0.35, 20)
	for y: float in [0.55, 0.92, 1.3]:
		J._rod(n, Vector3(0, y, 0), Vector3(0, y, -0.13), 0.018, CHROME, 0.25)
		J.cushion(n, Vector3(0.2, 0.2, 0.11), Vector3(0, y, -0.17), pad, 0.36)

# --- Hospital ----------------------------------------------------------------

static func round_stool(n: Node3D) -> void:
	for i in 5:
		var a := TAU * i / 5.0
		J._rod(n, Vector3(0, 0.09, 0), Vector3(cos(a) * 0.23, 0.065, sin(a) * 0.23), 0.014, CHROME, 0.25)
		J._turned(n, [Vector2(0, -0.026), Vector2(0.026, -0.02), Vector2(0.028, 0), Vector2(0.026, 0.02), Vector2(0, 0.026)], Vector3(cos(a) * 0.23, 0.03, sin(a) * 0.23), J.DARK, 0.6, 12).rotation.z = PI / 2.0
	J._turned(n, [Vector2(0.03, 0.05), Vector2(0.03, 0.28), Vector2(0.018, 0.29), Vector2(0.018, 0.50), Vector2(0.12, 0.505), Vector2(0, 0.51)], Vector3.ZERO, CHROME, 0.2, 18)
	J._turned(n, [Vector2(0.17, 0), Vector2(0.195, 0.015), Vector2(0.2, 0.045), Vector2(0.185, 0.07), Vector2(0.12, 0.08), Vector2(0, 0.082)], Vector3(0, 0.505, 0), Color("33506e"), 0.5, 28)

## Medicines behind glass doors over two drawers. Looks to +Z.
static func medicine_case(n: Node3D, s: Vector3) -> void:
	var white := Color("eef1f0")
	J.case(n, Vector3(s.x, 0.62, s.z), white, ["drawers", "drawers"], 0.07)
	J._box(n, Vector3(s.x, s.y - 0.62, 0.02), Vector3(0, (s.y + 0.62) / 2.0, -s.z / 2.0 + 0.01), white.darkened(0.08), 0.5, 0)
	J._box(n, Vector3(s.x + 0.02, 0.03, s.z + 0.02), Vector3(0, s.y - 0.015, 0), white, 0.4, 0)
	var luck := RandomNumberGenerator.new()
	luck.seed = 7
	var rows := maxi(2, int((s.y - 0.66) / 0.3))
	var room := (s.y - 0.66) / rows
	for e: float in [-1.0, 0.0, 1.0]:
		J._box(n, Vector3(0.028, s.y - 0.64, s.z - 0.02), Vector3(e * (s.x / 2.0 - 0.014), (s.y + 0.62) / 2.0, 0), white, 0.4, 0)
	for k in rows:
		var y := 0.635 + k * room
		J._box(n, Vector3(s.x - 0.03, 0.014, s.z - 0.05), Vector3(0, y, 0), Color("cfdcdc"), 0.2, 0)
		var x := -s.x / 2.0 + 0.07
		while x < s.x / 2.0 - 0.06:
			var tone: Color = [Color("f7f6f1"), Color("5b8fb0"), Color("d98a5a"), Color("6fa58d"), Color("b8544a")][luck.randi() % 5]
			if luck.randf() < 0.55:  # A box with a stripe, else a bottle with a label.
				var h := luck.randf_range(0.09, room - 0.1)
				J._box(n, Vector3(0.07, h, 0.06), Vector3(x, y + 0.007 + h / 2.0, 0.03), Color("f7f6f1"), 0.7, 0)
				J._box(n, Vector3(0.071, h * 0.3, 0.061), Vector3(x, y + 0.007 + h * 0.6, 0.03), tone, 0.7, 0)
			else:
				J._turned(n, [Vector2(0.028, 0), Vector2(0.030, 0.09), Vector2(0.014, 0.11), Vector2(0.014, 0.12), Vector2(0.019, 0.122), Vector2(0.019, 0.142), Vector2(0, 0.143)], Vector3(x, y + 0.007, 0.03), Color("8a5a2c") if tone.r > 0.6 else tone, 0.2, 14)
				J._turned(n, [Vector2(0.0308, 0.025), Vector2(0.0308, 0.07)], Vector3(x, y + 0.007, 0.03), Color("f7f6f1"), 0.7, 14)
			x += luck.randf_range(0.085, 0.12)
	for e: float in [-1.0, 1.0]:
		J._box(n, Vector3(s.x / 2.0 - 0.02, 0.03, 0.012), Vector3(e * s.x / 4.0, s.y - 0.05, s.z / 2.0 - 0.004), white, 0.4, 0)
		J._box(n, Vector3(s.x / 2.0 - 0.02, 0.03, 0.012), Vector3(e * s.x / 4.0, 0.645, s.z / 2.0 - 0.004), white, 0.4, 0)
		J._rod(n, Vector3(e * 0.035, 1.0, s.z / 2.0 + 0.016), Vector3(e * 0.035, 1.16, s.z / 2.0 + 0.016), 0.007, CHROME, 0.2)
	J._box(n, Vector3(0.16, 0.05, 0.006), Vector3(0, s.y + 0.09, s.z / 2.0), Color("b03329"), 0.5, 0)
	J._box(n, Vector3(0.05, 0.16, 0.006), Vector3(0, s.y + 0.09, s.z / 2.0 + 0.001), Color("b03329"), 0.5, 0)
	J._box(n, Vector3(0.24, 0.2, 0.012), Vector3(0, s.y + 0.09, s.z / 2.0 - 0.01), white, 0.5, 0)

## A drip on five wheels with a bag, its tube and a pump.
static func drip(n: Node3D) -> void:
	for i in 5:
		var a := TAU * i / 5.0
		J._rod(n, Vector3(0, 0.11, 0), Vector3(cos(a) * 0.2, 0.06, sin(a) * 0.2), 0.011, CHROME, 0.25)
		Kit.blob(n, Vector3(cos(a) * 0.2, 0.028, sin(a) * 0.2), Vector3(0.026, 0.028, 0.026), Kit.mat(J.DARK, 0.6), 10)
	J._rod(n, Vector3(0, 0.1, 0), Vector3(0, 1.1, 0), 0.015, CHROME, 0.2)
	J._rod(n, Vector3(0, 1.1, 0), Vector3(0, 1.92, 0), 0.010, CHROME, 0.2)
	J._turned(n, [Vector2(0.022, 0), Vector2(0.024, 0.04), Vector2(0, 0.045)], Vector3(0, 1.08, 0), J.DARK, 0.5, 14)
	for s: float in [-1.0, 1.0]:
		J._rod(n, Vector3(0, 1.90, 0), Vector3(s * 0.12, 1.92, 0), 0.006, CHROME, 0.2)
		J._rod(n, Vector3(s * 0.12, 1.92, 0), Vector3(s * 0.13, 1.96, 0), 0.006, CHROME, 0.2)
	J.cushion(n, Vector3(0.13, 0.22, 0.045), Vector3(0.12, 1.77, 0), Color("dfeef2"), 0.36, 0)
	J._box(n, Vector3(0.08, 0.07, 0.002), Vector3(0.12, 1.78, 0.0235), Color("5b8fb0"), 0.7, 0)
	J._turned(n, [Vector2(0.004, 0), Vector2(0.013, 0.012), Vector2(0.013, 0.06), Vector2(0.004, 0.07)], Vector3(0.12, 1.57, 0), Color("dfeef2"), 0.1, 12)
	J._rod(n, Vector3(0.12, 1.57, 0), Vector3(0.05, 1.32, 0.05), 0.0035, Color("dfeef2"), 0.3)
	J.cushion(n, Vector3(0.12, 0.17, 0.10), Vector3(0.02, 1.25, 0.06), Color("e6eae8"), 0.45, 0)
	J._box(n, Vector3(0.08, 0.04, 0.002), Vector3(0.02, 1.29, 0.111), Color("1f3f36"), 0.2, 0)

## A curtain on a rail, in soft folds, `long` along X and hanging from 2.3 m to 0.35 m.
static func ward_curtain(n: Node3D, long: float, c: Color) -> void:
	J._rod(n, Vector3(-long * 0.95, 2.3, 0), Vector3(long * 0.95, 2.3, 0), 0.014, CHROME, 0.25)
	var many := int(long / 0.075)
	for i in many:
		var x := -long / 2.0 + (i + 0.5) * long / many
		J._turned(n, [Vector2(0.036, 0), Vector2(0.046, 0.02), Vector2(0.040, 0.9), Vector2(0.030, 1.86), Vector2(0.036, 1.9), Vector2(0, 1.9)], Vector3(x, 0.36, 0.022 * (1 if i % 2 == 0 else -1)), c if i % 2 == 0 else c.darkened(0.05), 0.9, 10).set_meta("skin", 8)
		if i % 2 == 0:
			J._rod(n, Vector3(x, 2.25, 0), Vector3(x, 2.315, 0), 0.005, CHROME)

## A machine that sells drinks. Its front looks to +Z. 1.0 wide, 1.9 high, 0.75 deep.
static func juice_machine(n: Node3D) -> void:
	var blue := Color("2f5880")
	J._box(n, Vector3(1.0, 1.84, 0.70), Vector3(0, 0.98, -0.02), blue, 0.4, 0)
	J._box(n, Vector3(0.96, 0.06, 0.62), Vector3(0, 0.03, -0.02), J.DARK, 0.7, 0)
	for s: float in [-1.0, 1.0]:
		J._box(n, Vector3(0.03, 1.8, 0.05), Vector3(s * 0.485, 0.98, 0.345), CHROME, 0.3, 0)
	J._box(n, Vector3(0.96, 0.20, 0.03), Vector3(0, 1.77, 0.345), Color("c98a2e"), 0.4, 0)
	Kit.box(n, Vector3(0.70, 0.10, 0.004), Vector3(0, 1.77, 0.362), Kit.mat(Color("fff0cf"), 0.4, false, 0.8))
	J._box(n, Vector3(0.66, 1.18, 0.01), Vector3(-0.13, 1.05, 0.335), Color("e6edf0"), 0.4, 0)
	for y in 4:
		J._box(n, Vector3(0.66, 0.014, 0.085), Vector3(-0.13, 0.50 + y * 0.29, 0.372), CHROME, 0.3, 0)
		for i in 6:
			var c: Color = [Color("d97a26"), Color("a8353a"), Color("5f8a3c"), Color("d9b13c")][(int(i / 2.0) + y) % 4]
			J._turned(n, [Vector2(0.034, 0), Vector2(0.036, 0.01), Vector2(0.036, 0.12), Vector2(0.015, 0.16), Vector2(0.015, 0.175), Vector2(0.019, 0.177), Vector2(0.019, 0.195), Vector2(0, 0.196)], Vector3(-0.40 + i * 0.108, 0.508 + y * 0.29, 0.378), c, 0.15, 16)
			J._turned(n, [Vector2(0.0368, 0.04), Vector2(0.0368, 0.09)], Vector3(-0.40 + i * 0.108, 0.508 + y * 0.29, 0.378), Color("f7f6f1"), 0.6, 16)
	for e: float in [-1.0, 1.0]:
		J._box(n, Vector3(0.025, 1.22, 0.10), Vector3(-0.13 + e * 0.34, 1.05, 0.375), CHROME, 0.3, 0)
		J._box(n, Vector3(0.70, 0.025, 0.10), Vector3(-0.13, 1.05 + e * 0.61, 0.375), CHROME, 0.3, 0)
	J._box(n, Vector3(0.20, 0.5, 0.02), Vector3(0.35, 1.2, 0.345), J.DARK, 0.4, 0)
	Kit.box(n, Vector3(0.14, 0.05, 0.004), Vector3(0.35, 1.39, 0.357), Kit.mat(Color("58c08a"), 0.3, false, 0.7))
	for i in 12:
		Kit.blob(n, Vector3(0.30 + (i % 3) * 0.05, 1.30 - int(i / 3.0) * 0.05, 0.356), Vector3(0.017, 0.017, 0.007), Kit.mat(CHROME, 0.4), 10)
	J._box(n, Vector3(0.09, 0.012, 0.004), Vector3(0.35, 1.05, 0.357), CHROME, 0.2, 0)
	J._box(n, Vector3(0.62, 0.18, 0.03), Vector3(-0.13, 0.25, 0.345), J.DARK, 0.5, 0)
	J._box(n, Vector3(0.58, 0.13, 0.012), Vector3(-0.13, 0.25, 0.364), Color("4a5057"), 0.35, 0).rotation.x = -0.12

# --- Butcher -----------------------------------------------------------------

## A cold counter: steel and tiles below, trays of meat with parsley between, a curved pane held by posts.
static func meat_counter(n: Node3D, tone: Color) -> void:
	J._box(n, Vector3(4.94, 0.09, 0.70), Vector3(0, 0.045, 0), J.DARK, 0.6, 0)
	J._box(n, Vector3(5.0, 0.70, 0.78), Vector3(0, 0.44, 0), Color("e4e7e6"), 0.35, 0)
	for i in 10:
		J._box(n, Vector3(0.47, 0.52, 0.012), Vector3(-2.25 + i * 0.5, 0.42, 0.392), Color("f1f3f1") if i % 2 == 0 else tone.lightened(0.15), 0.25, 13)
	J._box(n, Vector3(5.04, 0.04, 0.82), Vector3(0, 0.80, 0), CHROME, 0.22, 7)
	J._box(n, Vector3(5.04, 0.05, 0.03), Vector3(0, 0.73, 0.41), CHROME, 0.22, 0)
	var luck := RandomNumberGenerator.new()
	luck.seed = 11
	for i in 8:
		var x := -2.18 + i * 0.622
		J._box(n, Vector3(0.58, 0.012, 0.60), Vector3(x, 0.827, 0), Color("f4f5f3"), 0.3, 0)
		for e: float in [-1.0, 1.0]:
			J._box(n, Vector3(0.58, 0.035, 0.012), Vector3(x, 0.84, e * 0.30), CHROME, 0.25, 0)
			J._box(n, Vector3(0.012, 0.035, 0.60), Vector3(x + e * 0.285, 0.84, 0), CHROME, 0.25, 0)
		match i % 4:
			0:  # Chops: an eye of meat, a rim of fat and a rib.
				for k in 6:
					var at := Vector3(x - 0.17 + (k % 3) * 0.17, 0.86, -0.13 + int(k / 3.0) * 0.26)
					Kit.blob(n, at, Vector3(0.068, 0.020, 0.082), Kit.mat(Color("ecd8c4"), 0.5), 14, 0.06)
					Kit.blob(n, at + Vector3(0, 0.006, 0.004), Vector3(0.056, 0.020, 0.068), Kit.mat(Color("a8403a"), 0.4), 14, 0.08)
					Kit.limb(n, at + Vector3(0.02, 0.004, -0.07), at + Vector3(0.05, 0.006, -0.15), 0.011, 0.008, Kit.mat(Color("f0e6d4"), 0.6), 8)
			1:  # Mince in a mound.
				Kit.blob(n, Vector3(x, 0.86, 0), Vector3(0.23, 0.10, 0.24), Kit.mat(Color("b8544a"), 0.55), 16, 0.05)
				for k in 60:
					var a := luck.randf() * TAU
					var r := sqrt(luck.randf())
					Kit.blob(n, Vector3(x + cos(a) * r * 0.21, 0.86 + 0.10 * sqrt(1.0 - r * r * 0.9), sin(a) * r * 0.22), Vector3(0.026, 0.012, 0.012), Kit.mat([Color("b8544a"), Color("a8403a"), Color("cf7f70")][k % 3], 0.5), 6).rotation.y = a
			2:  # Legs of lamb.
				for k in 2:
					var z := -0.14 + k * 0.28
					Kit.blob(n, Vector3(x - 0.07, 0.895, z), Vector3(0.16, 0.065, 0.095), Kit.mat(Color("b5564c"), 0.45), 16, 0.05)
					Kit.blob(n, Vector3(x - 0.10, 0.925, z), Vector3(0.11, 0.045, 0.07), Kit.mat(Color("eedbc8"), 0.55), 14, 0.08)
					Kit.limb(n, Vector3(x + 0.05, 0.885, z), Vector3(x + 0.21, 0.87, z), 0.045, 0.018, Kit.mat(Color("b5564c"), 0.45), 12)
					Kit.limb(n, Vector3(x + 0.19, 0.872, z), Vector3(x + 0.26, 0.868, z), 0.013, 0.017, Kit.mat(Color("f0e6d4"), 0.6), 10)
			3:  # Cubes for stew.
				for k in 34:
					var c := J._box(n, Vector3(0.05, 0.042, 0.05), Vector3(x + luck.randf_range(-0.2, 0.2), 0.857 + 0.035 * (k % 3) * (1.0 if k % 2 == 0 else 0.4), luck.randf_range(-0.2, 0.2)), [Color("a8403a"), Color("8f2f2e"), Color("c0685c")][k % 3], 0.45, 0)
					c.rotation = Vector3(luck.randf() * 0.5, luck.randf() * TAU, luck.randf() * 0.5)
		if i > 0:
			for k in 7:
				Kit.blob(n, Vector3(x - 0.311, 0.865, -0.26 + k * 0.087), Vector3(0.025, 0.022, 0.035), Kit.mat(Color("4f7a3a") if k % 2 == 0 else Color("5f8f45"), 0.8), 7, 0.3)
		J._box(n, Vector3(0.12, 0.075, 0.004), Vector3(x + 0.12, 0.885, 0.31), Color("fbf7ea"), 0.7, 0).rotation.x = -0.25
	for i in 5:
		J._rod(n, Vector3(-2.46 + i * 1.23, 0.81, 0.39), Vector3(-2.46 + i * 1.23, 1.27, 0.34), 0.010, CHROME, 0.2)
	J._rod(n, Vector3(-2.48, 1.275, 0.34), Vector3(2.48, 1.275, 0.34), 0.012, CHROME, 0.2)
	J._box(n, Vector3(4.96, 0.012, 0.26), Vector3(0, 1.283, 0.21), CHROME, 0.2, 0)
	# The scale on the seller's side.
	J.cushion(n, Vector3(0.32, 0.09, 0.28), Vector3(1.9, 1.335, 0.2), Color("dfe3e4"), 0.45, 0)
	J._box(n, Vector3(0.34, 0.012, 0.28), Vector3(1.9, 1.392, 0.2), CHROME, 0.15, 0)
	Kit.box(n, Vector3(0.14, 0.035, 0.004), Vector3(1.9, 1.335, 0.342), Kit.mat(Color("58c08a"), 0.3, false, 0.6))

## A round of a tree trunk on three legs with two knives.
static func block(n: Node3D) -> void:
	for i in 3:
		var a := TAU * i / 3.0 + 0.4
		J.leg(n, Vector3(cos(a) * 0.24, 0, sin(a) * 0.24), 0.46, Color("7a5638"), 0.045)
	J._turned(n, [Vector2(0.335, 0), Vector2(0.35, 0.03), Vector2(0.345, 0.17), Vector2(0.352, 0.32), Vector2(0.335, 0.35), Vector2(0.20, 0.343), Vector2(0, 0.338)], Vector3(0, 0.45, 0), Color("a17d58"), 0.8, 32)
	for y: float in [0.52, 0.72]:
		J._turned(n, [Vector2(0.353, -0.018), Vector2(0.357, 0), Vector2(0.353, 0.018)], Vector3(0, y, 0), J.DARK, 0.45, 32)
	for i in 5:
		J._turned(n, [Vector2(0.05 + i * 0.055, 0), Vector2(0.056 + i * 0.055, 0.001)], Vector3(0, 0.7965, 0), Color("7f5f40"), 0.9, 28)
	for i in 6:
		J._box(n, Vector3(0.12, 0.002, 0.003), Vector3(-0.08 + i * 0.03, 0.7985, 0.09 - i * 0.03), Color("5f452d"), 0.9, 0).rotation.y = 0.3 + i * 0.4
	var cleaver := J._node(n, Vector3(0.02, 0.86, -0.02), 0.5)
	cleaver.rotation.z = -0.25
	J._box(cleaver, Vector3(0.22, 0.11, 0.006), Vector3(0.08, 0, 0), CHROME, 0.12, 0)
	J._box(cleaver, Vector3(0.15, 0.03, 0.026), Vector3(-0.105, 0.035, 0), Color("3a2a1c"), 0.6, 0)
	for k in 3:
		_bolt(cleaver, Vector3(-0.15 + k * 0.045, 0.035, 0.0135), 0.005)
	J._box(n, Vector3(0.20, 0.003, 0.028), Vector3(-0.08, 0.80, 0.18), CHROME, 0.12, 0).rotation.y = -0.5
	J._box(n, Vector3(0.11, 0.02, 0.024), Vector3(-0.215, 0.806, 0.106), Color("3a2a1c"), 0.6, 0).rotation.y = -0.5

## A side of lamb on a hook. Hangs from y = 0.
static func carcass(n: Node3D) -> void:
	J._rod(n, Vector3(0, 0, 0), Vector3(0, -0.12, 0), 0.007, CHROME, 0.2)
	J._rod(n, Vector3(0, -0.12, 0), Vector3(0.03, -0.17, 0), 0.007, CHROME, 0.2)
	var red := Kit.mat(Color("b5564c"), 0.5)
	var fat := Kit.mat(Color("ecd6c2"), 0.55)
	Kit.limb(n, Vector3(0, -0.12, 0), Vector3(0, -0.30, 0), 0.022, 0.045, fat, 12)
	Kit.limb(n, Vector3(0, -0.28, 0), Vector3(0, -0.52, 0.01), 0.05, 0.105, red, 16)
	Kit.blob(n, Vector3(0, -0.56, 0.01), Vector3(0.125, 0.16, 0.10), red, 18, 0.04)
	Kit.blob(n, Vector3(0.02, -0.52, 0.045), Vector3(0.085, 0.13, 0.075), fat, 16, 0.05)
	Kit.limb(n, Vector3(0, -0.60, 0), Vector3(0.0, -1.08, 0), 0.11, 0.135, red, 18)
	Kit.blob(n, Vector3(0, -1.10, 0), Vector3(0.14, 0.12, 0.10), red, 16, 0.05)
	for i in 9:  # Ribs, curving round the side.
		for k in 4:
			var a := -0.75 + k * 0.42
			var b := a + 0.42
			var r := 0.118 + i * 0.0022
			Kit.limb(n, Vector3(sin(a) * r, -0.68 - i * 0.046 - k * 0.006, cos(a) * r), Vector3(sin(b) * r, -0.68 - i * 0.046 - (k + 1) * 0.006, cos(b) * r), 0.009, 0.009, fat, 6)
	Kit.limb(n, Vector3(0.07, -1.12, 0.02), Vector3(0.11, -1.34, 0.05), 0.05, 0.022, red, 12)
	Kit.limb(n, Vector3(0.11, -1.33, 0.05), Vector3(0.115, -1.40, 0.055), 0.016, 0.016, fat, 10)
	Kit.limb(n, Vector3(-0.05, -1.16, 0), Vector3(-0.08, -1.32, 0.02), 0.065, 0.05, red, 12)
	Kit.blob(n, Vector3(-0.03, -0.85, 0.12), Vector3(0.028, 0.028, 0.003), Kit.mat(Color("33508c"), 0.7), 12)

# --- Police station, halls, school, flowers ----------------------------------

## The cell's bed: a steel frame bolted to the wall, a thin mattress, a folded blanket and a pillow. The wall is at -Z.
static func bunk(n: Node3D) -> void:
	var grey := Color("8a8f92")
	J._box(n, Vector3(2.2, 0.05, 0.60), Vector3(0, 0.43, 0), grey, 0.45, 0)
	J._box(n, Vector3(2.2, 0.09, 0.03), Vector3(0, 0.42, 0.295), grey.darkened(0.15), 0.45, 0)
	for x: float in [-1.0, 1.0]:
		J._box(n, Vector3(0.05, 0.41, 0.05), Vector3(x * 1.05, 0.205, 0.26), grey.darkened(0.15), 0.45, 0)
		J._rod(n, Vector3(x * 1.05, 0.10, -0.28), Vector3(x * 1.05, 0.40, 0.24), 0.014, grey.darkened(0.15))
		for y: float in [0.12, 0.36]:
			_bolt(n, Vector3(x * 1.05, y, 0.29))
	J.cushion(n, Vector3(2.12, 0.085, 0.57), Vector3(0, 0.495, 0), Color("7f93a0"), 0.44)
	J.cushion(n, Vector3(0.42, 0.10, 0.40), Vector3(-0.80, 0.575, 0), Color("e3e6e4"), 0.36)
	for i in 3:
		J.cushion(n, Vector3(0.36, 0.045, 0.46), Vector3(0.84, 0.555 + i * 0.04, 0), Color("6b5a4a") if i < 2 else Color("8b7863"), 0.4)

## A doorman's desk of dark panels with a stone top, a brass foot rail, a screen, a bell and a book. Visitors stand at +Z.
static func reception(n: Node3D, long: float) -> void:
	J._box(n, Vector3(long - 0.08, 0.09, 0.66), Vector3(0, 0.045, 0), J.DARK, 0.4, 0)
	J._wood(n, Vector3(long, 0.94, 0.72), Vector3(0, 0.56, 0), Color("4a3425"))
	var many := int(long / 0.53)
	for i in many:
		J.front(n, Vector2(long / many - 0.02, 0.86), Vector3(-long / 2.0 + (i + 0.5) * long / many, 0.55, 0.37), Color("5a4030"), "")
		J._box(n, Vector3(0.012, 0.88, 0.012), Vector3(-long / 2.0 + i * long / many, 0.55, 0.385), J.BRASS, 0.3, 0)
	J._box(n, Vector3(long + 0.10, 0.045, 0.86), Vector3(0, 1.095, 0.02), Color("e9e4d8"), 0.2, 5)
	J._box(n, Vector3(long + 0.06, 0.02, 0.82), Vector3(0, 1.062, 0.02), J.BRASS, 0.3, 0)
	J._rod(n, Vector3(-long / 2.0 + 0.05, 0.16, 0.48), Vector3(long / 2.0 - 0.05, 0.16, 0.48), 0.018, J.BRASS, 0.25)
	for i in 4:
		J._rod(n, Vector3(-long / 2.0 + 0.2 + i * (long - 0.4) / 3.0, 0.16, 0.48), Vector3(-long / 2.0 + 0.2 + i * (long - 0.4) / 3.0, 0.16, 0.37), 0.012, J.BRASS, 0.25)
	J._turned(n, [Vector2(0.055, 0), Vector2(0.055, 0.012), Vector2(0.048, 0.014), Vector2(0.044, 0.035), Vector2(0.024, 0.05), Vector2(0.006, 0.053), Vector2(0.006, 0.062), Vector2(0, 0.063)], Vector3(-0.35, 1.118, 0.25), J.BRASS, 0.2, 22)
	J.cushion(n, Vector3(0.42, 0.03, 0.30), Vector3(-0.9, 1.135, 0.1), Color("fbf7ea"), 0.45, 0)
	J._box(n, Vector3(0.44, 0.012, 0.32), Vector3(-0.9, 1.122, 0.1), Color("5c1f2b"), 0.6, 0)
	J._rod(n, Vector3(-0.82, 1.155, 0.04), Vector3(-0.72, 1.155, 0.14), 0.005, J.DARK)

## Letter boxes for twelve flats: brass doors with a slot, a name and a lock. Looks to +Z.
static func letter_boxes(n: Node3D) -> void:
	J._wood(n, Vector3(1.46, 0.90, 0.14), Vector3(0, 1.36, 0), Color("6f4d34"))
	J._wood(n, Vector3(1.54, 0.04, 0.20), Vector3(0, 1.83, 0.01), Color("7f5a3e"))
	for i in 12:
		var at := Vector3(-0.51 + (i % 4) * 0.34, 1.09 + int(i / 4.0) * 0.27, 0.072)
		J._box(n, Vector3(0.315, 0.245, 0.012), at, Color("a8b0b4"), 0.3, 7)
		J._box(n, Vector3(0.21, 0.026, 0.008), at + Vector3(0, 0.07, 0.006), Color("17191c"), 0.6, 0)
		J._box(n, Vector3(0.23, 0.010, 0.022), at + Vector3(0, 0.09, 0.012), Color("c9ced2"), 0.25, 0)
		J._box(n, Vector3(0.14, 0.038, 0.004), at + Vector3(-0.03, -0.01, 0.008), Color("fbf7ea"), 0.7, 0)
		Kit.blob(n, at + Vector3(0.11, -0.05, 0.008), Vector3(0.012, 0.012, 0.006), Kit.mat(J.BRASS, 0.25), 12)
		if i in [2, 7, 9]:
			J._box(n, Vector3(0.18, 0.11, 0.004), at + Vector3(0.0, 0.10, 0.03), Color("f4f0e2"), 0.8, 0).rotation = Vector3(-0.5, 0, 0.1)

static func globe(n: Node3D, r := 0.15) -> void:
	J._turned(n, [Vector2(r * 0.8, 0), Vector2(r * 0.8, 0.015), Vector2(r * 0.25, 0.04), Vector2(0.012, 0.06), Vector2(0.012, 0.10), Vector2(0, 0.10)], Vector3.ZERO, J.WALNUT, 0.5, 24)
	var ball := J._node(n, Vector3(0, 0.11 + r, 0))
	ball.rotation.z = -0.4
	Kit.blob(ball, Vector3.ZERO, Vector3.ONE * r, Kit.mat(Color("2f6f97"), 0.35), 28)
	var luck := RandomNumberGenerator.new()
	luck.seed = 5
	for i in 16:  # Land, lying just on the ball.
		var a := luck.randf() * TAU
		var y := luck.randf_range(-0.7, 0.85)
		var out := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
		Kit.blob(ball, out * r * 0.93, Vector3.ONE * r * luck.randf_range(0.14, 0.38), Kit.mat([Color("7f9a55"), Color("c2a35e"), Color("5f8448")][i % 3], 0.6), 10, 0.2)
	for i in 14:
		var a := -PI / 2.0 + PI * i / 14.0
		var b := a + PI / 14.0
		J._rod(ball, Vector3(cos(a), sin(a), 0) * r * 1.1, Vector3(cos(b), sin(b), 0) * r * 1.1, 0.006, J.BRASS, 0.25)

## Two steps of slats for buckets of flowers, `long` along Z. The high step is at -X.
static func flower_steps(n: Node3D, long: float) -> void:
	for step in 2:
		var x := -0.275 + step * 0.55
		var high := 0.62 - step * 0.36
		for i in 5:
			J._wood(n, Vector3(0.10, 0.022, long), Vector3(x - 0.22 + i * 0.11, high - 0.011, 0), J.OAK.darkened(0.08 * (i % 2)))
		for k in 3:
			var z := (k - 1) * (long / 2.0 - 0.08)
			for e: float in [-0.22, 0.22]:
				J._wood(n, Vector3(0.05, high - 0.02, 0.05), Vector3(x + e, (high - 0.02) / 2.0, z), J.WALNUT)
			J._wood(n, Vector3(0.44, 0.05, 0.03), Vector3(x, high - 0.05, z), J.WALNUT)
		J._wood(n, Vector3(0.02, 0.10, long), Vector3(x + 0.27, high - 0.06, 0), J.WALNUT)

## A zinc bucket of cut flowers. `look` picks the kind.
static func bucket(n: Node3D, look: int) -> void:
	J._turned(n, [Vector2(0.10, 0), Vector2(0.105, 0.012), Vector2(0.125, 0.14), Vector2(0.129, 0.145), Vector2(0.127, 0.152), Vector2(0.145, 0.27), Vector2(0.152, 0.276), Vector2(0.148, 0.284), Vector2(0.138, 0.28), Vector2(0.125, 0.22), Vector2(0, 0.22)], Vector3.ZERO, CHROME.darkened(0.2), 0.35, 26)
	var petals: Array[Color] = [Color("d9486e"), Color("e8b32e"), Color("f2ede2"), Color("8f4fae"), Color("e0703a"), Color("c22f3a")]
	var c := petals[look % 6]
	var luck := RandomNumberGenerator.new()
	luck.seed = look + 3
	for q in 8:
		var a := q * 2.4
		var out := 0.05 + 0.13 * (q % 4) / 3.0
		var tip := Vector3(cos(a) * out, 0.47 + luck.randf() * 0.13 - out * 0.3, sin(a) * out)
		J._rod(n, Vector3(cos(a) * 0.05, 0.2, sin(a) * 0.05), tip, 0.004, Color("55803f"), 0.8)
		for k in 2:
			var leaf := Kit.blob(n, Vector3(cos(a), 0, sin(a)) * out * 0.8 + Vector3(0, 0.33 + k * 0.05, 0), Vector3(0.045, 0.004, 0.016), Kit.mat(Color("4f7a3a"), 0.8), 8)
			leaf.rotation = Vector3(0, a + k * 2.0, 0.6)
		var head := J._node(n, tip)
		head.rotation = Vector3(sin(a) * 0.4, a, -cos(a) * 0.4)
		match look % 3:
			0:  # A rose: petals wound round a bud.
				Kit.blob(head, Vector3(0, 0.012, 0), Vector3(0.017, 0.022, 0.017), Kit.mat(c.darkened(0.15), 0.7), 10)
				for ring in 2:
					for k in 5:
						var b := k * TAU / 5.0 + ring * 0.6
						var petal := Kit.blob(head, Vector3(cos(b), 0, sin(b)) * (0.015 + ring * 0.012) + Vector3(0, 0.012 - ring * 0.006, 0), Vector3(0.016, 0.020, 0.006), Kit.mat(c.lightened(0.07 * ring), 0.7), 8)
						petal.rotation = Vector3(0.3 + ring * 0.4, PI / 2.0 - b, 0)
			1:  # A daisy: a ring of long petals round a middle.
				for k in 11:
					var b := k * TAU / 11.0
					var petal := Kit.blob(head, Vector3(cos(b), 0, sin(b)) * 0.030, Vector3(0.022, 0.003, 0.009), Kit.mat(c, 0.7), 8)
					petal.rotation.y = -b
				Kit.blob(head, Vector3(0, 0.003, 0), Vector3(0.014, 0.009, 0.014), Kit.mat(Color("7a4a1e"), 0.8), 10)
			2:  # A tulip: a cup of six.
				for k in 6:
					var b := k * TAU / 6.0
					var petal := Kit.blob(head, Vector3(cos(b), 0, sin(b)) * 0.014 + Vector3(0, 0.022, 0), Vector3(0.013, 0.030, 0.005), Kit.mat(c.lightened(0.08 * (k % 2)), 0.6), 8)
					petal.rotation.y = PI / 2.0 - b

## The wash stool of stone, 0.35 m high, rounded and hollowed on top.
static func wash_stool(n: Node3D) -> void:
	J._turned(n, [Vector2(0.185, 0), Vector2(0.2, 0.012), Vector2(0.2, 0.04), Vector2(0.172, 0.06), Vector2(0.158, 0.14), Vector2(0.158, 0.2), Vector2(0.176, 0.27), Vector2(0.205, 0.29), Vector2(0.212, 0.31), Vector2(0.212, 0.335), Vector2(0.2, 0.35), Vector2(0.15, 0.348), Vector2(0, 0.34)], Vector3.ZERO, Color("c8c5bc"), 0.55, 30)
	J._turned(n, [Vector2(0.162, -0.02), Vector2(0.168, 0), Vector2(0.162, 0.02)], Vector3(0, 0.17, 0), Color("1f7a78"), 0.4, 30)
