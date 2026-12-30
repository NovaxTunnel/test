extends Node
## موسیقی (با محو متقاطع)، صدای محیط و استخر پخش‌کننده‌ی افکت‌ها.

const SFX := ["jump", "double", "walljump", "land", "step", "dash", "slide", "slash", "hit", "enemy_fade", "hurt", "die",
	"coin", "key", "lever", "door", "checkpoint", "bounce", "crumble", "shield", "time", "win", "ui", "buy", "boss_roar", "shoot", "boom"]
const AMBIENT := ["wind", "wind", "wind", "fire", "rain", "night", "night", "wind", "wind", "night"]

var _streams := {}
var _pool: Array[AudioStreamPlayer] = []
var _next := 0
var _music: Array[AudioStreamPlayer] = []
var _cur := 0
var _track := ""
var _amb: AudioStreamPlayer
var _amb_name := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus: String in ["Music", "SFX"]:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, bus)
		AudioServer.set_bus_send(i, "Master")
	for n: String in SFX:
		_streams[n] = load("res://assets/audio/sfx/%s.ogg" % n)
	for i in 14:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_pool.append(p)
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = "Music"
		p.volume_db = -60
		add_child(p)
		_music.append(p)
	_amb = AudioStreamPlayer.new()
	_amb.bus = "SFX"
	_amb.volume_db = -14
	add_child(_amb)
	apply_volumes()

func apply_volumes() -> void:
	for pair: Array in [["Music", "music"], ["SFX", "sfx"]]:
		var i := AudioServer.get_bus_index(pair[0])
		var v: float = SaveData.setting(pair[1])
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.0001)))
		AudioServer.set_bus_mute(i, v <= 0.01)

func play(name: String, pitch := 1.0, volume_db := 0.0) -> void:
	if not _streams.has(name):
		return
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = _streams[name]
	p.pitch_scale = pitch
	p.volume_db = volume_db
	p.play()

func music(name: String) -> void:
	if name == _track:
		return
	_track = name
	var old := _music[_cur]
	_cur = 1 - _cur
	var p := _music[_cur]
	var s: AudioStreamOggVorbis = load("res://assets/audio/music/%s.ogg" % name)
	s.loop = true
	p.stream = s
	p.volume_db = -40
	p.play()
	var tw := create_tween().set_parallel()
	tw.tween_property(p, "volume_db", -5.0, 1.2)
	tw.tween_property(old, "volume_db", -60.0, 1.2)
	tw.chain().tween_callback(old.stop)

func ambient(name: String) -> void:
	if name == _amb_name:
		return
	_amb_name = name
	if name == "":
		_amb.stop()
		return
	var s: AudioStreamOggVorbis = load("res://assets/audio/amb/%s.ogg" % name)
	s.loop = true
	_amb.stream = s
	_amb.play()
