extends Node
## ذخیره‌ی پیشرفت، ارتقاها، دستاوردها، مأموریت روزانه و تنظیمات.
## نوشتن روی دیسک با تأخیر و در Thread جدا انجام می‌شود تا هیچ فریمی متوقف نشود.

signal achievement_unlocked(title: String)

const PATH := "user://save.json"
const UPGRADES := {
	"vitality": {"name": "جانِ فانوس", "desc": "یک قلب بیشتر در هر مرحله", "max": 3, "cost": [120, 320, 700]},
	"dash": {"name": "گامِ باد", "desc": "زمان انتظار جهش سریع ۱۵٪ کمتر", "max": 3, "cost": [100, 260, 600]},
	"air": {"name": "پرِ سیمرغ", "desc": "یک پرش هوایی اضافه", "max": 1, "cost": [900]},
	"blade": {"name": "تیغه‌ی سپیده", "desc": "برد ضربه‌ی نور بیشتر", "max": 3, "cost": [150, 350, 650]},
	"shield": {"name": "سپر نور", "desc": "یک آسیب را دفع می‌کند (باز شدن، سپس مدت بیشتر)", "max": 3, "cost": [200, 300, 500]},
	"time": {"name": "پرده‌ی زمان", "desc": "دنیا کند می‌شود (باز شدن، سپس مدت بیشتر)", "max": 3, "cost": [350, 400, 600]},
	"magnet": {"name": "آهنربای بلور", "desc": "بلورها از فاصله جذب می‌شوند", "max": 3, "cost": [80, 180, 360]},
}
const SKINS := {
	"ember": {"name": "شال سرخ", "color": "e0515f", "cost": 0},
	"azure": {"name": "شال فیروزه", "color": "35c8e0", "cost": 150},
	"gold": {"name": "شال زرین", "color": "ffc648", "cost": 300},
	"jade": {"name": "شال یشمی", "color": "5fe08a", "cost": 300},
	"violet": {"name": "شال ارغوان", "color": "b06cff", "cost": 450},
	"snow": {"name": "شال برفی", "color": "eef6ff", "cost": 600},
	"rose": {"name": "شال گلبهی", "color": "ff8ac2", "cost": 600},
	"night": {"name": "شال شب", "color": "4a5cff", "cost": 900},
}
const ACHIEVEMENTS := {
	"first": ["نخستین گام", "levels", 1], "ten": ["ره‌پو", "levels", 10], "fifty": ["پیک سپیده", "levels", 50],
	"hundred": ["نیمه‌ی راه", "levels", 100], "all": ["فانوس‌بان کامل", "levels", 200],
	"coins500": ["گردآورنده", "coins", 500], "coins5000": ["گنج‌دار", "coins", 5000],
	"foes50": ["سایه‌زدا", "enemies", 50], "foes500": ["روشنگر", "enemies", 500],
	"boss1": ["نگهبان‌شکن", "bosses", 1], "boss10": ["ده تکه‌ی نور", "bosses", 10],
	"stars100": ["ستاره‌چین", "stars", 100], "stars600": ["آسمان پرستاره", "stars", 600],
	"srank": ["استاد", "sranks", 1], "srank25": ["افسانه", "sranks", 25],
	"secret1": ["رازیاب", "secrets", 1], "secret10": ["دانای رازها", "secrets", 10],
	"scroll20": ["کتابدار", "scrolls", 20], "dash1000": ["تندباد", "dashes", 1000], "daily10": ["وفادار", "dailies", 10],
}
const MISSION_TYPES := [
	["coins", "بلور جمع کن", [60, 100, 150]], ["enemies", "سایه را محو کن", [8, 15, 25]],
	["levels", "مرحله را تمام کن", [2, 3, 5]], ["dashes", "بار جهش سریع کن", [20, 40, 60]],
	["stars", "ستاره بگیر", [4, 6, 9]], ["flawless", "مرحله را بدون سقوط تمام کن", [1, 2, 3]],
]
const DEFAULTS := {
	"v": 1, "coins": 0, "charms": 1, "stars": {}, "best": {}, "rank": {}, "upgrades": {}, "skins": ["ember"], "skin": "ember",
	"scrolls": {}, "relics": {}, "quests": {}, "seen": {}, "ach": {}, "last": "w01_l01",
	"stats": {"coins": 0, "enemies": 0, "bosses": 0, "dashes": 0, "dailies": 0},
	"daily": {"date": "", "missions": []},
	"settings": {"music": 0.7, "sfx": 0.9, "quality": "auto", "fps": 60, "shake": true, "vibrate": true, "perf": false,
		"opacity": 0.65, "controls": {}},
}

var data: Dictionary = {}
var index: Dictionary = {}
var by_id := {}
var _dirty := 0.0
var _task := -1

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	index = JSON.parse_string(FileAccess.get_file_as_string("res://data/levels_index.json"))
	for l: Dictionary in index.levels:
		by_id[l.id] = l
	load_game()
	refresh_daily()

func load_game() -> void:
	data = DEFAULTS.duplicate(true)
	for p: String in [PATH, PATH + ".bak"]:
		if not FileAccess.file_exists(p):
			continue
		var json := JSON.new()
		var d: Variant = json.data if json.parse(FileAccess.get_file_as_string(p)) == OK else null
		if d is Dictionary:
			_merge(data, d)
			break

func _merge(base: Dictionary, over: Dictionary) -> void:
	for k: Variant in over:
		if base.has(k) and base[k] is Dictionary and over[k] is Dictionary:
			_merge(base[k], over[k])
		else:
			base[k] = over[k]

func save() -> void:
	if _dirty <= 0.0:
		_dirty = 0.5

func _process(delta: float) -> void:
	if _dirty > 0.0:
		_dirty -= delta
		if _dirty <= 0.0:
			flush(false)

func flush(wait := true) -> void:
	_dirty = 0.0
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	var text := JSON.stringify(data)
	_task = WorkerThreadPool.add_task(_write.bind(text))
	if wait:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1

func _write(text: String) -> void:
	var f := FileAccess.open(PATH + ".tmp", FileAccess.WRITE)
	if f == null:
		return
	f.store_string(text)
	f.close()
	if FileAccess.file_exists(PATH):
		DirAccess.rename_absolute(PATH, PATH + ".bak")
	DirAccess.rename_absolute(PATH + ".tmp", PATH)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_EXIT_TREE:
		if not data.is_empty():
			flush()

# ---------- پیشرفت ----------
func setting(key: String) -> Variant:
	return data.settings[key]

func upgrade(key: String) -> int:
	return int(data.upgrades.get(key, 0))

func stars(id: String) -> int:
	return int(data.stars.get(id, 0))

func level_id(world: int, idx: int) -> String:
	return "w%02d_l%02d" % [world + 1, idx + 1]

func world_stars(world: int) -> int:
	var n := 0
	for i in 23:
		n += stars(level_id(world, i))
	return n

func total_stars() -> int:
	var n := 0
	for v: Variant in data.stars.values():
		n += int(v)
	return n

func world_unlocked(world: int) -> bool:
	return world == 0 or stars(level_id(world - 1, 19)) > 0

func level_unlocked(world: int, idx: int) -> bool:
	if not world_unlocked(world):
		return false
	match idx:
		20: return data.relics.has(str(world))
		21: return world_stars(world) >= 36
		22: return stars(level_id(world, 19)) > 0
	return idx == 0 or stars(level_id(world, idx - 1)) > 0

func lock_hint(idx: int) -> String:
	match idx:
		20: return "نشان راز را در مرحله‌ی ۷ پیدا کن"
		21: return "۳۶ ستاره در این دنیا جمع کن"
		22: return "نگهبان دنیا را شکست بده"
	return "مرحله‌ی قبل را تمام کن"

func next_level(id: String) -> String:
	var l: Dictionary = by_id[id]
	var w := int(l.world)
	var i := int(l.index)
	if i < 19:
		return level_id(w, i + 1)
	if i == 19 and w < 9:
		return level_id(w + 1, 0)
	return ""

## ثبت نتیجه‌ی مرحله؛ پاداش و رتبه را برمی‌گرداند.
func complete_level(id: String, r: Dictionary) -> Dictionary:
	var l: Dictionary = by_id[id]
	var st := 1
	if r.coins >= int(ceil(float(l.coins) * 0.8)):
		st += 1
	if r.deaths == 0 and r.time <= float(l.par):
		st += 1
	var rank := "C"
	if st == 2: rank = "B"
	if st == 3: rank = "S" if r.time <= float(l.par) * 0.75 else "A"
	var first := stars(id) == 0
	var bonus: int = (st - stars(id)) * 10 if st > stars(id) else 0
	data.stars[id] = maxi(st, stars(id))
	if "SABC".find(rank) < "SABC".find(str(data.rank.get(id, "C"))) or not data.rank.has(id):
		data.rank[id] = rank
	if not data.best.has(id) or r.time < data.best[id]:
		data.best[id] = snappedf(r.time, 0.01)
	data.coins += int(r.coins) + bonus
	for s: String in r.scrolls:
		data.scrolls[s] = true
	if r.relic:
		data.relics[str(int(l.world))] = true
	if l.kind == "boss" and first:
		data.stats.bosses += 1
	_mission("levels", 1)
	if r.deaths == 0:
		_mission("flawless", 1)
	_mission("stars", st)
	data.last = id
	check_achievements()
	save()
	return {"stars": st, "rank": rank, "reward": int(r.coins) + bonus, "first": first}

func stat(key: String, n := 1) -> void:
	data.stats[key] = int(data.stats.get(key, 0)) + n
	_mission(key, n)

func achievement_value(kind: String) -> int:
	match kind:
		"levels": return data.stars.size()
		"stars": return total_stars()
		"sranks": return data.rank.values().count("S")
		"secrets": return data.relics.size()
		"scrolls": return data.scrolls.size()
	return int(data.stats.get(kind, 0))

func check_achievements() -> void:
	for k: String in ACHIEVEMENTS:
		if data.ach.has(k):
			continue
		var a: Array = ACHIEVEMENTS[k]
		if achievement_value(a[1]) >= a[2]:
			data.ach[k] = true
			data.coins += 50
			achievement_unlocked.emit(a[0])
			save()

# ---------- مأموریت روزانه (آفلاین، بر پایه‌ی تاریخ دستگاه) ----------
func refresh_daily() -> void:
	var today := Time.get_date_string_from_system()
	if data.daily.date == today and data.daily.missions.size() == 3:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(today)
	var pool := MISSION_TYPES.duplicate()
	var list: Array = []
	for i in 3:
		var m: Array = pool.pop_at(rng.randi() % pool.size())
		var tier := rng.randi() % 3
		list.append({"type": m[0], "text": m[1], "goal": m[2][tier], "progress": 0, "reward": 60 + tier * 40, "claimed": false})
	data.daily = {"date": today, "missions": list}
	save()

func _mission(type: String, n: int) -> void:
	for m: Dictionary in data.daily.missions:
		if m.type == type:
			m.progress = mini(int(m.goal), int(m.progress) + n)

func claim_mission(i: int) -> bool:
	var m: Dictionary = data.daily.missions[i]
	if m.claimed or int(m.progress) < int(m.goal):
		return false
	m.claimed = true
	data.coins += int(m.reward)
	data.stats.dailies += 1
	check_achievements()
	save()
	return true

# ---------- مأموریت‌های جانبی هر دنیا ----------
const SIDE_QUESTS := [
	{"key": "scrolls", "text": "۵ طومار خاطره را پیدا کن", "goal": 5, "reward": 200},
	{"key": "perfect", "text": "۱۰ مرحله را سه‌ستاره تمام کن", "goal": 10, "reward": 300},
	{"key": "relic", "text": "نشان راز را پیدا کن", "goal": 1, "reward": 150},
]

func quest_progress(world: int, key: String) -> int:
	if key == "relic":
		return int(data.relics.has(str(world)))
	var n := 0
	var prefix := "w%02d_" % (world + 1)
	var source: Dictionary = data.scrolls if key == "scrolls" else data.stars
	for id: String in source:
		if id.begins_with(prefix) and (key == "scrolls" or int(source[id]) == 3):
			n += 1
	return n

func claim_quest(world: int, i: int) -> bool:
	var q: Dictionary = SIDE_QUESTS[i]
	var id := "%d_%s" % [world, q.key]
	if data.quests.has(id) or quest_progress(world, q.key) < int(q.goal):
		return false
	data.quests[id] = true
	data.coins += int(q.reward)
	save()
	return true

# ---------- خرید ----------
func buy_upgrade(key: String) -> bool:
	var u: Dictionary = UPGRADES[key]
	var lv := upgrade(key)
	if lv >= int(u.max) or data.coins < int(u.cost[lv]):
		return false
	data.coins -= int(u.cost[lv])
	data.upgrades[key] = lv + 1
	save()
	return true

func buy_skin(key: String) -> bool:
	if key in data.skins:
		data.skin = key
		save()
		return true
	if data.coins < int(SKINS[key].cost):
		return false
	data.coins -= int(SKINS[key].cost)
	data.skins.append(key)
	data.skin = key
	save()
	return true

func buy_charm() -> bool:
	if data.coins < 80:
		return false
	data.coins -= 80
	data.charms += 1
	save()
	return true
