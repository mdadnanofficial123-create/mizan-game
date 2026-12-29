extends RefCounted
## The one place that knows what a shop is called: sign, map, phone and talks all ask here (data/shop_names.json).

static var _all := {}

static func _read() -> Dictionary:
	if _all.is_empty():
		_all = JSON.parse_string(FileAccess.get_file_as_string("res://data/shop_names.json"))
	return _all

## The name of a room or stall. `plain` is what it is called without one of its own.
static func of(id: String, plain: String) -> String:
	return _read()["rooms"].get(id, plain)

## The name over a front without a room behind it.
static func street(kind: String, plain: String, n: int) -> String:
	var list: Array = _read()["streets"].get(kind, [])
	return plain if list.is_empty() else list[posmod(n, list.size())]

## The same by where the house stands, so that its sign and the map say the same. Two next to each other mostly differ.
static func at(kind: String, plain: String, spot: Vector2) -> String:
	return street(kind, plain, floori(spot.x / 9.0) + 2 * floori(spot.y / 9.0))
