class_name PetInfo
## Stat bars and ability descriptions for a pet.

const SLOTS := [["basic", "پایه"], ["special", "ویژه"], ["defense", "دفاعی"], ["move", "حرکتی"], ["ultimate", "نهایی"]]

static func header(p: PetDef) -> VBoxContainer:
	var v := UI.vbox(2)
	v.add_child(UI.label(p.display_name, 36))
	v.add_child(UI.label("%s · %s · %s" % [Elements.title(p.element), PetDB.RARITY_NAMES[p.rarity], PetDB.ROLE_NAMES[p.role]], 23, PetDB.RARITY_COLORS[p.rarity]))
	return v

static func stats(p: PetDef, level := 1, stage := 1) -> VBoxContainer:
	var v := UI.vbox(5)
	var mult := (1.0 + 0.025 * (level - 1)) * (1.0 + 0.05 * (stage - 1))
	for row in [["سلامت", p.hp * mult * 1.6, 3600.0, UI.GREEN], ["حمله", p.attack * mult, 200.0, UI.PINK], ["دفاع", p.defense * mult, 200.0, UI.BLUE], ["سرعت", p.speed, 9.0, UI.GOLD]]:
		var h := UI.hbox(10)
		var l := UI.label(row[0], 21, UI.MUTED)
		l.custom_minimum_size.x = 76
		h.add_child(l)
		h.add_child(UI.bar(row[1], row[2], row[3], 16))
		var n := UI.label(Fa.num(snappedf(row[1], 0.1) if row[0] == "سرعت" else int(row[1])), 21)
		n.custom_minimum_size.x = 66
		h.add_child(n)
		v.add_child(h)
	return v

static func abilities(p: PetDef, alt := false) -> VBoxContainer:
	var v := UI.vbox(6)
	for s in SLOTS:
		var key: String = s[0]
		if key == "special" and alt:
			key = "special_alt"
		var a: Dictionary = p.abilities[key]
		v.add_child(UI.label("%s: %s" % [s[1], a.name], 23, UI.GOLD))
		var extra := " بازیابی: %s ثانیه." % Fa.num(snappedf(a.cd, 0.1)) if s[0] != "ultimate" else " با پر شدن نوار نهایی آماده می‌شود."
		v.add_child(UI.paragraph(a.desc + extra, 20))
	return v
