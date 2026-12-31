extends Control

var again: Button

func _ready() -> void:
	var r := Game.args
	var networked: bool = r.mode in ["host", "client"]
	var v := UI.page(self, "نتیجه‌ی مبارزه", on_back)
	var row := UI.hbox(30)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(row)
	var preview := PetPreview.new()
	row.add_child(preview)
	var p := PetDB.get_pet(r.pet)
	preview.show_pet(p, Save.pet_stage(p.id), Save.cosmetic(p.id))
	preview.model.victory = r.won

	var panel := UI.panel()
	panel.custom_minimum_size.x = 700
	row.add_child(panel)
	var info := UI.vbox(10)
	panel.add_child(info)
	var title := "پیروزی!" if r.won else "شکست"
	if r.get("champion", false):
		title = "قهرمان جام شدی!"
	info.add_child(UI.label(title, 74, UI.GOLD if r.won else Color(0.75, 0.75, 0.95), HORIZONTAL_ALIGNMENT_CENTER))
	var lines := []
	if r.mode == "survival":
		lines.append("تا موج %s دوام آوردی." % Fa.num(r.wave))
	elif r.score[0] + r.score[1] > 0:
		lines.append("نتیجه‌ی دورها: شما %s - حریف %s" % [Fa.num(r.score[r.team]), Fa.num(r.score[1 - r.team])])
	if r.foe >= 0:
		lines.append("حریف: " + PetDB.get_pet(r.foe).display_name)
	if r.damage > 0:
		lines.append("آسیب واردشده: " + Fa.num(r.damage))
	if r.has("coins"):
		lines.append("پاداش: %s سکه و %s امتیاز تجربه" % [Fa.num(r.coins), Fa.num(r.xp)])
		for a in r.achievements:
			lines.append("دستاورد تازه: %s (%s سکه)" % [a.name, Fa.num(a.reward)])
		Audio.ui("reward")
	for l in lines:
		info.add_child(UI.paragraph(l, 28, Color.WHITE))
	info.add_child(UI.spacer())
	var h := UI.hbox(16)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	info.add_child(h)
	if r.mode == "tournament" and r.won and r.tround < 2:
		h.add_child(UI.button("دور بعد جام", func(): Game.next_tournament_round(), UI.PINK, 32))
	elif networked:
		again = UI.button("بازگشت به اتاق", func(): Game.goto("lobby"), UI.GREEN, 32, Vector2(260, 76))
		h.add_child(again)
	elif r.mode != "tournament" or r.tround >= 2 or not r.won:
		h.add_child(UI.button("دوباره", func(): Game.rematch(), UI.PINK, 32))
	h.add_child(UI.button("فهرست اصلی", func():
		Net.leave()
		Game.goto("menu"), UI.VIOLET, 32))
	if networked and Net.role == "":
		on_peer_left()

func on_peer_left() -> void:
	if again:
		again.disabled = true
		again.text = "حریف رفت"

func on_back() -> void:
	Net.leave()
	Game.goto("menu")
