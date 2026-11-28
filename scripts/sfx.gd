extends Node
## Procedurally synthesized sound effects and ambience loops (no audio files needed).

const RATE := 22050
var streams := {}
var ambience := {}
var _pool: Array[AudioStreamPlayer3D] = []
var _pool2d: Array[AudioStreamPlayer] = []

var real := {}   # name -> Array[AudioStream] (CC0 recordings from assets/audio)

func _load_real() -> void:
	var f := FileAccess.open("res://assets/audio/manifest.json", FileAccess.READ)
	if f == null: return
	var m = JSON.parse_string(f.get_as_text())
	if not (m is Dictionary): return
	for name_ in m.sfx.keys():
		var arr: Array = []
		for file in m.sfx[name_]:
			var st = load("res://assets/audio/sfx/" + file)
			if st: arr.append(st)
		if arr.size() > 0: real[name_] = arr
	for file in m.amb:
		var st2 = load("res://assets/audio/amb/" + file)
		if st2 is AudioStreamOggVorbis:
			st2.loop = true
			ambience[file.get_basename()] = st2

func pick(name_: String) -> AudioStream:
	if real.has(name_):
		var arr: Array = real[name_]
		return arr[randi() % arr.size()]
	return streams.get(name_)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	streams["chop"] = _make(0.28, func(t, i): return _noise() * exp(-t * 30.0) * 0.9 + sin(t * TAU * 140.0) * exp(-t * 18.0) * 0.6)
	streams["hit"] = _make(0.2, func(t, i): return _noise() * exp(-t * 40.0) * 0.6 + sin(t * TAU * 90.0) * exp(-t * 20.0) * 0.5)
	streams["swing"] = _make(0.25, func(t, i): return _bandnoise(i, 0.3) * sin(PI * t / 0.25) * 0.5)
	streams["tree_fall"] = _make(1.6, func(t, i): return (sin(t * TAU * (60.0 + sin(t * 9.0) * 20.0)) * 0.25 + _bandnoise(i, 0.05) * 0.4) * clampf(t * 2.0, 0.0, 1.0) * exp(-t * 0.8))
	streams["tree_land"] = _make(1.2, func(t, i): return (_bandnoise(i, 0.04) * 1.2 + sin(t * TAU * 45.0) * 0.8) * exp(-t * 4.0))
	streams["pickup"] = _make(0.12, func(t, i): return sin(t * TAU * (600.0 + t * 2000.0)) * exp(-t * 30.0) * 0.35)
	streams["ui"] = _make(0.06, func(t, i): return sin(t * TAU * 900.0) * exp(-t * 60.0) * 0.3)
	streams["build"] = _make(0.35, func(t, i): return (_noise() * 0.5 + sin(t * TAU * 180.0) * 0.6) * exp(-t * 14.0))
	streams["step"] = _make(0.14, func(t, i): return _bandnoise(i, 0.25) * exp(-t * 35.0) * 0.5)
	streams["step_snow"] = _make(0.22, func(t, i): return _bandnoise(i, 0.5) * sin(PI * t / 0.22) * 0.4)
	streams["eat"] = _make(0.4, func(t, i): return _bandnoise(i, 0.4) * (0.5 + 0.5 * sin(t * TAU * 9.0)) * exp(-t * 3.0) * 0.4)
	streams["drink"] = _make(0.5, func(t, i): return sin(t * TAU * (300.0 + sin(t * TAU * 6.0) * 120.0)) * 0.25 * (0.5 + 0.5 * sin(t * TAU * 6.0)))
	streams["hurt"] = _make(0.3, func(t, i): return (sin(t * TAU * 160.0) * 0.5 + _noise() * 0.3) * exp(-t * 9.0))
	streams["gunshot"] = _make(1.4, func(t, i): return (_noise() * exp(-t * 12.0) * 1.0 + _bandnoise(i, 0.03) * exp(-t * 2.5) * 0.8))
	streams["ignite"] = _make(0.8, func(t, i): return _bandnoise(i, 0.6) * clampf(t * 6.0, 0.0, 1.0) * exp(-t * 3.0) * 0.6 + (_noise() * 0.6 if fmod(t, 0.13) < 0.01 else 0.0))
	streams["howl"] = _make(2.6, func(t, i): return sin(t * TAU * (380.0 + sin(t * 1.4) * 140.0 + t * 30.0)) * sin(PI * t / 2.6) * 0.35)
	streams["growl"] = _make(1.0, func(t, i): return (sin(t * TAU * 70.0 + sin(t * TAU * 11.0) * 3.0) * 0.5 + _bandnoise(i, 0.1) * 0.4) * sin(PI * t / 1.0) * 0.7)
	streams["creature"] = _make(1.2, func(t, i): return (sin(t * TAU * (210.0 - t * 80.0) + sin(t * TAU * 23.0) * 4.0) * 0.4 + _bandnoise(i, 0.2) * 0.3) * sin(PI * t / 1.2) * 0.7)
	streams["thunder"] = _make(3.5, func(t, i): return _bandnoise(i, 0.015) * (exp(-t * 1.2) + 0.4 * exp(-pow(t - 0.8, 2.0) * 6.0)) * 1.6)
	streams["door"] = _make(1.6, func(t, i): return (sin(t * TAU * 55.0) * 0.4 + _bandnoise(i, 0.1) * 0.5) * clampf(t * 3.0, 0.0, 1.0) * exp(-t * 1.0))
	streams["beep"] = _make(0.1, func(t, i): return sin(t * TAU * 1200.0) * 0.25)
	streams["error"] = _make(0.25, func(t, i): return sin(t * TAU * 180.0) * 0.3 * (1.0 if fmod(t, 0.1) < 0.07 else 0.0))
	streams["achievement"] = _make(1.0, func(t, i): return (sin(t * TAU * 523.0) * clampf(0.3 - t, 0.0, 0.3) + sin(t * TAU * 659.0) * clampf(t - 0.15, 0.0, 0.3) * clampf(0.7 - t, 0.0, 1.0) * 3.0 + sin(t * TAU * 784.0) * clampf(t - 0.3, 0.0, 0.3) * exp(-(t - 0.3) * 3.0)) * 0.9)
	ambience["wind"] = _loop(4.0, func(t, i): return _bandnoise(i, 0.02) * (0.6 + 0.4 * sin(t * TAU / 4.0)) * 0.7)
	ambience["rain"] = _loop(3.0, func(t, i): return (_noise() * 0.25 + _bandnoise(i, 0.4) * 0.3))
	ambience["ocean"] = _loop(6.0, func(t, i): return _bandnoise(i, 0.03) * pow(0.5 + 0.5 * sin(t * TAU / 6.0), 2.0) * 0.9)
	ambience["fire"] = _loop(3.0, func(t, i): return _bandnoise(i, 0.15) * 0.25 + (_noise() * 0.7 if randf() < 0.002 else 0.0))
	ambience["forest"] = _loop(8.0, func(t, i): return _bandnoise(i, 0.03) * 0.25 + (sin(t * TAU * (2800.0 + sin(t * 40.0) * 400.0)) * 0.08 * maxf(sin(t * TAU / 8.0 * 3.0) - 0.85, 0.0) * 6.0))
	ambience["cave"] = _loop(5.0, func(t, i): return _bandnoise(i, 0.01) * 0.5 + (sin(t * TAU * 900.0) * exp(-fmod(t, 2.3) * 10.0) * 0.1))
	_load_real()
	for i in 16:
		var p := AudioStreamPlayer3D.new()
		p.max_distance = 120.0; p.unit_size = 6.0
		add_child(p); _pool.append(p)
	for i in 10:
		var p2 := AudioStreamPlayer.new(); add_child(p2); _pool2d.append(p2)

var _b := [0.0, 0.0]
func _noise() -> float: return randf() * 2.0 - 1.0
func _bandnoise(_i: int, k: float) -> float:
	_b[0] += (randf() * 2.0 - 1.0 - _b[0]) * k
	_b[1] += (_b[0] - _b[1]) * k
	return _b[1] * (1.0 / sqrt(k)) * 0.7

func _make(dur: float, f: Callable) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var data := PackedByteArray(); data.resize(n * 2)
	for i in n:
		var s := clampf(float(f.call(float(i) / RATE, i)), -1.0, 1.0)
		data.encode_s16(i * 2, int(s * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	return w

func _loop(dur: float, f: Callable) -> AudioStreamWAV:
	var w := _make(dur, f)
	# crossfade ends to hide the seam
	var n := w.data.size() / 2
	var fade := int(0.25 * RATE)
	var d := w.data
	for i in fade:
		var a := float(i) / fade
		var s0 := d.decode_s16(i * 2); var s1 := d.decode_s16((n - fade + i) * 2)
		d.encode_s16(i * 2, int(s0 * a + s1 * (1.0 - a)))
	w.data = d.slice(0, (n - fade) * 2)
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = n - fade
	return w

func play(name_: String, vol_db: float = 0.0, pitch: float = 1.0) -> void:
	var st := pick(name_)
	if st == null: return
	for p in _pool2d:
		if not p.playing:
			p.stream = st; p.volume_db = vol_db; p.pitch_scale = pitch; p.play(); return

func play_at(name_: String, pos: Vector3, vol_db: float = 0.0, pitch: float = -1.0) -> void:
	var st := pick(name_)
	if st == null: return
	for p in _pool:
		if not p.playing:
			p.stream = st; p.volume_db = vol_db
			p.pitch_scale = pitch if pitch > 0.0 else randf_range(0.9, 1.1)
			p.global_position = pos; p.play(); return

func ambience_player(name_: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = ambience[name_]
	p.volume_db = -80.0
	p.autoplay = false
	add_child(p)
	return p

func ambience_3d(name_: String, pos: Vector3, parent: Node, vol: float = 0.0, dist: float = 25.0) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = ambience[name_]
	p.volume_db = vol
	p.max_distance = dist
	p.unit_size = 3.0
	parent.add_child(p)
	p.global_position = pos
	p.play()
	return p
