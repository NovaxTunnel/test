extends Screen
## نقشه‌ی جهان: مسیر ده دنیا با کارت نقاشی هر کدام.

func _ready() -> void:
	setup("نقشه‌ی آسمان‌آباد", 9, 0.55)
	Audio.music("menu")
	Audio.ambient("")
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	for w in 10:
		var open := SaveData.world_unlocked(w)
		var card := Button.new()
		card.custom_minimum_size = Vector2(220, 270)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.disabled = not open
		card.clip_contents = true
		var v := UIKit.vbox(2)
		v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_KEEP_SIZE, 0)
		v.offset_left = 8
		v.offset_right = -8
		v.offset_top = 8
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var img := TextureRect.new()
		img.texture = load("res://assets/bg/thumb%02d.jpg" % (w + 1))
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		img.custom_minimum_size = Vector2(0, 130)
		img.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		img.modulate = Color.WHITE if open else Color(0.25, 0.22, 0.35)
		img.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(img)
		v.add_child(UIKit.label("%s. %s" % [UIKit.fa(w + 1), SaveData.index.worlds[w]], 22, Color("ffe7b0") if open else Color("77708a")))
		var desc := UIKit.label(Story.WORLD_DESC[w], 15, Color("cfc6ec"))
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(desc)
		v.add_child(UIKit.label("★ %s / %s" % [UIKit.fa(SaveData.world_stars(w)), UIKit.fa(69)] if open else "قفل", 17, Color("9ff4ff")))
		card.add_child(v)
		card.pressed.connect(_open.bind(w))
		grid.add_child(card)
	body.add_child(UIKit.scroller(grid))

func _open(w: int) -> void:
	Audio.play("ui")
	if w > 0 and not SaveData.data.seen.has("w%d" % w):
		SaveData.data.seen["w%d" % w] = true
		SaveData.save()
		App.goto("story", {"lines": Story.WORLD_INTRO[w], "world": w, "next": ["levels", {"world": w}]})
	else:
		App.goto("levels", {"world": w})
