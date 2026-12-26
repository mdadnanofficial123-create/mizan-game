extends Node
## Wind, water and soft footsteps, generated in code. No instruments are used.
## Plays a real adhan if one of the files in ADHAN_FILES exists.

const RATE := 22050
const ADHAN_FILES := ["res://assets/audio/adhan.ogg", "res://assets/audio/adhan.mp3", "res://assets/audio/adhan.wav"]

var players := {}
var adhan_player: AudioStreamPlayer

func _ready() -> void:
	_add("wind", _noise(6.0, 0.012, 0.5), -20.0, true)
	_add("water", _noise(3.6, 0.35, 0.3), -17.0)
	_add("step", _noise(0.18, 0.2, 0.0), -18.0)
	players["wind"].play()
	for path: String in ADHAN_FILES:
		if ResourceLoader.exists(path):
			adhan_player = AudioStreamPlayer.new()
			adhan_player.stream = load(path)
			add_child(adhan_player)
			break

func adhan() -> void:
	if adhan_player:
		adhan_player.play()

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
	var data := PackedByteArray()
	data.resize(n * 2)
	var low := 0.0
	var gain := 0.55 / sqrt(cut)
	for i in n:
		low += (randf_range(-1.0, 1.0) - low) * cut
		var t := i / float(n)
		var env := 1.0 - swell + swell * (0.5 - 0.5 * cos(t * TAU * 2.0))
		env *= minf(1.0, minf(t, 1.0 - t) * 25.0)
		data.encode_s16(i * 2, int(clampf(low * gain * env, -1.0, 1.0) * 20000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	return w
