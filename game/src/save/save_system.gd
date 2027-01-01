extends Node
## Persistent progression, stored as JSON with a backup copy. Autoload "Save".

const MAX_LEVEL := 20
const EVOLVE_LEVELS := {2: 7, 3: 14}

var path := "user://save.json"
var data: Dictionary = {}

const ACHIEVEMENTS := [
	{"id": "first_win", "name": "نخستین پیروزی", "desc": "یک مبارزه را ببر.", "stat": "wins", "goal": 1, "reward": 100},
	{"id": "wins10", "name": "جنگجوی میدان", "desc": "۱۰ مبارزه را ببر.", "stat": "wins", "goal": 10, "reward": 300},
	{"id": "wins50", "name": "افسانه‌ی میدان", "desc": "۵۰ مبارزه را ببر.", "stat": "wins", "goal": 50, "reward": 1200},
	{"id": "ult25", "name": "استاد ضربه‌ی نهایی", "desc": "۲۵ بار توانایی نهایی را اجرا کن.", "stat": "ultimates", "goal": 25, "reward": 250},
	{"id": "dmg50k", "name": "کوبنده", "desc": "در مجموع ۵۰٬۰۰۰ آسیب بزن.", "stat": "damage", "goal": 50000, "reward": 500},
	{"id": "collect25", "name": "دوستدار پت‌ها", "desc": "۲۵ پت داشته باش.", "stat": "owned", "goal": 25, "reward": 400},
	{"id": "collect60", "name": "مجموعه‌دار", "desc": "۶۰ پت داشته باش.", "stat": "owned", "goal": 60, "reward": 1500},
	{"id": "evolve1", "name": "دگرگونی", "desc": "یک پت را تکامل بده.", "stat": "evolutions", "goal": 1, "reward": 200},
	{"id": "boss3", "name": "شکارچی غول", "desc": "۳ غول را شکست بده.", "stat": "boss_wins", "goal": 3, "reward": 500},
	{"id": "wave10", "name": "جان‌سخت", "desc": "در بقا به موج دهم برس.", "stat": "best_wave", "goal": 10, "reward": 600},
	{"id": "tourney", "name": "قهرمان جام", "desc": "یک جام حذفی را ببر.", "stat": "tournaments", "goal": 1, "reward": 700},
	{"id": "friend", "name": "رقابت دوستانه", "desc": "یک مبارزه‌ی دونفره انجام بده.", "stat": "mp_matches", "goal": 1, "reward": 150},
]

func _ready() -> void:
	load_game()

func defaults() -> Dictionary:
	var owned := []
	for e in Elements.ORDER:
		for p in PetDB.all():
			if p.element == e and p.rarity == 0:
				owned.append(p.id)
				break
	return {
		"version": 1, "coins": 500, "xp": 0, "selected": owned[0], "owned": owned, "levels": {}, "stages": {},
		"cosmetics": {}, "achievements": [], "history": [], "daily": {}, "tutorial_seen": false,
		"stats": {"matches": 0, "wins": 0, "losses": 0, "damage": 0, "ultimates": 0, "evolutions": 0, "boss_wins": 0, "best_wave": 0, "tournaments": 0, "mp_matches": 0},
		"settings": {"music": 0.6, "sfx": 0.8, "quality": 1, "fps": 0, "shake": true, "numbers": true, "stick_fixed": true},
	}

func load_game() -> void:
	data = defaults()
	for file in [path, path + ".bak"]:
		if not FileAccess.file_exists(file):
			continue
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
		if parsed is Dictionary:
			_merge(data, parsed)
			break
	# JSON turns every number into a float.
	data.owned = data.owned.map(func(x): return int(x))
	# Migrate the former default low preset (0) to the new low preset (1).
	if int(data.settings.get("quality", 1)) == 0:
		data.settings.quality = 1
	data.selected = int(data.selected)
	data.coins = int(data.coins)
	data.xp = int(data.xp)

func _merge(base: Dictionary, over: Dictionary) -> void:
	for k in over:
		if base.has(k) and base[k] is Dictionary and over[k] is Dictionary:
			_merge(base[k], over[k])
		else:
			base[k] = over[k]

func save_game() -> void:
	if FileAccess.file_exists(path):
		DirAccess.copy_absolute(path, path + ".bak")
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))
		f.close()

func player_level() -> int:
	return 1 + int(sqrt(data.xp / 120.0))

func owns(id: int) -> bool:
	return data.owned.has(id)

func pet_level(id: int) -> int:
	return int(data.levels.get(str(id), 1))

func pet_stage(id: int) -> int:
	return int(data.stages.get(str(id), 1))

func cosmetic(id: int) -> Dictionary:
	var c: Dictionary = data.cosmetics.get(str(id), {})
	return {"skin": int(c.get("skin", 0)), "hat": str(c.get("hat", "none")), "alt": bool(c.get("alt", false))}

func set_cosmetic(id: int, key: String, value: Variant) -> void:
	var c := cosmetic(id)
	c[key] = value
	data.cosmetics[str(id)] = c
	save_game()

func buy(id: int) -> bool:
	var price: int = PetDB.PRICES[PetDB.get_pet(id).rarity]
	if owns(id) or data.coins < price:
		return false
	data.coins -= price
	data.owned.append(id)
	check_achievements()
	save_game()
	return true

func upgrade_cost(id: int) -> int:
	return 40 + pet_level(id) * 40

func upgrade(id: int) -> bool:
	var cost := upgrade_cost(id)
	if not owns(id) or pet_level(id) >= MAX_LEVEL or data.coins < cost:
		return false
	data.coins -= cost
	data.levels[str(id)] = pet_level(id) + 1
	save_game()
	return true

func evolve_cost(id: int) -> int:
	return 300 if pet_stage(id) == 1 else 800

func can_evolve(id: int) -> bool:
	var next := pet_stage(id) + 1
	return owns(id) and next <= 3 and pet_level(id) >= EVOLVE_LEVELS[next]

func evolve(id: int) -> bool:
	if not can_evolve(id) or data.coins < evolve_cost(id):
		return false
	data.coins -= evolve_cost(id)
	data.stages[str(id)] = pet_stage(id) + 1
	data.stats.evolutions = int(data.stats.evolutions) + 1
	check_achievements()
	save_game()
	return true

func stat_value(key: String) -> int:
	if key == "owned":
		return data.owned.size()
	return int(data.stats.get(key, 0))

func check_achievements() -> Array:
	var fresh := []
	for a in ACHIEVEMENTS:
		if not data.achievements.has(a.id) and stat_value(a.stat) >= a.goal:
			data.achievements.append(a.id)
			data.coins += a.reward
			fresh.append(a)
	return fresh

func today() -> String:
	return Time.get_date_string_from_system()

## Three offline challenges derived from the current date.
func daily() -> Dictionary:
	if data.daily.get("date", "") != today():
		var rng := RandomNumberGenerator.new()
		rng.seed = today().hash()
		var element: String = Elements.ORDER[rng.randi() % 12]
		var pool := [
			{"type": "wins", "goal": 2 + rng.randi() % 3, "reward": 220, "text": "%s مبارزه را ببر."},
			{"type": "ultimates", "goal": 3 + rng.randi() % 4, "reward": 160, "text": "%s بار توانایی نهایی اجرا کن."},
			{"type": "damage", "goal": 4000 + 1000 * (rng.randi() % 4), "reward": 180, "text": "%s آسیب وارد کن."},
			{"type": "matches", "goal": 3 + rng.randi() % 3, "reward": 140, "text": "%s مبارزه انجام بده."},
			{"type": "element", "goal": 1, "element": element, "reward": 260, "text": "با پتی از تیره‌ی " + Elements.title(element) + " %s بار ببر."},
		]
		var picks := []
		while picks.size() < 3:
			var c: Dictionary = pool[rng.randi() % pool.size()]
			if not picks.has(c):
				c["progress"] = 0
				c["done"] = false
				picks.append(c)
		data.daily = {"date": today(), "list": picks}
		save_game()
	return data.daily

## Called once after each finished match.
func record_match(r: Dictionary) -> Dictionary:
	var s: Dictionary = data.stats
	var won: bool = r.get("won", false)
	s.matches = int(s.matches) + 1
	if won:
		s.wins = int(s.wins) + 1
	else:
		s.losses = int(s.losses) + 1
	s.damage = int(s.damage) + int(r.get("damage", 0))
	s.ultimates = int(s.ultimates) + int(r.get("ultimates", 0))
	var mode: String = r.get("mode", "ai")
	if mode == "boss" and won:
		s.boss_wins = int(s.boss_wins) + 1
	if mode == "survival":
		s.best_wave = maxi(int(s.best_wave), int(r.get("wave", 0)))
	if mode in ["host", "client"]:
		s.mp_matches = int(s.mp_matches) + 1
	if r.get("champion", false):
		s.tournaments = int(s.tournaments) + 1
	var coins := 30
	if won:
		coins += {"ai": 60, "boss": 180, "tournament": 90, "challenge": 110, "host": 70, "client": 70}.get(mode, 60)
		coins += int(r.get("difficulty", 1)) * 20
	if mode == "survival":
		coins += int(r.get("wave", 0)) * 35
	if r.get("champion", false):
		coins += 400
	var xp := 40 + (60 if won else 0)
	data.coins += coins
	data.xp += xp
	var daily_coins := 0
	for c in daily().list:
		if c.done:
			continue
		match c.type:
			"wins": c.progress += 1 if won else 0
			"ultimates": c.progress += int(r.get("ultimates", 0))
			"damage": c.progress += int(r.get("damage", 0))
			"matches": c.progress += 1
			"element": c.progress += 1 if won and r.get("element", "") == c.element else 0
		if c.progress >= c.goal:
			c.done = true
			daily_coins += int(c.reward)
	data.coins += daily_coins
	data.history.push_front({"date": today(), "mode": mode, "pet": r.get("pet", 0), "foe": r.get("foe", 0), "won": won})
	if data.history.size() > 30:
		data.history.resize(30)
	var fresh := check_achievements()
	save_game()
	return {"coins": coins + daily_coins, "xp": xp, "achievements": fresh}
