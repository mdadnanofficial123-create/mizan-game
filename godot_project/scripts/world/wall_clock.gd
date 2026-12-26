extends Node3D
## A round clock whose hands show the time of the game.

const Kit := preload("res://scripts/world/kit.gd")

var hour_hand: Node3D
var minute_hand: Node3D

func _ready() -> void:
	var rim := Kit.put(self, Kit.lathe([Vector2(0, 0), Vector2(0.24, 0), Vector2(0.24, 0.04), Vector2(0, 0.04)], 24), Kit.mat(Color("6f4d34")))
	rim.rotation.x = PI / 2.0
	var dial := Kit.put(self, Kit.lathe([Vector2(0.21, 0), Vector2(0.21, 0.045), Vector2(0, 0.045)], 24), Kit.mat(Color("f7f4ea")))
	dial.rotation.x = PI / 2.0
	for i in 12:
		var a := TAU * i / 12.0
		Kit.box(self, Vector3(0.015, 0.035, 0.004), Vector3(sin(a) * 0.175, cos(a) * 0.175, 0.048), Kit.mat(Color("2b2420"))).rotation.z = -a
	hour_hand = _hand(0.1, 0.02)
	minute_hand = _hand(0.16, 0.013)

func _hand(length: float, wide: float) -> Node3D:
	var n := Node3D.new()
	n.position.z = 0.052
	add_child(n)
	Kit.box(n, Vector3(wide, length, 0.004), Vector3(0, length / 2.0, 0), Kit.mat(Color("2b2420")))
	return n

func _process(_delta: float) -> void:
	hour_hand.rotation.z = -TAU * fmod(PrayerClock.hour, 12.0) / 12.0
	minute_hand.rotation.z = -TAU * fmod(PrayerClock.hour, 1.0)
