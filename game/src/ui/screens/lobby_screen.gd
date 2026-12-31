extends Control
## Host-configurable local lobby for up to eight players, AI, teams and map.

const SKINS := ["آبی", "قرمز", "بنفش", "زرد", "سبز", "نارنجی", "صورتی", "فیروزه‌ای"]
const HATS := ["none", "crown", "cap", "flower", "halo", "scarf", "glasses"]
const HAT_NAMES := ["هیچ", "تاج", "کلاه", "گل", "هاله", "شال", "عینک"]
const DIFFICULTIES := ["آسان", "معمولی", "سخت", "افسانه‌ای"]

var mine: Dictionary
var cards: Array = []
var status: Label
var start_button: Button
var ready_button: Button
var arena_button: Button
var ai_label: Label
var difficulty_label: Label
var picker: Control
var selected_ai := 0
var team_mode_button: Button
var team_color_buttons: Array[Button] = []

func _ready() -> void:
	var idx := Net.my_index()
	var current: Variant = Net.lobby.players[idx] if idx < Net.lobby.players.size() else null
	if current:
		mine = current.duplicate(true)
	else:
		mine = Net.profile(Save.data.selected, Save.cosmetic(Save.data.selected), Save.cosmetic(Save.data.selected).alt)
	mine.ready = false
	var v := UI.page(self, "لابی بازی محلی · حداکثر ۸ نفر", on_back)
	var top := UI.hbox(16)
	v.add_child(top)
	top.add_child(UI.label("کد اتاق:", 28, UI.MUTED))
	var code := UI.label(Net.code, 42, UI.GOLD)
	code.text_direction = Control.TEXT_DIRECTION_LTR
	top.add_child(code)
	top.add_child(UI.spacer())
	arena_button = UI.button("انتخاب میدان", _open_arenas, UI.VIOLET, 24, Vector2(280, 64))
	arena_button.disabled = Net.role != "host"
	top.add_child(arena_button)
	var opts := UI.panel()
	v.add_child(opts)
	var oh := UI.hbox(12)
	opts.add_child(oh)
	ai_label = UI.label("", 24, UI.GOLD)
	oh.add_child(ai_label)
	oh.add_child(UI.button("AI −", func(): _set_ai(maxi(0, int(Net.lobby.ai_count) - 1)), UI.BLUE, 22))
	oh.add_child(UI.button("AI +", func(): _set_ai(mini(6, int(Net.lobby.ai_count) + 1)), UI.BLUE, 22))
	oh.add_child(UI.button("انتخاب پت AI", _open_ai_picker, UI.VIOLET, 20))
	difficulty_label = UI.label("", 24, UI.GOLD)
	oh.add_child(difficulty_label)
	for i in 4:
		oh.add_child(UI.button(DIFFICULTIES[i], func(): Net.set_lobby_option("difficulty", i), [UI.GREEN, UI.BLUE, UI.VIOLET, UI.PINK][i], 20))
	team_mode_button = UI.button("تیمی: " + ("روشن" if Net.lobby.team_mode else "خاموش"), func():
		Net.set_lobby_option("team_mode", not bool(Net.lobby.team_mode)), UI.GOLD, 22)
	oh.add_child(team_mode_button)
	team_color_buttons.append(UI.button("رنگ تیم ۱", func(): _cycle_color(0), UI.BLUE, 20))
	team_color_buttons.append(UI.button("رنگ تیم ۲", func(): _cycle_color(1), UI.PINK, 20))
	oh.add_child(team_color_buttons[0])
	oh.add_child(team_color_buttons[1])
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(UI.scroll(grid))
	for slot in Net.lobby.players.size():
		var panel := UI.panel()
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var box := UI.vbox(8)
		panel.add_child(box)
		var title := UI.label("", 23, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
		box.add_child(title)
		var pet := UI.label("", 25, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
		box.add_child(pet)
		var state := UI.label("", 21, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		box.add_child(state)
		var team := UI.button("", func(): _toggle_team(slot), UI.BLUE, 20)
		box.add_child(team)
		cards.append({"title": title, "pet": pet, "state": state, "team": team, "slot": slot})
		grid.add_child(panel)
	var bottom := UI.hbox(12)
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(bottom)
	bottom.add_child(UI.button("انتخاب پت خودم", _open_picker, UI.VIOLET, 24))
	bottom.add_child(UI.button("زیور", func(): _change("hat", HATS[(HATS.find(mine.cos.get("hat", "none")) + 1) % HATS.size()]), UI.VIOLET, 22))
	bottom.add_child(UI.button("تیم من", func(): _change_team(), UI.BLUE, 22))
	ready_button = UI.button("آماده‌ام", func():
		mine.ready = not mine.ready
		Net.set_profile(mine)
		_refresh(), UI.GREEN, 30, Vector2(210, 76))
	bottom.add_child(ready_button)
	start_button = UI.button("شروع مسابقه", func(): Net.start_match(), UI.PINK, 30, Vector2(250, 76))
	start_button.visible = Net.role == "host"
	bottom.add_child(start_button)
	status = UI.label(Net.last_status, 23, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(status)
	Net.lobby_changed.connect(_refresh)
	Net.status_changed.connect(func(t): status.text = t)
	Net.set_profile(mine)
	_refresh()

func _set_ai(value: int) -> void:
	Net.set_lobby_option("ai_count", value)
	var pets: Array = Net.lobby.get("ai_pets", [])
	while pets.size() < value:
		pets.append(Save.data.selected)
	while pets.size() > value:
		pets.pop_back()
	Net.set_lobby_option("ai_pets", pets)

func _open_ai_picker() -> void:
	if Net.role != "host":
		return
	var count := maxi(1, int(Net.lobby.ai_count))
	_set_ai(count)
	selected_ai = clampi(selected_ai, 0, count - 1)
	picker = Control.new()
	var v := UI.page(picker, "پت هوش مصنوعی شماره %s" % Fa.num(selected_ai + 1), func(): picker.queue_free())
	var pets: Array = Net.lobby.get("ai_pets", [])
	var current: int = int(pets[selected_ai]) if selected_ai < pets.size() else int(Save.data.selected)
	var browser := PetBrowser.new().setup(current, {"columns": 8, "show_lock": false})
	browser.picked.connect(func(id):
		var selected: Array = Net.lobby.get("ai_pets", []).duplicate()
		while selected.size() < count:
			selected.append(Save.data.selected)
		selected[selected_ai] = id
		Net.set_lobby_option("ai_pets", selected)
		picker.queue_free())
	v.add_child(browser)
	add_child(picker)

func _toggle_team_mode() -> void:
	if Net.role == "host":
		Net.set_lobby_option("team_mode", not bool(Net.lobby.team_mode))

func _cycle_color(team: int) -> void:
	if Net.role != "host":
		return
	var colors: Array = Net.lobby.team_colors.duplicate()
	colors[team] = (int(colors[team]) + 1) % SKINS.size()
	if colors[0] == colors[1]:
		colors[team] = (colors[team] + 1) % SKINS.size()
	Net.set_lobby_option("team_colors", colors)

func _toggle_team(slot: int) -> void:
	if slot < 0 or slot >= Net.lobby.players.size() or Net.lobby.players[slot] == null:
		return
	if Net.role == "host":
		Net.assign_team(slot, 1 - int(Net.lobby.players[slot].team))
	elif slot == Net.local_slot:
		_change_team()

func _change_team() -> void:
	mine.team = 1 - int(mine.get("team", 0))
	_push()

func _change(key: String, value: Variant) -> void:
	mine.cos = mine.cos.duplicate()
	mine.cos[key] = value
	_push()

func _push() -> void:
	mine.ready = false
	Net.set_profile(mine)
	_refresh()

func _refresh() -> void:
	arena_button.text = "میدان: " + ArenaDefs.get_def(Net.lobby.arena).name
	team_mode_button.text = "تیمی: " + ("روشن" if Net.lobby.team_mode else "خاموش")
	team_color_buttons[0].text = "رنگ تیم ۱: " + SKINS[int(Net.lobby.team_colors[0])]
	team_color_buttons[1].text = "رنگ تیم ۲: " + SKINS[int(Net.lobby.team_colors[1])]
	ai_label.text = "تعداد هوش مصنوعی: %s" % Fa.num(int(Net.lobby.ai_count))
	difficulty_label.text = "سختی AI: " + DIFFICULTIES[clampi(int(Net.lobby.difficulty), 0, 3)]
	for card in cards:
		var slot: int = card.slot
		var prof: Variant = mine if slot == Net.my_index() else Net.lobby.players[slot]
		card.team.visible = bool(Net.lobby.team_mode) and prof != null
		card.team.disabled = Net.role != "host" and slot != Net.local_slot
		if prof == null:
			card.title.text = "جایگاه %s" % Fa.num(slot + 1)
			card.pet.text = "در انتظار بازیکن"
			card.state.text = "خالی"
			card.team.text = "تیم"
		else:
			card.title.text = ("میزبان" if slot == 0 else "بازیکن %s" % Fa.num(slot + 1)) + (" · شما" if slot == Net.my_index() else "")
			card.pet.text = PetDB.get_pet(int(prof.pet)).display_name
			card.state.text = "آماده ✓" if prof.ready else "در حال انتخاب"
			card.state.add_theme_color_override("font_color", Color(0.45, 1.0, 0.55) if prof.ready else UI.MUTED)
			card.team.text = "تیم %s · %s" % [Fa.num(int(prof.team) + 1), SKINS[int(Net.lobby.team_colors[int(prof.team)])]]
	ready_button.text = "انصراف از آمادگی" if mine.ready else "آماده‌ام"
	start_button.disabled = not Net.can_start()

func _open_picker() -> void:
	picker = Control.new()
	var v := UI.page(picker, "پت‌های آزادشده‌ی شما", func(): picker.queue_free())
	var browser := PetBrowser.new().setup(mine.pet, {"columns": 8, "owned_only": true, "show_lock": true})
	browser.picked.connect(func(id):
		var c := Save.cosmetic(id)
		mine.pet = id
		mine.cos = c
		mine.alt = c.alt
		picker.queue_free()
		_push())
	v.add_child(browser)
	add_child(picker)

func _open_arenas() -> void:
	if Net.role != "host":
		return
	Game.setup.mode = "local"
	Game.goto("arena")

func on_back() -> void:
	if is_instance_valid(picker):
		picker.queue_free()
		return
	Net.leave()
	Game.goto("multiplayer")
