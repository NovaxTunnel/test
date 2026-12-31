extends Node
## Fully synthesised audio (no external files). Autoload "Audio".
## Every pet gets its own voice from its model seed.

const RATE := 22050
const ELEMENT_PITCH := {"fire": 180.0, "ice": 880.0, "lightning": 620.0, "nature": 330.0, "earth": 90.0, "water": 420.0,
	"wind": 500.0, "shadow": 130.0, "light": 740.0, "crystal": 990.0, "cosmic": 260.0, "mystic": 560.0}

var _cache := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _music: AudioStreamPlayer
var _music_key := ""
var _thread: Thread

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 12:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_music = AudioStreamPlayer.new()
	add_child(_music)

func _exit_tree() -> void:
	if _thread:
		_thread.wait_to_finish()

func _wav(samples: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = samples.size()
	return w

func _tone(f0: float, f1: float, dur: float, noise: float, shape: int, vibrato := 0.0, seed_value := 1) -> AudioStreamWAV:
	var n := int(RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var phase := 0.0
	var low := 0.0
	for i in n:
		var t := float(i) / n
		var f := lerpf(f0, f1, t) * (1.0 + sin(t * dur * TAU * 11.0) * vibrato)
		phase += f / RATE
		var s := 0.0
		match shape:
			0: s = sin(phase * TAU)
			1: s = 1.0 - 4.0 * absf(fposmod(phase, 1.0) - 0.5)
			2: s = 0.55 if fposmod(phase, 1.0) < 0.3 else -0.55
		low = lerpf(low, rng.randf_range(-1.0, 1.0), clampf(f / 2500.0, 0.03, 0.8))
		var env := minf(1.0, i / (RATE * 0.006)) * pow(1.0 - t, 1.6)
		out[i] = (s * (1.0 - noise) + low * noise * 1.6) * env * 0.55
	return _wav(out)

func _play(key: String, factory: Callable, volume := 0.0, pitch := 1.0) -> void:
	var vol: float = Save.data.settings.sfx
	if vol <= 0.01:
		return
	if not _cache.has(key):
		_cache[key] = factory.call()
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _cache[key]
	p.volume_db = linear_to_db(vol) + volume
	p.pitch_scale = pitch
	p.play()

func ui(kind := "click") -> void:
	match kind:
		"click": _play("click", func(): return _tone(520, 880, 0.07, 0.0, 1), -6)
		"back": _play("back", func(): return _tone(600, 320, 0.09, 0.0, 1), -6)
		"error": _play("error", func(): return _tone(220, 150, 0.25, 0.05, 2), -8)
		"reward": _play("reward", func(): return _tone(660, 1320, 0.4, 0.0, 1, 0.02), -4)
		"win": _play("win", func(): return _jingle([523.0, 659.0, 784.0, 1046.0]))
		"lose": _play("lose", func(): return _jingle([440.0, 392.0, 330.0, 262.0]))
		"count": _play("count", func(): return _tone(440, 440, 0.16, 0.0, 0))
		"go": _play("go", func(): return _tone(880, 880, 0.35, 0.0, 1))

func _jingle(notes: Array) -> AudioStreamWAV:
	var out := PackedFloat32Array()
	for f in notes:
		var n := int(RATE * 0.18)
		for i in n:
			var t := float(i) / RATE
			out.append((sin(t * TAU * f) + 0.3 * sin(t * TAU * f * 2.0)) * 0.35 * (1.0 - float(i) / n * 0.7))
	return _wav(out)

## Unique chirp per pet.
func voice(pet: PetDef, volume := -4.0) -> void:
	_play("voice%d" % pet.id, func():
		var rng := RandomNumberGenerator.new()
		rng.seed = pet.model_seed
		var base: float = lerpf(ELEMENT_PITCH[pet.element], 520.0, 0.5) * rng.randf_range(0.6, 1.5)
		if pet.role == "tank":
			base *= 0.55
		return _tone(base, base * rng.randf_range(0.55, 1.9), rng.randf_range(0.18, 0.42), 0.06, rng.randi() % 3, rng.randf_range(0.02, 0.18), pet.model_seed), volume)

func ability(pet: PetDef, kind: String, volume := -8.0) -> void:
	_play("ab%d_%s" % [pet.id, kind], func():
		var base: float = ELEMENT_PITCH[pet.element] * (1.0 + (pet.id % 9) * 0.035)
		var noisy := 0.65 if pet.element in ["fire", "wind", "earth", "water"] else 0.2
		var dur := 0.2
		var up := 0.5
		if kind in ["nova", "storm", "rain", "beam", "legion", "domain"]:
			dur = 0.85
			up = 2.4
		elif kind in ["shield", "heal", "barrier", "mirror", "armor"]:
			dur = 0.4
			up = 1.8
			noisy *= 0.3
		elif kind in ["dash", "blink", "leap", "sprint", "phase", "dodge"]:
			dur = 0.18
			up = 1.6
			noisy = 0.8
		return _tone(base, base * up, dur, noisy, 1 if kind.length() % 2 == 0 else 0, 0.04, pet.model_seed + kind.hash()), volume)

func impact(element: String, volume := -10.0) -> void:
	_play("imp_" + element, func(): return _tone(ELEMENT_PITCH[element] * 0.7, 50.0, 0.14, 0.6, 2), volume, randf_range(0.9, 1.1))

# --- music -----------------------------------------------------------------

## Generates a looping theme on a worker thread so loading never stalls.
func music(key: String, seed_value: int, tense := false) -> void:
	_music.volume_db = linear_to_db(maxf(0.001, Save.data.settings.music)) - 10.0
	if Save.data.settings.music <= 0.01:
		_music.stop()
		_music_key = ""
		return
	if key == _music_key:
		return
	_music_key = key
	if _cache.has("music_" + key):
		_music.stream = _cache["music_" + key]
		_music.play()
		return
	if _thread:
		_thread.wait_to_finish()
	_thread = Thread.new()
	_thread.start(_compose.bind(key, seed_value, tense))

func _compose(key: String, seed_value: int, tense: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var beat := 0.24 if tense else 0.33
	var steps := 32
	var scale_notes := [0, 3, 5, 7, 10] if tense else [0, 2, 4, 7, 9]
	var root := 196.0 * pow(2.0, (seed_value % 7) / 12.0)
	var step_n := int(RATE * beat)
	var out := PackedFloat32Array()
	out.resize(step_n * steps)
	var chords := [0, -4, -7, -2] if tense else [0, -3, -7, -5]
	for s in steps:
		var bar := s / 8
		var note: int = scale_notes[rng.randi() % 5] + (12 if rng.randf() < 0.4 else 0)
		var f := root * pow(2.0, (note + 12) / 12.0)
		var bass := root * 0.5 * pow(2.0, chords[bar] / 12.0)
		var rest := rng.randf() < 0.22
		for i in step_n:
			var t := float(i) / RATE
			var u := float(i) / step_n
			var v := 0.0
			if not rest:
				v += (sin(t * TAU * f) + 0.25 * sin(t * TAU * f * 3.0)) * 0.16 * pow(1.0 - u, 2.0) * minf(1.0, u * 30.0)
			v += sin(t * TAU * bass) * 0.22 * (1.0 - u * 0.6) * minf(1.0, u * 20.0) * minf(1.0, (1.0 - u) * 20.0)
			v += sin(t * TAU * bass * 3.0) * 0.04 * (1.0 - u)
			if s % 2 == 0:
				v += sin(TAU * (60.0 * t - 90.0 * t * t)) * 0.3 * maxf(0.0, 1.0 - u * 3.0)
			out[s * step_n + i] = v
	_music_ready.call_deferred(key, _wav(out, true))

func _music_ready(key: String, stream: AudioStreamWAV) -> void:
	_cache["music_" + key] = stream
	if key == _music_key:
		_music.stream = stream
		_music.play()

func apply_volume() -> void:
	_music.volume_db = linear_to_db(maxf(0.001, Save.data.settings.music)) - 10.0
	if Save.data.settings.music <= 0.01:
		_music.stop()
		_music_key = ""
