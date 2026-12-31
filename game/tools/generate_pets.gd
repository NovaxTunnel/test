extends SceneTree
## Generates res://resources/pets/*.tres from tools/catalog.gd.
## Run: godot --headless --path game -s tools/generate_pets.gd

const Catalog := preload("res://tools/catalog.gd")

const ADJ := {"fire": "آتشین", "ice": "یخی", "lightning": "برقی", "nature": "سبز", "earth": "سنگی", "water": "آبی",
	"wind": "بادی", "shadow": "تاریک", "light": "نورانی", "crystal": "بلورین", "cosmic": "کیهانی", "mystic": "رازآلود"}
const PERSONALITIES := ["شجاع", "بازیگوش", "آرام", "کنجکاو", "مغرور", "خجالتی", "مهربان", "زیرک", "خواب‌آلود", "پرانرژی", "وفادار", "شیطون"]
const ROLES := {
	"striker": {"hp": 1000, "atk": 112, "def": 96, "spd": 6.3, "regen": 10.0},
	"tank": {"hp": 1320, "atk": 92, "def": 120, "spd": 5.3, "regen": 9.0},
	"speedster": {"hp": 900, "atk": 104, "def": 90, "spd": 7.3, "regen": 11.0},
	"support": {"hp": 1060, "atk": 94, "def": 105, "spd": 6.0, "regen": 13.0},
	"controller": {"hp": 1010, "atk": 100, "def": 100, "spd": 5.9, "regen": 11.5},
	"artillery": {"hp": 910, "atk": 116, "def": 88, "spd": 5.7, "regen": 10.5},
}
const BASIC_POOL := {"striker": ["claw", "twin", "bolt"], "tank": ["claw", "bolt", "spread"], "speedster": ["twin", "claw", "bolt"],
	"support": ["bolt", "spread", "twin"], "controller": ["bolt", "spread", "lance"], "artillery": ["lance", "bolt", "spread"]}
const SPECIAL_POOL := {"striker": ["wave", "boomerang", "volley", "meteor"], "tank": ["wave", "trap", "field", "meteor"],
	"speedster": ["boomerang", "chain", "volley", "wave"], "support": ["field", "summon", "chain", "trap"],
	"controller": ["trap", "field", "chain", "wave", "summon"], "artillery": ["meteor", "volley", "chain", "boomerang"]}
const DEFENSE_POOL := {"striker": ["shield", "counter", "mirror"], "tank": ["armor", "barrier", "shield", "counter"],
	"speedster": ["shield", "mirror", "counter"], "support": ["heal", "shield", "barrier"],
	"controller": ["barrier", "mirror", "heal", "shield"], "artillery": ["mirror", "barrier", "counter", "shield"]}
const MOVE_POOL := {"striker": ["dash", "leap"], "tank": ["leap", "dash", "sprint"], "speedster": ["blink", "dash", "phase"],
	"support": ["sprint", "blink", "phase"], "controller": ["blink", "phase", "leap"], "artillery": ["blink", "leap", "sprint"]}
const ULT_POOL := {"striker": ["nova", "beam", "rain"], "tank": ["domain", "nova", "rain"], "speedster": ["beam", "storm", "nova"],
	"support": ["legion", "domain", "storm"], "controller": ["storm", "domain", "legion"], "artillery": ["rain", "beam", "storm"]}

const FORM_NAMES := {
	"bolt": "گوی", "spread": "رگبار سه‌تایی", "twin": "تیرک‌های جفت", "claw": "پنجه‌ی", "lance": "نیزه‌ی",
	"wave": "موج", "chain": "زنجیر", "trap": "دام", "field": "حلقه‌ی", "summon": "احضار یار", "volley": "تندباران", "boomerang": "چرخ‌تیغ", "meteor": "شهاب",
	"shield": "سپر", "barrier": "دیوار", "heal": "مرهم", "mirror": "آینه‌ی", "armor": "زره", "counter": "پس‌زننده‌ی",
	"dash": "یورش", "blink": "گذر", "leap": "جهش کوبنده‌ی", "sprint": "شتاب", "phase": "گریز شبح‌وار",
	"nova": "انفجار", "storm": "توفان", "rain": "بارش", "beam": "پرتو", "legion": "لشکر", "domain": "قلمرو",
}
const FORM_DESC := {
	"bolt": "یک گوی پرتاب می‌کند.", "spread": "سه گلوله‌ی بادبزنی می‌فرستد.", "twin": "دو تیرک سریع پشت‌سرهم می‌زند.", "claw": "ضربه‌ای نزدیک و پرقدرت می‌زند.", "lance": "نیزه‌ای دوربرد و نفوذکننده پرتاب می‌کند.",
	"wave": "موجی مخروطی روبه‌رو را می‌کوبد و عقب می‌راند.", "chain": "ضربه‌ای که میان دشمنان می‌پرد.", "trap": "دامی پنهان روی زمین می‌کارد.", "field": "حلقه‌ای می‌سازد که پیوسته آسیب می‌زند.", "summon": "دو یار کوچک را به کمک می‌خواند.", "volley": "رشته‌ای از تیرهای تند شلیک می‌کند.", "boomerang": "تیغی چرخان می‌فرستد که برمی‌گردد.", "meteor": "شهابی سنگین روی هدف می‌اندازد.",
	"shield": "سپری می‌سازد که آسیب را می‌گیرد.", "barrier": "دیواری جلوی خود می‌کارد که تیرها را متوقف می‌کند.", "heal": "بخشی از سلامت را برمی‌گرداند.", "mirror": "کوتاه‌مدت تیرهای دشمن را بازمی‌تاباند.", "armor": "مدتی آسیب دریافتی را بسیار کم می‌کند.", "counter": "دشمنان نزدیک را پس می‌زند و سپر کوچکی می‌دهد.",
	"dash": "با سرعت به جلو یورش می‌برد و آسیب می‌زند.", "blink": "در یک چشم‌به‌هم‌زدن جابه‌جا می‌شود.", "leap": "می‌پرد و محل فرود را می‌لرزاند.", "sprint": "برای چند ثانیه بسیار تندتر می‌دود.", "phase": "لحظه‌ای آسیب‌ناپذیر و سبک‌پا می‌شود.",
	"nova": "انفجاری بزرگ پیرامون خود به راه می‌اندازد.", "storm": "توفانی بر سر دشمن می‌سازد که او را دنبال می‌کند.", "rain": "بارانی از ضربه‌ها روی ناحیه‌ی دشمن فرو می‌ریزد.", "beam": "پرتویی ویرانگر در یک خط شلیک می‌کند.", "legion": "لشکری از یاران کوچک فرامی‌خواند و سلامت می‌گیرد.", "domain": "قلمرویی می‌گشاید که دشمن را می‌سوزاند و خودی را ترمیم می‌کند.",
}

func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://resources/pets")
	var used := {}
	var id := 0
	var rarity_pattern := [0, 1, 2, 0, 1, 0, 1, 2, 3]
	for e_i in Elements.ORDER.size():
		var element: String = Elements.ORDER[e_i]
		var list: Array = Catalog.PETS[element]
		for i in list.size():
			var row: Array = list[i]
			var p := PetDef.new()
			p.id = id
			p.display_name = row[0]
			p.element = element
			p.body_plan = row[1]
			p.ears = row[2]
			p.horns = row[3]
			p.tail = row[4]
			p.back = row[5]
			p.role = row[6]
			p.rarity = rarity_pattern[(i + e_i * 2) % 9]
			p.personality = PERSONALITIES[(i * 5 + e_i) % PERSONALITIES.size()]
			p.model_seed = id * 7919 + 17
			var rng := RandomNumberGenerator.new()
			rng.seed = p.model_seed
			var base: Color = Elements.color(element)
			var main := Color.from_hsv(fposmod(base.h + (i - 4) * 0.018, 1.0), clampf(base.s * rng.randf_range(0.82, 1.08), 0.05, 0.95), clampf(base.v * rng.randf_range(0.8, 1.05), 0.25, 1.0))
			if i % 4 == 3:
				main = main.lerp(Elements.color2(element), 0.45)
			p.color_main = main
			p.color_belly = main.lerp(Color(1.0, 0.96, 0.88), 0.62)
			p.color_accent = Elements.color2(element) if i % 3 != 1 else Elements.color2(element).lerp(base.darkened(0.45), 0.6)
			var r: Dictionary = ROLES[p.role]
			var bonus := 1.0 + p.rarity * 0.02
			p.hp = int(r.hp * bonus * rng.randf_range(0.94, 1.06))
			p.attack = int(r.atk * bonus * rng.randf_range(0.95, 1.05))
			p.defense = int(r.def * bonus * rng.randf_range(0.95, 1.05))
			p.speed = snappedf(r.spd * rng.randf_range(0.94, 1.06), 0.1)
			p.energy_regen = r.regen
			p.model_scale = {"golem": 1.14, "turtle": 1.05, "insect": 0.92, "blob": 0.96, "dragon": 1.08, "hopper": 0.94}.get(p.body_plan, 1.0)
			p.move_style = {"bird": "fly", "insect": "fly", "fish": "float", "jelly": "float", "serpent": "slither", "hopper": "hop", "blob": "hop", "golem": "heavy", "turtle": "heavy", "biped": "walk"}.get(p.body_plan, "run")
			p.description = "%s، از تیره‌ی %s. %s. موجودی %s است و در میدان نقش «%s» دارد." % [p.display_name, Elements.title(element), row[7], p.personality, _role_name(p.role)]
			p.abilities = _abilities(p, rng, used)
			var err := ResourceSaver.save(p, "res://resources/pets/pet_%03d.tres" % id)
			assert(err == OK)
			id += 1
	print("generated ", id, " pets")
	quit()

func _role_name(r: String) -> String:
	return {"striker": "مهاجم", "tank": "مدافع", "speedster": "چابک", "support": "پشتیبان", "controller": "کنترل‌گر", "artillery": "دورزن"}[r]

func _abilities(p: PetDef, rng: RandomNumberGenerator, used: Dictionary) -> Dictionary:
	var picks := []
	for attempt in 500:
		picks = [_pick(BASIC_POOL[p.role], rng), _pick(SPECIAL_POOL[p.role], rng), _pick(DEFENSE_POOL[p.role], rng), _pick(MOVE_POOL[p.role], rng), _pick(ULT_POOL[p.role], rng)]
		if not used.has("/".join(picks)):
			break
	used["/".join(picks)] = true
	var alt: String = picks[1]
	while alt == picks[1]:
		alt = _pick(SPECIAL_POOL[p.role], rng)
	return {
		"basic": _ability(p, picks[0], rng), "special": _ability(p, picks[1], rng), "special_alt": _ability(p, alt, rng),
		"defense": _ability(p, picks[2], rng), "move": _ability(p, picks[3], rng), "ultimate": _ability(p, picks[4], rng),
	}

func _pick(a: Array, rng: RandomNumberGenerator) -> String:
	return a[rng.randi() % a.size()]

func _ability(p: PetDef, kind: String, rng: RandomNumberGenerator) -> Dictionary:
	var v := rng.randf_range(0.9, 1.1)
	var a := {"kind": kind, "power": 0.0, "cd": 1.0, "cost": 0.0, "range": 9.0, "speed": 15.0, "radius": 0.45, "count": 1,
		"status": Elements.INFO[p.element]["status"], "st": 0.0}
	match kind:
		"bolt": a.merge({"power": 66.0, "cd": 0.62, "speed": 15.0, "range": 10.0, "radius": 0.5}, true)
		"spread": a.merge({"power": 30.0, "cd": 0.75, "count": 3, "speed": 13.0, "range": 8.0, "radius": 0.4}, true)
		"twin": a.merge({"power": 34.0, "cd": 0.6, "count": 2, "speed": 19.0, "range": 9.0, "radius": 0.35}, true)
		"claw": a.merge({"power": 82.0, "cd": 0.55, "range": 2.6, "radius": 2.6}, true)
		"lance": a.merge({"power": 78.0, "cd": 0.95, "speed": 22.0, "range": 13.0, "radius": 0.4}, true)
		"wave": a.merge({"power": 150.0, "cd": 6.0, "cost": 30.0, "range": 5.5, "st": 1.6}, true)
		"chain": a.merge({"power": 135.0, "cd": 6.5, "cost": 32.0, "range": 9.0, "count": 3, "st": 1.4}, true)
		"trap": a.merge({"power": 130.0, "cd": 7.0, "cost": 28.0, "range": 5.0, "radius": 1.7, "st": 1.8}, true)
		"field": a.merge({"power": 36.0, "cd": 9.0, "cost": 36.0, "range": 7.0, "radius": 3.0, "st": 0.8}, true)
		"summon": a.merge({"power": 24.0, "cd": 14.0, "cost": 40.0, "count": 2, "st": 8.0}, true)
		"volley": a.merge({"power": 34.0, "cd": 7.0, "cost": 30.0, "count": 6, "speed": 18.0, "range": 11.0, "radius": 0.35, "st": 0.9}, true)
		"boomerang": a.merge({"power": 90.0, "cd": 5.5, "cost": 28.0, "speed": 14.0, "range": 8.0, "radius": 0.8, "st": 1.2}, true)
		"meteor": a.merge({"power": 210.0, "cd": 8.0, "cost": 36.0, "range": 10.0, "radius": 2.4, "st": 1.6}, true)
		"shield": a.merge({"power": 220.0, "cd": 10.0, "cost": 25.0, "st": 3.5}, true)
		"barrier": a.merge({"power": 0.0, "cd": 11.0, "cost": 24.0, "radius": 1.3, "st": 4.5}, true)
		"heal": a.merge({"power": 190.0, "cd": 13.0, "cost": 40.0, "st": 3.0}, true)
		"mirror": a.merge({"power": 0.0, "cd": 10.0, "cost": 24.0, "st": 1.8}, true)
		"armor": a.merge({"power": 0.0, "cd": 12.0, "cost": 25.0, "st": 4.0}, true)
		"counter": a.merge({"power": 80.0, "cd": 9.0, "cost": 26.0, "radius": 3.2, "st": 1.0}, true)
		"dash": a.merge({"power": 70.0, "cd": 5.0, "range": 5.5}, true)
		"blink": a.merge({"power": 0.0, "cd": 6.0, "range": 5.5}, true)
		"leap": a.merge({"power": 95.0, "cd": 7.0, "range": 6.0, "radius": 2.4}, true)
		"sprint": a.merge({"power": 0.0, "cd": 8.0, "st": 3.0}, true)
		"phase": a.merge({"power": 0.0, "cd": 9.0, "st": 1.4}, true)
		"nova": a.merge({"power": 340.0, "cd": 2.0, "radius": 5.5, "st": 2.2}, true)
		"storm": a.merge({"power": 62.0, "cd": 2.0, "radius": 3.2, "range": 12.0, "st": 4.5}, true)
		"rain": a.merge({"power": 105.0, "cd": 2.0, "radius": 1.7, "range": 12.0, "count": 8, "st": 1.0}, true)
		"beam": a.merge({"power": 380.0, "cd": 2.0, "radius": 1.3, "range": 16.0, "st": 2.0}, true)
		"legion": a.merge({"power": 28.0, "cd": 2.0, "count": 4, "st": 10.0}, true)
		"domain": a.merge({"power": 55.0, "cd": 2.0, "radius": 5.0, "st": 5.0}, true)
	a.power = snappedf(a.power * v, 1.0)
	a.cd = snappedf(a.cd * rng.randf_range(0.92, 1.08), 0.01)
	var adj: String = ADJ[p.element]
	var nm: String = FORM_NAMES[kind]
	if kind in ["nova", "storm", "rain", "beam", "legion", "domain"]:
		a["name"] = "%s %s «%s»" % [nm, adj, p.display_name]
	else:
		a["name"] = "%s %s" % [nm, adj]
	a["desc"] = FORM_DESC[kind]
	return a
