extends RefCounted
## The parts of a vehicle that open and come off, see tools/blender/vehicle_parts.py. A vehicle is one mesh until something
## opens or breaks: only then is it taken apart, so that a street full of traffic stays cheap.
## Names: door_fl, door_fr, door_rl, door_rr, door_sr (slides), door_kf and door_kr (the leaves of a bus, turn inwards), bonnet, boot, bumper_f, bumper_r. Each turns about its own origin.

const Car := preload("res://scripts/world/car.gd")
const KINDS := ["car", "sport", "pickup", "van", "truck", "bus"]
const HOLD := {"bumper": Vector2(5.0, 9.0), "bonnet": Vector2(6.5, 15.0), "boot": Vector2(6.5, 15.0), "door": Vector2(6.0, 13.0), "wheel": Vector2(99.0, 14.0)}  # Hangs from, comes off from.
const INWARDS := {"door_kf": -1.52, "door_kr": 1.52}  # How far the leaves of a bus turn, about their outer edges.
const KILOS := {"bumper": 9.0, "bonnet": 16.0, "boot": 15.0, "door": 24.0, "wheel": 18.0}

## Where the model stands: a vehicle that is driven carries it in its hull, all others are the model.
static func model(n: Node3D) -> Node3D:
	return n.hull.get_child(0) if n is CharacterBody3D else n

static func sort(part: String) -> String:
	return part.rstrip("0123456789").get_slice("_", 0)

## Puts the parts in the place of the one mesh. False when this kind has none.
static func split(made: Node3D, kind: String) -> bool:
	if made.has_meta("panels"):
		return true
	var body := made.get_node_or_null("body") as MeshInstance3D
	if body == null or not kind in KINDS:
		return false
	var glass := made.get_node_or_null("body_glass") as MeshInstance3D
	var clear := glass == null or glass.visible
	var all := Car.parts(kind + "_parts")
	var list := {}
	for pass_ in 2:
		for id: String in all:
			var pane := id.ends_with("_glass")
			if pane != (pass_ == 1):
				continue
			var mi := MeshInstance3D.new()
			mi.name = "part_" + id
			mi.mesh = all[id][0]
			mi.material_override = Car.glass() if pane else body.material_override
			var on: Node3D = made
			if pane:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.visible = clear
				mi.add_to_group("panes")
				if list.has(id.trim_suffix("_glass")):
					on = list[id.trim_suffix("_glass")]
			if on == made:
				mi.transform = all[id][1]
			on.add_child(mi)
			if not pane:
				mi.set_meta("rest", mi.transform)
				list[id] = mi
	body.visible = false
	if glass:
		glass.visible = false
	made.set_meta("panels", list)
	made.set_meta("kind", kind)
	Car.relight(made)
	return true

## Back to one mesh, when every door is shut again and nothing is bent.
static func join(made: Node3D) -> void:
	if not made.has_meta("panels") or made.has_meta("bent"):
		return
	var clear := panes_whole(made)
	if not clear and made.get_meta("panels").values().any(func(m: Node) -> bool: return is_instance_valid(m) and m.get_children().any(func(q: Node) -> bool: return q.is_in_group("panes") and q.visible)):
		return  # One window is gone and the others are not: it stays in parts.
	for part: Node in (made.get_meta("panels") as Dictionary).values():
		part.queue_free()
	var loose := made.get_node_or_null("part_body_glass")
	if loose:
		loose.queue_free()
	made.remove_meta("panels")
	made.get_node("body").visible = true
	if made.has_node("body_glass"):
		made.get_node("body_glass").visible = clear

static func panes_whole(made: Node3D) -> bool:
	for mi: MeshInstance3D in made.find_children("part_*_glass", "MeshInstance3D", true, false):
		if not mi.visible:
			return false
	return true

static func show_glass(made: Node3D, on: bool) -> void:
	if made.has_meta("panels"):
		for mi: MeshInstance3D in made.find_children("part_*_glass", "MeshInstance3D", true, false):
			mi.visible = on
	elif made.has_node("body_glass"):
		made.get_node("body_glass").visible = on

static func pane(made: Node3D, id: String) -> MeshInstance3D:
	var mi := part(made, id)
	return mi.get_node_or_null("part_" + id + "_glass") if mi else null

static func part(made: Node3D, id: String) -> MeshInstance3D:
	return (made.get_meta("panels") as Dictionary).get(id) if made.has_meta("panels") else null

## How a part stands when it is open this far (0 shut, 1 wide open).
static func pose(made: Node3D, id: String, open: float) -> Transform3D:
	var mi := part(made, id)
	var rest: Transform3D = mi.get_meta("rest")
	match sort(id):
		"door":
			if id == "door_sr":
				return Transform3D(rest.basis, rest.origin + Vector3(-0.09 * minf(open * 5.0, 1.0), 0, -1.05 * open))
			if id in INWARDS:
				return rest * Transform3D(Basis(Vector3.UP, INWARDS[id] * open), Vector3.ZERO)
			return rest * Transform3D(Basis(Vector3.UP, (-1.12 if rest.origin.x > 0.0 else 1.12) * open), Vector3.ZERO)
		"bonnet":
			return rest * Transform3D(Basis(Vector3.RIGHT, -1.05 * open), Vector3.ZERO)
		"boot":
			return rest * Transform3D(Basis(Vector3.RIGHT, (-1.5 if made.get_meta("kind") == "pickup" else 1.2) * open), Vector3.ZERO)
	return rest

## An open door is in the way: nobody walks through it. Shut again it is part of the vehicle.
static func solid(made: Node3D, id: String, on: bool) -> StaticBody3D:
	var mi := part(made, id)
	var body: StaticBody3D = mi.get_node_or_null("Solid") if mi else null
	if on and mi and body == null:
		var box := mi.mesh.get_aabb()
		body = StaticBody3D.new()
		body.name = "Solid"
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		# As thick as a door. The window frame leans in, the mirror stands out: neither counts.
		shape.size = Vector3(0.10, box.size.y, box.size.z)
		cs.shape = shape
		cs.position = Vector3(-0.03 if (mi.get_meta("rest") as Transform3D).origin.x > 0.0 else 0.03, box.get_center().y, box.get_center().z)
		body.add_child(cs)
		mi.add_child(body)
	elif not on and body:
		body.queue_free()
		body = null
	return body

static func swing(made: Node3D, id: String, open: float, seconds: float) -> Tween:
	var mi := part(made, id)
	var from := float(mi.get_meta("open", 0.0))
	mi.set_meta("open", open)
	if seconds <= 0.0:
		mi.transform = pose(made, id, open)
	if sort(id) == "door" and id != "door_sr" and not id in INWARDS:
		solid(made, id, open > 0.1)
	var t := mi.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT if open > from else Tween.EASE_IN)
	t.tween_method(func(k: float) -> void:
		if part(made, id):
			mi.transform = pose(made, id, k), from, open, seconds)
	return t

## What a blow at this place (in the space of the model) does to the parts: [[part, "hang" or "off"], ...]. `lost` remembers it.
static func struck(made: Node3D, kind: String, at: Vector3, force: float, lost: Dictionary) -> Array:
	var out := []
	var all := Car.parts(kind + "_parts")
	for id: String in all:
		if id in ["body", "engine"] or id.ends_with("_glass"):
			continue
		_strain(id, (all[id][1] as Transform3D) * (all[id][0] as Mesh).get_aabb(), at, force, lost, out)
	for id: String in Car.parts(kind):
		if id.begins_with("wheel"):
			_strain(id, AABB((Car.parts(kind)[id][1] as Transform3D).origin, Vector3.ZERO).grow(0.3), at, force, lost, out)
	return out

static func _strain(id: String, box: AABB, at: Vector3, force: float, lost: Dictionary, out: Array) -> void:
	var far := at.distance_to(at.clamp(box.position, box.end))
	if far > 0.75 or lost.get(id, "") == "off":
		return
	var hold: Vector2 = HOLD[sort(id)]
	var worn: Dictionary = lost.get_or_add("worn", {})
	var power := force * (1.0 - far / 0.95) + float(worn.get(id, 0.0))
	worn[id] = float(worn.get(id, 0.0)) + force * (1.0 - far) * 0.35
	var how := "off" if power > hold.y else ("hang" if power > hold.x else "")
	if how != "" and lost.get(id, "") != how:
		lost[id] = how
		out.append([id, how])

## A part that is bent and no longer shuts. Always the same way for the same part.
static func hang(made: Node3D, id: String) -> void:
	var mi := part(made, id)
	if mi == null:
		return
	made.set_meta("bent", true)
	var rest: Transform3D = mi.get_meta("rest")
	match sort(id):
		"bumper":
			mi.transform = rest * Transform3D(Basis(Vector3.BACK, 0.13) * Basis(Vector3.UP, 0.07), Vector3(0.02, -0.07, 0.03 if id.ends_with("f") else -0.03))
		"bonnet":
			mi.transform = pose(made, id, 0.34) * Transform3D(Basis(Vector3.BACK, 0.05), Vector3.ZERO)
		"boot":
			mi.transform = pose(made, id, 0.42) * Transform3D(Basis(Vector3.BACK, -0.05), Vector3.ZERO)
		"door":
			mi.transform = pose(made, id, 0.12) * Transform3D(Basis(Vector3.RIGHT, 0.03), Vector3.ZERO)

## Takes a part off and gives it as a mesh with its place, or null when it is gone already.
static func take_off(made: Node3D, id: String) -> MeshInstance3D:
	made.set_meta("bent", true)
	var mi: MeshInstance3D
	if id.begins_with("wheel"):
		var there := made.get_node_or_null("Wheels/" + id) as MeshInstance3D
		if there == null or not there.visible:
			return null
		mi = there.duplicate(0)
		there.visible = false
		mi.set_meta("place", there.global_transform)
		return mi
	mi = part(made, id)
	if mi == null:
		return null
	mi.set_meta("place", mi.global_transform)
	(made.get_meta("panels") as Dictionary).erase(id)
	mi.name = "gone"
	if id in ["bonnet", "boot"]:  # Its lamps go out with the wire.
		mi.set_instance_shader_parameter("lamps", Vector4.ZERO)
	mi.get_parent().remove_child(mi)
	return mi

## The door the driver uses: "door_fl" or "door_fr", and "" for what has none.
static func drivers_door(kind: String) -> String:
	if not kind in KINDS or not Car.parts(kind + "_parts").has("door_fl"):
		return ""
	var who: Array = Car.parts(kind).get("driver", [])
	return "door_fl" if who.is_empty() or (who[0] as Mesh).get_aabb().get_center().x > 0.0 else "door_fr"
