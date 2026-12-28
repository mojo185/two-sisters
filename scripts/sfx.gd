class_name Sfx
extends Node
## Tiny synthesised sounds, generated at start-up.

const RATE := 22050

var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0


func _ready() -> void:
	# name: [seconds, start Hz, end Hz, noise amount, volume]
	var recipes := {
		"jump": [0.16, 280.0, 560.0, 0.0, 0.35],
		"land": [0.1, 150.0, 80.0, 0.3, 0.35],
		"throw": [0.28, 420.0, 180.0, 0.45, 0.3],
		"pick": [0.09, 500.0, 760.0, 0.0, 0.3],
		"burn": [0.7, 500.0, 1150.0, 0.2, 0.4],
		"launch": [0.5, 200.0, 900.0, 0.05, 0.45],
		"knock": [0.07, 210.0, 140.0, 0.4, 0.6],
		"freeze": [0.5, 1500.0, 500.0, 0.05, 0.3],
		"melt": [0.5, 300.0, 90.0, 0.7, 0.4],
		"wrong": [0.3, 190.0, 130.0, 0.1, 0.4],
		"tape": [0.35, 900.0, 1300.0, 0.95, 0.25],
		"win": [0.9, 523.0, 1046.0, 0.0, 0.35],
	}
	for key in recipes:
		_streams[key] = _synth(recipes[key], key == "win")
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)


func play(key: String) -> void:
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _streams[key]
	p.pitch_scale = randf_range(0.94, 1.06)
	p.play()


func _synth(r: Array, stepped: bool) -> AudioStreamWAV:
	var count := int(r[0] * RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	var angle := 0.0
	var hiss := 0.0
	for i in count:
		var t := float(i) / count
		var hz := lerpf(r[1], r[2], t)
		if stepped:
			hz = [523.0, 659.0, 784.0, 1046.0][mini(int(t * 4), 3)]
		angle += TAU * hz / RATE
		hiss = lerpf(hiss, randf_range(-1, 1), 0.5)
		var wave := sin(angle) + 0.3 * sin(angle * 2.0)
		var value: float = lerpf(wave, hiss * 2.0, r[3]) * r[4] * minf(t * 30.0, 1.0) * pow(1.0 - t, 1.5)
		data.encode_s16(i * 2, int(clampf(value, -1, 1) * 32000))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.data = data
	return s
