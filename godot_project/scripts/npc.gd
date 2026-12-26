extends "res://scripts/world/walker.gd"
## A family member or neighbour from the story. Follows the day written in the people file and
## stays in place while a mission needs them.

var id := ""
var data: Dictionary = {}
var home := Transform3D.IDENTITY  # Where to stand again after a prayer.
var line := 0
var stop := {}

func setup(npc_id: String, info: Dictionary) -> void:
	id = npc_id
	data = info
	name = npc_id.capitalize()
	dress(data["model"], data)
	var tag := Kit.label(self, data["name"], Vector3(0, 1.6 if data["model"] == "child" else 2.08, 0), 40)
	tag.name = "Tag"
	pace = {"elder": 0.95, "child": 1.5}.get(data["model"], 1.35)
	_stand(data)

func next_line() -> String:
	var lines: Array = data["lines"]
	line += 1
	return lines[(line - 1) % lines.size()]

func stop_for(hour: float) -> Dictionary:
	var now := data
	for s: Dictionary in data.get("day", []):
		if hour >= float(s["from"]):
			now = data if s.get("base", false) else s
	return now

func _stand(s: Dictionary) -> void:
	stop = s
	position = Vector3(s["pos"][0], s["pos"][1], s["pos"][2])
	home_yaw = deg_to_rad(float(s["yaw"]))
	rotation.y = home_yaw
	settle_down()
	_show(not s.get("away", false))

func _show(on: bool) -> void:
	visible = on
	for c: CollisionShape3D in body.get_children():
		c.set_deferred("disabled", not on)

## Moves on with the day. `jump` skips the walk, after sleep or a rest on the bench.
func follow(hour: float, needed: bool, jump: bool) -> void:
	if busy:
		return
	var s := stop_for(hour)
	if needed:
		# Someone who has gone home comes back when a mission needs them.
		if not visible or stop.get("away", false):
			_stand(data)
		return
	if is_same(s, stop):
		return
	if jump:
		_stand(s)
		return
	if not route.is_empty():
		return
	var points := []
	for p: Array in stop["way"]:
		points.append([Vector3(p[0], 0, p[1]), null])
	var from := Vector3(stop["way"][-1][0], 0, stop["way"][-1][1])
	var to := Vector3(s["way"][-1][0], 0, s["way"][-1][1])
	points.append_array(crowd.paths.route(from, to))
	for i in range(s["way"].size() - 1, -1, -1):
		points.append([Vector3(s["way"][i][0], 0, s["way"][i][1]), null])
	points.append([Vector3(s["pos"][0], s["pos"][1], s["pos"][2]), null])
	_show(true)
	stop = s
	home_yaw = deg_to_rad(float(s["yaw"]))
	go(points)
	if s.get("away", false):
		arrived.connect(func() -> void: _show(not stop.get("away", false)), CONNECT_ONE_SHOT)
