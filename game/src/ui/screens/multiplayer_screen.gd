extends Control

var page: VBoxContainer
var body: VBoxContainer
var status: Label
var code_edit: LineEdit
var rooms_box: VBoxContainer
var player_count := 4
var selected_team_mode := false
var step := "home"

func _ready() -> void:
	Net.leave()
	page = UI.page(self, "بازی با دوستان", on_back)
	body = UI.vbox(18)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_child(body)
	status = UI.label("", 24, Color(1.0, 0.75, 0.75), HORIZONTAL_ALIGNMENT_CENTER)
	page.add_child(status)
	Net.status_changed.connect(_on_status)
	Net.lobby_changed.connect(_on_lobby)
	Net.rooms_changed.connect(_rooms)
	Net.start_discovery()
	_render()

func _clear_body() -> void:
	for child in body.get_children():
		child.queue_free()

func _render() -> void:
	_clear_body()
	match step:
		"home":
			body.add_child(UI.spacer())
			body.add_child(UI.button("ساخت اتاق", func():
				step = "count"
				_render(), UI.PINK, 36, Vector2(420, 100)))
			body.add_child(UI.button("جوین شدن", func():
				step = "join"
				_render(), UI.BLUE, 36, Vector2(420, 100)))
			body.add_child(UI.spacer())
		"count":
			body.add_child(UI.label("چند نفره؟", 36, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
			var grid := GridContainer.new()
			grid.columns = 4
			grid.add_theme_constant_override("h_separation", 12)
			grid.add_theme_constant_override("v_separation", 12)
			body.add_child(grid)
			for n in range(2, 9):
				var count := n
				var b := UI.button(Fa.num(count) + " نفر", func():
					player_count = count
					_render(), UI.BLUE, 27, Vector2(150, 76))
				b.modulate = Color.WHITE if player_count == count else Color(0.7, 0.7, 0.78)
				grid.add_child(b)
			body.add_child(UI.label("ظرفیت انتخاب‌شده: %s نفر" % Fa.num(player_count), 26, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
			body.add_child(UI.button("تأیید", func():
				step = "team"
				_render(), UI.GREEN, 32, Vector2(300, 82)))
		"team":
			body.add_child(UI.label("نوع مسابقه را انتخاب کن", 34, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
			var row := UI.hbox(16)
			row.alignment = BoxContainer.ALIGNMENT_CENTER
			body.add_child(row)
			var solo := UI.button("تکی", func():
				selected_team_mode = false
				_render(), UI.BLUE, 32, Vector2(220, 86))
			var team := UI.button("تیمی", func():
				selected_team_mode = true
				_render(), UI.VIOLET, 32, Vector2(220, 86))
			solo.modulate = Color.WHITE if not selected_team_mode else Color(0.65, 0.65, 0.72)
			team.modulate = Color.WHITE if selected_team_mode else Color(0.65, 0.65, 0.72)
			row.add_child(solo)
			row.add_child(team)
			body.add_child(UI.label("انتخاب: " + ("تیمی" if selected_team_mode else "تکی"), 26, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
			body.add_child(UI.button("تأیید و ساخت اتاق", _create_room, UI.GREEN, 30, Vector2(360, 84)))
		"join":
			body.add_child(UI.label("کد سه‌رقمی اتاق را وارد کن", 32, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
			code_edit = LineEdit.new()
			code_edit.placeholder_text = "مثلاً ۴۲۷"
			code_edit.max_length = 3
			code_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
			code_edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
			code_edit.custom_minimum_size.y = 76
			code_edit.add_theme_font_size_override("font_size", 36)
			body.add_child(code_edit)
			body.add_child(UI.button("پیوستن به اتاق", func(): _join(code_edit.text), UI.BLUE, 30, Vector2(340, 82)))
			body.add_child(UI.label("اتاق‌های پیدا‌شده در همین شبکه", 24, UI.MUTED))
			rooms_box = UI.vbox(8)
			var scroll := UI.scroll(rooms_box)
			scroll.custom_minimum_size.y = 120
			body.add_child(scroll)
			_rooms()

func _create_room() -> void:
	if Net.host(_profile(), player_count):
		Net.set_lobby_option("team_mode", selected_team_mode)
		Game.goto("lobby")
	else:
		Audio.ui("error")

func _profile() -> Dictionary:
	var id: int = Save.data.selected
	var c := Save.cosmetic(id)
	var p := Net.profile(id, c, c.alt)
	p.level = Save.pet_level(id)
	p.stage = Save.pet_stage(id)
	return p

func _join(value: String) -> void:
	var numeric := value.strip_edges()
	if numeric.length() != 3 or not numeric.is_valid_int():
		_on_status("کد باید دقیقاً سه رقم باشد.")
		Audio.ui("error")
		return
	if not Net.join(numeric, _profile()):
		Audio.ui("error")

func _rooms() -> void:
	if not is_instance_valid(rooms_box):
		return
	for child in rooms_box.get_children():
		child.queue_free()
	if Net.rooms.is_empty():
		rooms_box.add_child(UI.label("هنوز اتاقی پیدا نشده است…", 20, UI.MUTED))
		return
	for room_code in Net.rooms.keys():
		var code := str(room_code)
		rooms_box.add_child(UI.button("پیوستن به اتاق " + code, func(): _join(code), UI.GREEN, 24))

func _on_status(message: String) -> void:
	status.text = message

func _on_lobby() -> void:
	if Net.role == "client" and not Net.lobby.players.is_empty() and Net.lobby.players[0] != null:
		call_deferred("_enter_joined_lobby")

func _enter_joined_lobby() -> void:
	if not is_inside_tree() or Net.role != "client":
		return
	if Net.local_slot < 1 or Net.local_slot >= Net.lobby.players.size():
		return
	if Net.lobby.players[Net.local_slot] == null:
		return
	if Game.screen_name == "multiplayer":
		Game.goto("lobby")

func on_back() -> void:
	if step != "home":
		step = "home"
		status.text = ""
		_render()
		return
	Net.leave()
	Game.goto("menu")
