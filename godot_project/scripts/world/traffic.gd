extends Node3D
## Vehicles that circle the outer road, two lanes in opposite directions, driving on the right.
## The outer road lies beyond the edge of the walkable area, so no car can reach the player.

const Car := preload("res://scripts/world/car.gd")
const SPEED := 8.5

var lanes: Array[Curve3D] = []
var cars: Array[Dictionary] = []

func setup(centre: float, engine: AudioStream = null) -> void:
	lanes = [_lane(centre - 1.75, false), _lane(centre + 1.75, true)]
	var paints := [Color("c9ccd0"), Color("33506e"), Color("e9e6de"), Color("7a2f34"), Color("23272c"), Color("6f7a5c")]
	for lane in 2:
		var count := 7
		for i in count:
			var kind := "bus" if lane == 1 and i == 3 else ("van" if i % 4 == 2 else "car")
			var node := Car.build(kind, Color("2f7d6b") if kind == "bus" else paints[(i * 2 + lane) % paints.size()])
			add_child(node)
			# Uneven gaps look like real traffic; equal speeds keep them from ever touching.
			var gap := lanes[lane].get_baked_length() / count
			cars.append({"node": node, "lane": lane, "at": gap * (i + 0.28 * sin(i * 2.3 + lane)), "late": i % 2 == 1})
			if engine and i % 2 == 0:
				var s := AudioStreamPlayer3D.new()
				s.stream = engine
				s.unit_size = 5.0
				s.max_distance = 45.0
				s.volume_db = -9.0
				s.autoplay = true
				node.add_child(s)

## A square loop with rounded corners. Clockwise from above unless reversed.
func _lane(half: float, reverse: bool) -> Curve3D:
	var points := PackedVector3Array()
	# The inner lane turns tightly, so cars keep clear of the rail on the pavement corner.
	var r := 6.0 if reverse else 2.5
	for corner in 4:
		var turn := corner * PI / 2.0
		for i in 9:
			var a := PI + i / 8.0 * PI / 2.0
			var p := Vector2(-half + r + cos(a) * r, -half + r + sin(a) * r).rotated(turn)
			points.append(Vector3(p.x, 0.02, p.y))
	points.append(points[0])
	if reverse:
		points.reverse()
	var c := Curve3D.new()
	for p in points:
		c.add_point(p)
	return c

func _process(delta: float) -> void:
	var quiet := PrayerClock.hour > 22.0 or PrayerClock.hour < 5.5
	for c in cars:
		var lane := lanes[c["lane"]]
		var length := lane.get_baked_length()
		c["at"] = fposmod(c["at"] + SPEED * delta, length)
		var node: Node3D = c["node"]
		var ahead := lane.sample_baked(fposmod(c["at"] + 1.6, length))
		var behind := lane.sample_baked(fposmod(c["at"] - 1.6, length))
		node.position = (ahead + behind) / 2.0
		node.rotation.y = atan2(ahead.x - behind.x, ahead.z - behind.z)
		node.visible = not (quiet and c["late"])
