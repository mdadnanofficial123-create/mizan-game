extends Node
## City hum, birds, water, doors and soft footsteps, generated in code. No instruments are used.
## Plays a real adhan if one of the files in ADHAN_FILES exists; the city grows quiet for it.

const RATE := 22050
const ADHAN_FILES := ["res://assets/audio/adhan.ogg", "res://assets/audio/adhan.mp3", "res://assets/audio/adhan.wav"]
const CITY_DB := -19.0

var players := {}
var adhan_player: AudioStreamPlayer
var indoors := true
var hush := 0.0
var calm := 0.0  # Stillness in prayer, from 0 to 1. The city fades and slow breathing is heard.
var next_bird := 2.0

func _ready() -> void:
	_add("city", _seamless(_noise(7.0, 0.02, 0.35)), CITY_DB, true)
	_add("water", _noise(3.6, 0.35, 0.3), -17.0)
	_add("step", _noise(0.18, 0.2, 0.0), -18.0)
	_add("door", _noise(0.3, 0.05, 0.0), -10.0)
	_add("horn", _horn(), -20.0)
	for i in 3:
		_add("bird%d" % i, _bird(i), -27.0)
	_add("breath", _breath(), -60.0, true)
	_add("rain", _seamless(_noise(5.0, 0.55, 0.12)), -60.0, true)
	_add("wind", _seamless(_noise(9.0, 0.045, 0.8)), -60.0, true)
	_add("thunder", _thunder(), -8.0)
	_add("splash", _noise(0.7, 0.4, 0.0), -14.0)
	_add("till", _notes([1320.0, 1760.0], 0.09), -22.0)
	_add("note", _notes([880.0, 1108.0, 1320.0], 0.1), -24.0)
	_add("wrong", _notes([330.0, 262.0], 0.16), -24.0)
	_add("skid", _noise(0.6, 0.7, 0.0), -20.0)
	_add("bump", _noise(0.22, 0.12, 0.0), -8.0)
	players["rain"].play()
	players["wind"].play()
	players["city"].play()
	for path: String in ADHAN_FILES:
		if ResourceLoader.exists(path):
			adhan_player = AudioStreamPlayer.new()
			adhan_player.stream = load(path)
			add_child(adhan_player)
			break

func _process(delta: float) -> void:
	hush = maxf(hush - delta, 0.0)
	var night := PrayerClock.hour > 21.0 or PrayerClock.hour < 5.5
	var goal := CITY_DB - (11.0 if indoors else 0.0) - (6.0 if night else 0.0) - (10.0 if hush > 0.0 else 0.0) - 16.0 * calm
	players["city"].volume_db = lerpf(players["city"].volume_db, goal, minf(1.0, delta * 2.5))
	if players["breath"].playing:
		players["breath"].volume_db = lerpf(-46.0, -30.0, calm)
	next_bird -= delta
	if next_bird <= 0.0:
		next_bird = randf_range(3.0, 11.0)
		if not indoors and hush <= 0.0 and PrayerClock.hour > 4.8 and PrayerClock.hour < 18.6:
			players["bird%d" % (randi() % 3)].play()

func adhan() -> void:
	hush = 40.0
	if adhan_player:
		hush = maxf(hush, adhan_player.stream.get_length())
		adhan_player.play()

func pray(on: bool) -> void:
	calm = 0.0
	if on:
		players["breath"].play()
	else:
		players["breath"].stop()

func weather(rain: float, wind: float) -> void:
	var walls := 13.0 if indoors else 0.0
	players["rain"].volume_db = -60.0 if rain < 0.03 else linear_to_db(rain) - 13.0 - walls - 14.0 * calm
	players["wind"].volume_db = linear_to_db(clampf(wind, 0.05, 1.5)) - 17.0 - walls - 14.0 * calm

func later(id: String, seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout
	if is_inside_tree():
		play(id)

func play(id: String) -> void:
	players[id].play()

func _add(id: String, stream: AudioStreamWAV, db: float, loop := false) -> void:
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = int(stream.get_length() * RATE)
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = db
	add_child(p)
	players[id] = p

## Low-passed noise. `cut` sets brightness, `swell` how much the loudness breathes.
func _noise(seconds: float, cut: float, swell: float) -> AudioStreamWAV:
	var n := int(seconds * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var low := 0.0
	var gain := 0.55 / sqrt(cut)
	for i in n:
		low += (randf_range(-1.0, 1.0) - low) * cut
		var t := i / float(n)
		var env := 1.0 - swell + swell * (0.5 - 0.5 * cos(t * TAU * 2.0))
		out[i] = low * gain * env * minf(1.0, minf(t, 1.0 - t) * 25.0)
	return _wav(out)

## One slow breath: in for a little under two seconds, out for longer, then a pause.
func _breath() -> AudioStreamWAV:
	var n := int(5.0 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var low := 0.0
	for i in n:
		var t := i / float(RATE)
		var inward := t < 1.8
		low += (randf_range(-1.0, 1.0) - low) * (0.16 if inward else 0.09)
		var env := sin(PI * t / 1.8) * 0.7 if inward else (pow(sin(PI * (t - 1.9) / 2.5), 1.5) if t > 1.9 and t < 4.4 else 0.0)
		out[i] = low * env * 1.6
	return _wav(out)

## Folds the last second over the start, so a looping sound has no gap or click.
func _seamless(w: AudioStreamWAV) -> AudioStreamWAV:
	var total := w.data.size() / 2
	var n := total - RATE
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		out[i] = w.data.decode_s16(i * 2) / 20000.0
		if i < RATE:
			var k := i / float(RATE)
			out[i] = out[i] * sqrt(k) + w.data.decode_s16((n + i) * 2) / 20000.0 * sqrt(1.0 - k)
	return _wav(out)

## A crack, then a long low roll.
func _thunder() -> AudioStreamWAV:
	var n := int(4.0 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var low := 0.0
	for i in n:
		var t := i / float(RATE)
		low += (randf_range(-1.0, 1.0) - low) * lerpf(0.09, 0.02, minf(t, 1.0))
		out[i] = low * 5.0 * exp(-t * 1.1) * (0.7 + 0.3 * sin(t * 9.0)) * minf(1.0, t * 40.0)
	return _wav(out)

## Soft bell notes, one after another. Used for small signals, never as music.
func _notes(list: Array, each: float) -> AudioStreamWAV:
	var out := PackedFloat32Array()
	for f: float in list:
		for i in int(each * RATE):
			var t := i / float(RATE)
			out.append(sin(TAU * f * t) * exp(-t * 14.0) * minf(1.0, t * 300.0) * 0.8)
	return _wav(out)

## Two short, polite notes.
func _horn() -> AudioStreamWAV:
	var out := PackedFloat32Array()
	for k in 2:
		for i in int(RATE * 0.16):
			var t := i / float(RATE)
			out.append((signf(sin(TAU * 392.0 * t)) * 0.3 + sin(TAU * 494.0 * t) * 0.4) * minf(1.0, minf(t, 0.16 - t) * 80.0))
		for i in int(RATE * 0.08):
			out.append(0.0)
	return _wav(out)

## A few short rising or falling notes.
func _bird(kind: int) -> AudioStreamWAV:
	var notes: int = [3, 5, 2][kind]
	var each: float = [0.13, 0.08, 0.2][kind]
	var n := int(each * RATE)
	var out := PackedFloat32Array()
	for k in notes:
		var from: float = [3100.0, 4200.0, 2600.0][kind] + k * 130.0
		var to: float = from + [700.0, -900.0, 500.0][kind]
		var phase := 0.0
		for i in n:
			var t := i / float(n)
			phase += TAU * lerpf(from, to, t) / RATE
			out.append(sin(phase) * pow(sin(minf(t * 1.4, 1.0) * PI), 2.0) * 0.6)
	return _wav(out)

## A soft engine and tyre sound that loops, for passing cars.
static func engine() -> AudioStreamWAV:
	var n := RATE * 2
	var out := PackedFloat32Array()
	out.resize(n)
	var low := 0.0
	for i in n:
		low += (randf_range(-1.0, 1.0) - low) * 0.09
		var t := i / float(RATE)
		# Whole numbers of cycles in two seconds, so the loop has no click.
		var hum := sin(TAU * 62.0 * t) * 0.22 + sin(TAU * 93.0 * t) * 0.1
		out[i] = hum + low * 1.1 * (0.85 + 0.15 * cos(TAU * t))
	var blend := 800
	for i in blend:
		var k := i / float(blend)
		out[n - blend + i] = lerpf(out[n - blend + i], out[0], k * k)
	var w := _wav(out)
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = n
	return w

static func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 20000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	return w
