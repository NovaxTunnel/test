class_name Menus
extends Control
## Main menu, pause, settings, save/load, help, credits and the in-game phone (RTL).

var world: GameWorld
var screen := ""
var back_to := "main"
var content: Control

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UI.theme()
	layout_direction = Control.LAYOUT_DIRECTION_RTL
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func close() -> void:
	screen = ""
	if content:
		content.queue_free()
		content = null

func open(name_: String) -> void:
	close()
	screen = name_
	content = Control.new()
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(content)
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.01, 0.03, 0.07, 0.25 if name_ == "main" else 0.62)
	content.add_child(shade)
	match name_:
		"main": _main()
		"safety": _safety()
		"pause": _pause()
		"settings": _settings()
		"save": _slots(true)
		"load": _slots(false)
		"help": _text("HELP_TITLE", tr("HELP_BODY"))
		"credits": _text("MENU_CREDITS", tr("CREDITS_BODY"))
		"phone": _phone("PHONE_MAP")
		"jail": _jail()

func _center(width: float) -> VBoxContainer:
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.add_child(cc)
	var panel := PanelContainer.new()
	cc.add_child(panel)
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = width
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	return v

func _sub(name_: String) -> void:
	back_to = screen
	open(name_)

func _main() -> void:
	# Right-hand column (reading start in Persian) over the live cinematic city.
	var col := VBoxContainer.new()
	col.anchor_left = 1.0
	col.anchor_right = 1.0
	col.anchor_bottom = 1.0
	col.offset_left = -500
	col.offset_right = -70
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 10)
	# Anchors are mirrored by the RTL parent, so pin the column explicitly.
	var holder := Control.new()
	holder.layout_direction = Control.LAYOUT_DIRECTION_LTR
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.add_child(holder)
	col.layout_direction = Control.LAYOUT_DIRECTION_RTL
	holder.add_child(col)
	col.add_child(UI.label(tr("GAME_TITLE"), 76, UI.GOLD, "Black"))
	col.add_child(UI.label(tr("GAME_SUBTITLE"), 24, Color(0.85, 0.97, 1.0)))
	var slot := G.latest_slot()
	if slot >= 0:
		col.add_child(UI.button(tr("MENU_CONTINUE"), func(): world.load_slot(slot), Vector2(360, 58)))
	col.add_child(UI.button(tr("MENU_NEW"), func(): open("safety"), Vector2(360, 58)))
	col.add_child(UI.button(tr("MENU_LOAD"), func(): _sub("load"), Vector2(360, 58)))
	col.add_child(UI.button(tr("MENU_SETTINGS"), func(): _sub("settings"), Vector2(360, 58)))
	col.add_child(UI.button(tr("MENU_HELP"), func(): _sub("help"), Vector2(360, 58)))
	col.add_child(UI.button(tr("MENU_CREDITS"), func(): _sub("credits"), Vector2(360, 58)))
	col.add_child(UI.button(tr("MENU_QUIT"), func(): get_tree().quit(), Vector2(360, 58)))

func _safety() -> void:
	var v := _center(560)
	v.add_child(UI.label(tr("SAFETY_TITLE"), 34, UI.GOLD, "Black"))
	_line(v, tr("SAFETY_BODY"), 22, Color.WHITE)
	v.add_child(UI.button(tr("SAFETY_ACCEPT"), func(): world.new_game(), Vector2(420, 58)))
	v.add_child(UI.button(tr("BACK"), func(): open("main"), Vector2(300, 48)))

func _jail() -> void:
	var v := _center(620)
	v.add_child(UI.label(tr("JAIL_TITLE"), 42, UI.GOLD, "Black"))
	_line(v, tr("JAIL_BODY"), 25, Color.WHITE)
	v.add_child(UI.button(tr("JAIL_RETURN"), func(): world.release_from_jail(), Vector2(420, 60)))

func _pause() -> void:
	var v := _center(440)
	v.add_child(UI.label(tr("PAUSE_TITLE"), 44, UI.GOLD, "Black"))
	v.add_child(UI.button(tr("RESUME"), func(): world.resume()))
	v.add_child(UI.button(tr("SAVE_GAME"), func(): _sub("save")))
	v.add_child(UI.button(tr("MENU_LOAD"), func(): _sub("load")))
	v.add_child(UI.button(tr("MENU_SETTINGS"), func(): _sub("settings")))
	v.add_child(UI.button(tr("MENU_HELP"), func(): _sub("help")))
	v.add_child(UI.button(tr("MAIN_MENU"), func():
		world.autosave()
		world.show_main_menu()))

func _back() -> void:
	open(back_to)

func _row(v: VBoxContainer, key: String, control: Control) -> void:
	var row := HBoxContainer.new()
	var l := UI.label(tr(key), 23, Color.WHITE, "Regular", HORIZONTAL_ALIGNMENT_LEFT)
	l.custom_minimum_size.x = 300
	row.add_child(l)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(control)
	v.add_child(row)

func _choice(options: Array, current: int, apply: Callable) -> Button:
	var state := [current]
	var b := Button.new()
	b.custom_minimum_size = Vector2(300, 46)
	b.text = tr(options[current])
	b.pressed.connect(func():
		Audio.play("click")
		state[0] = (state[0] + 1) % options.size()
		b.text = tr(options[state[0]])
		apply.call(state[0]))
	return b

func _option_select(options: Array, current: int, apply: Callable) -> OptionButton:
	var selector := OptionButton.new()
	selector.custom_minimum_size = Vector2(300, 46)
	for option in options:
		selector.add_item(str(option))
	selector.select(clampi(current, 0, options.size() - 1))
	selector.item_selected.connect(apply)
	return selector

func _slider(lo: float, hi: float, value: float, apply: Callable) -> HSlider:
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 0.05
	s.value = value
	s.custom_minimum_size = Vector2(300, 40)
	s.value_changed.connect(apply)
	return s

func _settings() -> void:
	var v := _center(640)
	v.add_theme_constant_override("separation", 6)
	v.add_child(UI.label(tr("SETTINGS_TITLE"), 36, UI.GOLD, "Black"))
	_row(v, "SET_PRESET", _choice(["Q_LOW", "Q_MEDIUM", "Q_HIGH", "Q_ULTRA"], int(G.settings.preset), func(i):
		G.apply_preset(i)
		open("settings")))
	_row(v, "SET_SCALE", _slider(0.4, 1.0, float(G.settings.scale), func(x):
		G.settings.scale = x
		G.commit_settings()))
	_row(v, "SET_SHADOWS", _choice(["SHADOW_OFF", "SHADOW_LOW", "SHADOW_HIGH"], int(G.settings.shadows), func(i):
		G.settings.shadows = i
		G.commit_settings()))
	_row(v, "MSAA", _option_select(["خاموش", "۲ برابر", "۴ برابر", "۸ برابر"], int(G.settings.msaa), func(i):
		G.settings.msaa = i
		G.commit_settings()))
	_row(v, "روان‌سازی خودکار", _choice(["خاموش", "روشن"], 1 if bool(G.settings.smooth) else 0, func(i):
		G.settings.smooth = i == 1
		G.commit_settings()))
	_row(v, "SET_FPS", _choice(["OFF", "ON"], int(G.settings.fps), func(i):
		G.settings.fps = i == 1
		G.commit_settings()))
	_row(v, "SET_WEATHER", _choice(["W_AUTO", "W_CLEAR", "W_CLOUDY", "W_RAIN", "W_FOG"], int(G.settings.weather), func(i):
		G.settings.weather = i
		G.commit_settings()))
	_row(v, "SET_MUSIC", _slider(0.0, 1.0, float(G.settings.music), func(x):
		G.settings.music = x
		G.save_settings()))
	_row(v, "SET_SFX", _slider(0.0, 1.0, float(G.settings.sfx), func(x):
		G.settings.sfx = x
		G.save_settings()))
	_row(v, "SET_SENS", _slider(0.4, 2.0, float(G.settings.sens), func(x):
		G.settings.sens = x
		G.save_settings()))
	v.add_child(UI.button(tr("BACK"), _back, Vector2(320, 52)))

func _slots(saving: bool) -> void:
	var v := _center(700)
	v.add_child(UI.label(tr("SAVE_TITLE" if saving else "LOAD_TITLE"), 34, UI.GOLD, "Black"))
	for slot in range(1 if saving else 0, 4):
		var data := G.read_slot(slot)
		var head: String = tr("SLOT_AUTO") if slot == 0 else tr("SLOT") % G.fa(slot)
		var info: String = tr("SLOT_EMPTY")
		if not data.is_empty():
			info = tr("SLOT_INFO") % [G.money_text(int(data.money)), G.fa(mini(int(data.mission) + 1, Story.MISSIONS.size())), G.fa(data.tiles.size())]
		var b := UI.button(head + " — " + info, func():
			if saving:
				world.save_slot(slot)
				open(back_to)
			else:
				world.load_slot(slot), Vector2(680, 66))
		b.disabled = not saving and data.is_empty()
		v.add_child(b)
	v.add_child(UI.button(tr("BACK"), _back))

func _text(title: String, body: String) -> void:
	var v := _center(1050)
	v.add_child(UI.label(tr(title), 36, UI.GOLD, "Black"))
	for line in body.split("\n"):
		var l := UI.label(line, 23, Color.WHITE, "Regular", HORIZONTAL_ALIGNMENT_LEFT)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 1050
		l.text_direction = Control.TEXT_DIRECTION_RTL
		v.add_child(l)
	v.add_child(UI.button(tr("BACK"), _back))

# ------------------------------------------------------------------ phone
func _phone(tab: String) -> void:
	for c in content.get_children():
		if c is CenterContainer:
			c.queue_free()
	var phone_width := 440.0 if world.phone_handheld else 1040.0
	var v := _center(phone_width)
	var mode_button := UI.button("📱 " + ("بازگشت به حالت معمولی" if world.phone_handheld else "گوشی در دست کاراکتر"), func():
		world.toggle_phone_handheld()
		_phone(tab), Vector2(400 if world.phone_handheld else 460, 48))
	v.add_child(mode_button)
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	for t in ["PHONE_MAP", "PHONE_MISSIONS", "PHONE_MESSAGES", "PHONE_CARS", "PHONE_ACH", "PHONE_GEAR"]:
		var b := UI.button(tr(t), func(): _phone(t), Vector2(82 if world.phone_handheld else 176, 52))
		if t == tab:
			b.add_theme_stylebox_override("normal", UI.box(Color(0.08, 0.5, 0.5), 16, UI.GOLD, 2, 10))
		tabs.add_child(b)
	v.add_child(tabs)
	var body := VBoxContainer.new()
	body.custom_minimum_size = Vector2(phone_width, 500)
	body.add_theme_constant_override("separation", 8)
	v.add_child(body)
	match tab:
		"PHONE_MAP":
			body.add_child(UI.label(tr("MAP_TITLE"), 26, UI.ACCENT, "Bold"))
			var map := Minimap.new()
			map.world = world
			map.full = true
			map.custom_minimum_size = Vector2(360 if world.phone_handheld else 460, 360 if world.phone_handheld else 460)
			map.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			body.add_child(map)
		"PHONE_MISSIONS":
			for i in Story.MISSIONS.size():
				var id: String = Story.MISSIONS[i].id
				var cur := int(G.state.mission)
				var mark := "✓ " if i < cur else ("◆ " if i == cur else "")
				var name_: String = tr(id + "_NAME") if i <= cur else tr("LOCKED")
				_line(body, mark + name_, 24, UI.GOLD if i == cur else Color.WHITE)
				if i == cur:
					_line(body, tr(id + "_DESC"), 19, Color(0.75, 0.85, 0.9))
					_line(body, world.missions.objective_text(), 19, UI.ACCENT)
		"PHONE_MESSAGES":
			_line(body, "%s: %s" % [tr("NAME_NASRIN"), tr("M1_DESC")], 21)
			for key in G.state.messages:
				_line(body, "%s: %s ✓" % [tr(key.replace("_DESC", "_NAME")), tr(key)], 19)
		"PHONE_CARS":
			_line(body, tr("CAR_HERO"), 34, UI.GOLD)
			_line(body, tr("CAR_HERO_D"), 22)
			_line(body, tr("CAR_STAT") % [G.fa(187), G.fa(int(float(G.state.fuel) * 100.0))], 22, UI.ACCENT)
			var call_button := UI.button(tr("BTN_CALL_CAR"), func():
				world.resume()
				world.call_car(), Vector2(460, 54))
			call_button.disabled = world.in_car
			body.add_child(call_button)
			for type in CarModels.TYPES:
				_line(body, "• " + tr(type.name), 21, Color(0.75, 0.82, 0.88))
			_line(body, "• " + tr("CAR_TAXI"), 21, Color(0.75, 0.82, 0.88))
		"PHONE_GEAR":
			_line(body, tr("GEAR_TITLE"), 28, UI.GOLD)
			_line(body, tr("GEAR_NOTICE"), 18, UI.ACCENT)
			_line(body, tr("GEAR_FIRE_STATS"), 17, Color(1.0, 0.55, 0.3))
			_line(body, tr("GEAR_WATER_STATS"), 17, Color(0.3, 0.8, 1.0))
			for item in [{"id":"vest","name":"GEAR_VEST","price":90000},{"id":"helmet","name":"GEAR_HELMET","price":55000},{"id":"jacket","name":"GEAR_JACKET","price":70000},{"id":"gloves","name":"GEAR_GLOVES","price":35000},{"id":"fire_orb","name":"GEAR_FIRE","price":180000},{"id":"water_blaster","name":"GEAR_WATER","price":160000}]:
				var owned: bool = item.id in G.state.get("gear", [])
				var equipped: bool = item.id == G.state.get("selected_gadget", "fire_orb")
				var row := HBoxContainer.new()
				row.add_child(UI.label(tr(item.name) + " • " + G.money_text(item.price), 19, Color.WHITE))
				if item.id in ["fire_orb", "water_blaster"] and owned:
					row.add_child(UI.button(tr("GEAR_EQUIPPED") if equipped else tr("GEAR_EQUIP"), func():
						G.state.selected_gadget = item.id
						world._refresh_gadget_prop()
						_phone("PHONE_GEAR"), Vector2(130, 44)))
				var buy := UI.button(tr("GEAR_OWNED") if owned else tr("GEAR_BUY"), func():
					if item.id in G.state.get("gear", []):
						return
					if G.spend(item.price):
						if not G.state.has("gear"):
							G.state.gear = []
						G.state.gear.append(item.id)
						if item.id in ["fire_orb", "water_blaster"] and not (G.state.get("selected_gadget", "") in G.state.gear):
							G.state.selected_gadget = item.id
						world._refresh_gadget_prop()
						_phone("PHONE_GEAR")
				, Vector2(150, 44))
				buy.disabled = owned
				row.add_child(buy)
				body.add_child(row)
		"PHONE_ACH":
			for id in G.ACHIEVEMENTS:
				var got: bool = id in G.state.ach
				_line(body, "%s — %s (%s)" % [tr(id), tr(id + "_D"), tr("UNLOCKED" if got else "LOCKED")], 22, UI.GOLD if got else Color(0.7, 0.72, 0.76))
	v.add_child(UI.button(tr("CLOSE"), func(): world.resume(), Vector2(320, 52)))

func _line(parent: Control, text: String, size_: int, color := Color.WHITE) -> void:
	var l := UI.label(text, size_, color, "Regular", HORIZONTAL_ALIGNMENT_LEFT)
	l.text_direction = Control.TEXT_DIRECTION_RTL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 420 if world.phone_handheld else 1040
	parent.add_child(l)
