extends Node
## Global state: localisation helpers, settings, progress, save system, events.

signal notify(text: String)
signal settings_changed
signal money_changed
signal achievement(id: String)

const SETTINGS_PATH := "user://settings.cfg"
const PRESETS := [
	{"scale": 0.6, "shadows": 0, "radius": 1, "traffic": 6, "peds": 6, "msaa": 0, "glow": false, "far": 350.0, "rain": 500},
	{"scale": 0.75, "shadows": 1, "radius": 2, "traffic": 10, "peds": 10, "msaa": 0, "glow": true, "far": 520.0, "rain": 900},
	{"scale": 0.9, "shadows": 2, "radius": 2, "traffic": 14, "peds": 16, "msaa": 1, "glow": true, "far": 800.0, "rain": 1600},
	{"scale": 1.0, "shadows": 2, "radius": 3, "traffic": 20, "peds": 24, "msaa": 2, "glow": true, "far": 1400.0, "rain": 2600},
]
const ACHIEVEMENTS := ["A_FIRST_DRIVE", "A_TILES_10", "A_TILES_ALL", "A_STORY", "A_TAXI", "A_SPEED", "A_WALK"]

var settings := {"preset": 1, "scale": 0.75, "shadows": 1, "fps": false, "music": 0.6, "sfx": 0.8, "sens": 1.0, "weather": 0, "msaa": 0, "smooth": true}
var state := {}
var pending_load := {}

func _ready() -> void:
	TranslationServer.set_locale("fa")
	load_settings()
	reset_state()

func reset_state() -> void:
	state = {
		"money": 500000, "mission": 0, "step": 0, "tiles": [], "ach": [], "time": 9.5,
		"pos": [], "yaw": 0.0, "car": [], "car_yaw": 0.0, "fuel": 1.0, "in_car": false,
		"paint": 0, "taxi_count": 0, "walked": 0.0, "messages": [], "tutorial": false, "gear": [], "selected_gadget": "fire_orb",
	}

## Converts western digits to Persian digits.
func fa(value) -> String:
	var s := str(value)
	var digits := ["۰", "۱", "۲", "۳", "۴", "۵", "۶", "۷", "۸", "۹"]
	for i in 10:
		s = s.replace(str(i), digits[i])
	return s.replace(".", "٫")

func money_text(amount: int) -> String:
	var s := str(absi(amount))
	var out := ""
	while s.length() > 3:
		out = "٬" + s.right(3) + out
		s = s.left(s.length() - 3)
	return fa(s + out)

func say(key: String, args: Array = []) -> void:
	var text := tr(key)
	if not args.is_empty():
		text = text % args
	notify.emit(text)

func add_money(v: int) -> void:
	state.money = maxi(0, int(state.money) + v)
	money_changed.emit()

func spend(v: int) -> bool:
	if int(state.money) < v:
		say("N_NO_MONEY")
		return false
	add_money(-v)
	return true

func unlock(id: String) -> void:
	if id in state.ach:
		return
	state.ach.append(id)
	say("N_ACH", [tr(id)])
	achievement.emit(id)

# ---------------------------------------------------------------- settings
func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		for k in settings.keys():
			settings[k] = cfg.get_value("s", k, settings[k])

func save_settings() -> void:
	var cfg := ConfigFile.new()
	for k in settings.keys():
		cfg.set_value("s", k, settings[k])
	cfg.save(SETTINGS_PATH)

func apply_preset(i: int) -> void:
	settings.preset = clampi(i, 0, 3)
	settings.scale = PRESETS[settings.preset].scale
	settings.shadows = PRESETS[settings.preset].shadows
	commit_settings()

func commit_settings() -> void:
	save_settings()
	settings_changed.emit()

func preset() -> Dictionary:
	return PRESETS[clampi(int(settings.preset), 0, 3)]

# ---------------------------------------------------------------- save / load
func slot_path(slot: int) -> String:
	return "user://save_%d.json" % slot

func save_game(slot: int) -> bool:
	var f := FileAccess.open(slot_path(slot), FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(state))
	return true

func read_slot(slot: int) -> Dictionary:
	if not FileAccess.file_exists(slot_path(slot)):
		return {}
	var data = JSON.parse_string(FileAccess.get_file_as_string(slot_path(slot)))
	if data is Dictionary and data.has("money") and data.has("mission"):
		return data
	return {}

func load_game(slot: int) -> bool:
	var data := read_slot(slot)
	if data.is_empty():
		return false
	reset_state()
	for k in data.keys():
		state[k] = data[k]
	state.money = int(state.money)
	state.mission = int(state.mission)
	state.step = int(state.step)
	state.tiles = state.tiles.map(func(v): return int(v))
	return true

func latest_slot() -> int:
	var best := -1
	var t := 0
	for i in 4:
		if not read_slot(i).is_empty():
			var m := FileAccess.get_modified_time(slot_path(i))
			if m >= t:
				t = m
				best = i
	return best
