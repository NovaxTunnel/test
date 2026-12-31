extends Control

var preview: PetPreview

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layout_direction = Control.LAYOUT_DIRECTION_RTL
	add_child(Backdrop.new())
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 40)
	add_child(margin)
	var row := UI.hbox(30)
	margin.add_child(row)

	var menu := UI.vbox(14)
	menu.custom_minimum_size.x = 420
	menu.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(menu)
	var title := UI.label("افسانه‌های میدان پت", 54, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	menu.add_child(title)
	var entries := [
		["شروع مبارزه", func(): Game.goto("modes"), UI.PINK],
		["بازی دوستانه", func(): Game.goto("multiplayer"), UI.BLUE],
		["مجموعه‌ی پت‌ها", func(): Game.goto("collection"), UI.VIOLET],
		["دستاوردها و آمار", func(): Game.goto("achievements"), UI.GREEN],
	]
	var i := 0
	for e in entries:
		var b := UI.button(e[0], e[1], e[2], 34, Vector2(420, 86))
		menu.add_child(b)
		b.modulate.a = 0.0
		create_tween().tween_property(b, "modulate:a", 1.0, 0.3).set_delay(0.08 * i)
		i += 1
	var small := UI.hbox(14)
	menu.add_child(small)
	for e in [["تنظیمات", "settings"], ["آموزش", "tutorial"]]:
		var b := UI.button(e[0], func(): Game.goto(e[1]), Color(0.3, 0.26, 0.55), 26, Vector2(200, 68))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		small.add_child(b)

	var stage := UI.vbox(0)
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(stage)
	preview = PetPreview.new()
	stage.add_child(preview)
	var p := PetDB.get_pet(Save.data.selected)
	preview.show_pet(p, Save.pet_stage(p.id), Save.cosmetic(p.id))
	stage.add_child(UI.label(p.display_name, 36, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER))

	var side := UI.vbox(14)
	side.custom_minimum_size.x = 360
	row.add_child(side)
	side.add_child(UI.coin_chip())
	var daily := UI.panel()
	side.add_child(daily)
	var d := UI.vbox(8)
	daily.add_child(d)
	d.add_child(UI.label("مأموریت‌های امروز", 30, UI.GOLD))
	for c in Save.daily().list:
		var text: String = c.text % Fa.num(int(c.goal))
		d.add_child(UI.paragraph(text, 22, Color.WHITE))
		var h := UI.hbox(10)
		d.add_child(h)
		h.add_child(UI.bar(c.progress, c.goal, UI.GREEN, 14))
		h.add_child(UI.label("انجام شد" if c.done else Fa.num(int(c.reward)) + " سکه", 19, UI.GREEN if c.done else UI.GOLD))

func on_back() -> void:
	get_tree().quit()
