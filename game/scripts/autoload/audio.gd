extends Node
## Pooled sound effects, looping ambience layers and music.

var loops := {}
var pool: Array[AudioStreamPlayer] = []
var next := 0
var cache := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		pool.append(p)
	for n in ["music", "city", "rain", "sea", "birds", "engine"]:
		var p := AudioStreamPlayer.new()
		var s := _stream(n)
		if s is AudioStreamWAV:
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			s.loop_end = int(s.get_length() * s.mix_rate) - 1
		p.stream = s
		p.volume_db = -80.0
		add_child(p)
		loops[n] = p

func _stream(n: String) -> AudioStream:
	if not cache.has(n):
		cache[n] = load("res://assets/audio/%s.wav" % n)
	return cache[n]

func play(n: String, volume := 1.0, pitch := 1.0) -> void:
	var p := pool[next]
	next = (next + 1) % pool.size()
	p.stream = _stream(n)
	p.volume_db = linear_to_db(maxf(0.0001, volume * float(G.settings.sfx)))
	p.pitch_scale = pitch
	p.play()

func layer(n: String, volume: float, pitch := 1.0) -> void:
	var p: AudioStreamPlayer = loops[n]
	var master := float(G.settings.music if n == "music" else G.settings.sfx)
	var v := volume * master
	if v < 0.005:
		p.stop()
		return
	p.volume_db = linear_to_db(v)
	p.pitch_scale = pitch
	if not p.playing:
		p.play()

func silence_world() -> void:
	for n in ["city", "rain", "sea", "birds", "engine"]:
		loops[n].stop()
