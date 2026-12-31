extends Control

func _ready() -> void:
	var v := UI.page(self, "انتخاب میدان", on_back)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	v.add_child(UI.scroll(grid))
	for a in ArenaDefs.LIST:
		var local_match: bool = Game.setup.mode == "local" and Net.role == "host"
		var open: bool = Save.player_level() >= a.unlock or Game.setup.mode == "practice" or local_match
		var p := UI.panel((a.a as Color).darkened(0.35))
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var box := UI.vbox(8)
		p.add_child(box)
		var sky := ColorRect.new()
		sky.custom_minimum_size = Vector2(0, 18)
		sky.color = a.horizon
		box.add_child(sky)
		var preview := MapPreview.new()\n\t\tpreview.arena_id = a.id\n\t\tpreview.custom_minimum_size = Vector2(220, 150)\n\t\tbox.add_child(preview)\n\t\tbox.add_child(UI.label(a.name, 30))
		var d := UI.paragraph(a.desc, 20, Color(0.93, 0.93, 1.0))
		d.custom_minimum_size.y = 62
		box.add_child(d)
		var b := UI.button("انتخاب" if open else "سطح " + Fa.num(a.unlock), _choose_map.bind(a.id, local_match), UI.VIOLET if open else Color(0.3, 0.3, 0.4), 24, Vector2(160, 62))
		b.disabled = not open
		box.add_child(b)
		grid.add_child(p)

func _choose_map(id: String, local_match: bool) -> void:
	if local_match:
		Net.set_arena(id)
		Game.goto("lobby")
	else:
		Game.setup.arena = id
		Game.goto("setup")

func on_back() -> void:
	if Game.setup.mode == "local" and Net.role == "host":
		Game.goto("lobby")
	else:
		Game.goto("modes")
