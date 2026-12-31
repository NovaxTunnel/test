extends Control
## Pre-match lobby shared by host and guest.

const SKINS := ["اصلی", "درخشان", "شبانه", "زرین"]
const HATS := ["none", "crown", "cap", "flower", "halo", "scarf", "glasses"]
const HAT_NAMES := ["هیچ", "تاج", "کلاه", "گل", "هاله", "شال", "عینک"]

var mine: Dictionary
var cards := [null, null]
var status: Label
var start_button: Button
var ready_button: Button
var arena_button: Button
var picker: Control

func _ready() -> void:
	var idx := Net.my_index()
	var current: Variant = Net.lobby.players[idx]
	if current:
		mine = current.duplicate(true)
	else:
		var c := Save.cosmetic(Save.data.selected)
		mine = Net.profile(Save.data.selected, c, c.alt)
	mine.ready = false

	var v := UI.page(self, "اتاق مبارزه", on_back)
	var top := UI.hbox(20)
	v.add_child(top)
	top.add_child(UI.label("کد اتاق:", 30, UI.MUTED))
	var code := UI.label(Net.code, 48, UI.GOLD)
	code.text_direction = Control.TEXT_DIRECTION_LTR
	top.add_child(code)
	top.add_child(UI.spacer())
	arena_button = UI.button("", func():
		var i := 0
		for k in ArenaDefs.LIST.size():
			if ArenaDefs.LIST[k].id == Net.lobby.arena:
				i = k
		Net.set_arena(ArenaDefs.LIST[(i + 1) % ArenaDefs.LIST.size()].id), UI.VIOLET, 26, Vector2(380, 66))
	arena_button.disabled = Net.role != "host"
	top.add_child(arena_button)

	var row := UI.hbox(24)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(row)
	for i in 2:
		var p := UI.panel(Color(0.12, 0.18, 0.38, 0.95) if i == 0 else Color(0.34, 0.1, 0.24, 0.95))
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(p)
		var h := UI.hbox(12)
		p.add_child(h)
		var left := UI.vbox(6)
		left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(left)
		var title := UI.label(("بازیکن اول (میزبان)" if i == 0 else "بازیکن دوم") + (" · شما" if i == idx else ""), 25, UI.GOLD)
		left.add_child(title)
		var preview := PetPreview.new()
		preview.custom_minimum_size = Vector2(200, 200)
		left.add_child(preview)
		var ready_label := UI.label("", 30, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
		left.add_child(ready_label)
		var info := UI.vbox(6)
		var sc := UI.scroll(info)
		sc.custom_minimum_size.x = 360
		h.add_child(sc)
		cards[i] = {"preview": preview, "info": info, "ready": ready_label, "key": ""}

	var bottom := UI.hbox(14)
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(bottom)
	bottom.add_child(UI.button("تغییر پت", _open_picker, UI.VIOLET, 28))
	bottom.add_child(UI.button("رنگ", func(): _change("skin", (int(mine.cos.get("skin", 0)) + 1) % 4), UI.VIOLET, 28, Vector2(120, 76)))
	bottom.add_child(UI.button("زیور", func(): _change("hat", HATS[(HATS.find(mine.cos.get("hat", "none")) + 1) % HATS.size()]), UI.VIOLET, 28, Vector2(120, 76)))
	bottom.add_child(UI.button("توانایی ویژه", func():
		mine.alt = not mine.alt
		_push(), UI.BLUE, 28))
	ready_button = UI.button("آماده‌ام", func():
		mine.ready = not mine.ready
		Net.set_profile(mine)
		_refresh(), UI.GREEN, 34, Vector2(230, 80))
	bottom.add_child(ready_button)
	start_button = UI.button("شروع مسابقه", func(): Net.start_match(), UI.PINK, 34, Vector2(260, 80))
	start_button.visible = Net.role == "host"
	bottom.add_child(start_button)
	status = UI.label(Net.last_status, 24, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(status)

	Net.lobby_changed.connect(_refresh)
	Net.status_changed.connect(func(t): status.text = t)
	Net.set_profile(mine)
	_refresh()

func _change(key: String, value: Variant) -> void:
	mine.cos = mine.cos.duplicate()
	mine.cos[key] = value
	_push()

## Any change to the selection cancels readiness.
func _push() -> void:
	mine.ready = false
	Net.set_profile(mine)
	_refresh()

func _refresh() -> void:
	arena_button.text = "میدان: " + ArenaDefs.get_def(Net.lobby.arena).name
	for i in 2:
		var card: Dictionary = cards[i]
		var prof: Variant = mine if i == Net.my_index() else Net.lobby.players[i]
		var key := "" if prof == null else "%d%s%s" % [prof.pet, prof.cos, prof.alt]
		if prof == null:
			card.ready.text = "در انتظار بازیکن…"
		else:
			card.ready.text = "آماده ✓" if prof.ready else "در حال انتخاب"
			card.ready.add_theme_color_override("font_color", Color(0.45, 1.0, 0.55) if prof.ready else UI.MUTED)
		if key == card.key:
			continue
		card.key = key
		for c in card.info.get_children():
			c.queue_free()
		card.preview.visible = prof != null
		if prof == null:
			continue
		var p := PetDB.get_pet(prof.pet)
		card.preview.show_pet(p, Net.FAIR_STAGE, prof.cos)
		card.info.add_child(PetInfo.header(p))
		var hat: int = maxi(0, HATS.find(prof.cos.get("hat", "none")))
		card.info.add_child(UI.label("رنگ: %s · زیور: %s" % [SKINS[int(prof.cos.get("skin", 0))], HAT_NAMES[hat]], 20, UI.MUTED))
		card.info.add_child(PetInfo.stats(p, Net.FAIR_LEVEL, Net.FAIR_STAGE))
		card.info.add_child(PetInfo.abilities(p, prof.alt))
	ready_button.text = "انصراف" if mine.ready else "آماده‌ام"
	start_button.disabled = not Net.can_start()

func _open_picker() -> void:
	picker = Control.new()
	var v := UI.page(picker, "همه‌ی پت‌ها در بازی دونفره آزادند", func(): picker.queue_free())
	var browser := PetBrowser.new().setup(mine.pet, {"columns": 8, "show_lock": false})
	browser.picked.connect(func(id):
		var c := Save.cosmetic(id)
		mine.pet = id
		mine.cos = c
		mine.alt = c.alt
		picker.queue_free()
		_push())
	v.add_child(browser)
	add_child(picker)

func on_back() -> void:
	if is_instance_valid(picker):
		picker.queue_free()
		return
	Net.leave()
	Game.goto("multiplayer")
