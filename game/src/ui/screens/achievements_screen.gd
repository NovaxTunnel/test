extends Control

const MODES := {"ai": "تک‌نفره", "tournament": "جام", "survival": "بقا", "boss": "غول", "challenge": "چالش", "host": "دونفره", "client": "دونفره"}

func _ready() -> void:
	var v := UI.page(self, "دستاوردها و آمار", on_back)
	var row := UI.hbox(20)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(row)

	var ach := UI.vbox(10)
	row.add_child(UI.scroll(ach))
	for a in Save.ACHIEVEMENTS:
		var done: bool = Save.data.achievements.has(a.id)
		var p := UI.panel(Color(0.14, 0.34, 0.26, 0.95) if done else UI.PANEL, 20)
		var box := UI.vbox(4)
		p.add_child(box)
		box.add_child(UI.label(a.name + (" ✓" if done else ""), 28, UI.GOLD))
		box.add_child(UI.paragraph("%s پاداش: %s سکه" % [a.desc, Fa.num(a.reward)], 21))
		box.add_child(UI.bar(mini(Save.stat_value(a.stat), a.goal), a.goal, UI.GREEN, 12))
		ach.add_child(p)

	var stats := UI.vbox(8)
	var sc := UI.scroll(stats)
	sc.custom_minimum_size.x = 420
	sc.size_flags_horizontal = Control.SIZE_FILL
	row.add_child(sc)
	stats.add_child(UI.label("آمار کلی", 34, UI.GOLD))
	for s in [["matches", "مبارزه‌ها"], ["wins", "پیروزی‌ها"], ["losses", "شکست‌ها"], ["damage", "مجموع آسیب"], ["ultimates", "ضربه‌های نهایی"], ["best_wave", "بهترین موج بقا"], ["boss_wins", "غول‌های شکست‌خورده"], ["tournaments", "جام‌ها"], ["mp_matches", "مبارزه‌های دونفره"]]:
		stats.add_child(UI.label("%s: %s" % [s[1], Fa.num(Save.stat_value(s[0]))], 25))

	var hist := UI.vbox(8)
	var hs := UI.scroll(hist)
	hs.custom_minimum_size.x = 420
	hs.size_flags_horizontal = Control.SIZE_FILL
	row.add_child(hs)
	hist.add_child(UI.label("تاریخچه‌ی مبارزه‌ها", 34, UI.GOLD))
	if Save.data.history.is_empty():
		hist.add_child(UI.label("هنوز مبارزه‌ای نکرده‌ای.", 24, UI.MUTED))
	for h in Save.data.history:
		var foe := PetDB.get_pet(int(h.foe)).display_name if int(h.foe) >= 0 else "موج‌ها"
		hist.add_child(UI.paragraph("%s · %s · %s در برابر %s" % ["برد" if h.won else "باخت", MODES.get(h.mode, ""), PetDB.get_pet(int(h.pet)).display_name, foe], 21, Color(0.6, 1.0, 0.7) if h.won else Color(1.0, 0.7, 0.7)))

func on_back() -> void:
	Game.goto("menu")
