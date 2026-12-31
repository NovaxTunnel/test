extends Control

var status: Label
var code_edit: LineEdit
var rooms_box: VBoxContainer
var player_count := 4
var count_label: Label
var team_mode := false
var team_mode_button: Button

func _ready() -> void:
	Net.leave()
	var v := UI.page(self, "بازی محلی روی وای‌فای", on_back)
	var compact := get_viewport_rect().size.x < 1050.0
	var body_scroll := ScrollContainer.new()
	body_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(body_scroll)
	var body := UI.vbox(12 if compact else 16)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_scroll.add_child(body)
	body.add_child(UI.paragraph("همه‌ی گوشی‌ها باید به یک وای‌فای یا هات‌اسپات وصل باشند. اینترنت لازم نیست.", 18 if compact else 24))
	rooms_box = UI.vbox(6)
	if compact:
		body.add_child(UI.label("اتاق‌های پیدا‌شده در شبکه:", 20, UI.MUTED))
		var room_scroll := UI.scroll(rooms_box)
		room_scroll.custom_minimum_size.y = 90
		room_scroll.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		body.add_child(room_scroll)
	var count_row: Container = GridContainer.new() if compact else UI.hbox(12)
	if compact:
		(count_row as GridContainer).columns = 4
	else:
		(count_row as HBoxContainer).alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(count_row)
	count_label = UI.label("ظرفیت اتاق: ۴ نفر", 22 if compact else 28, UI.GOLD)
	count_row.add_child(count_label)
	for n in range(2, 9):
		count_row.add_child(UI.button(Fa.num(n), func(): _set_player_count(n), UI.BLUE, 20 if compact else 24, Vector2(76, 54) if compact else Vector2(180, 76)))

	var mode_row := UI.hbox(12)
	mode_row.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(mode_row)
	mode_row.add_child(UI.label("قانون بازی:", 24, UI.GOLD))
	team_mode_button = UI.button("تکی", func():
		team_mode = not team_mode
		team_mode_button.text = "تیمی" if team_mode else "تکی"
	, UI.VIOLET, 24)
	mode_row.add_child(team_mode_button)
	# On phones the two panels must stack vertically; a horizontal row
	# places the join panel outside the visible viewport.
	var row: BoxContainer = UI.vbox(18) if compact else UI.hbox(24)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(row)
	var host_panel := UI.panel()
	host_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if compact:
		host_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(host_panel)
	var h := UI.vbox(18)
	host_panel.add_child(h)
	h.add_child(UI.label("میزبان", 34, UI.GOLD))
	h.add_child(UI.paragraph("ظرفیت را انتخاب کن، اتاق بساز و کد را برای دوستانت بفرست.", 24))
	h.add_child(UI.spacer())
	h.add_child(UI.button("ساخت اتاق", func():
		if Net.host(_profile(), player_count):
			Net.set_lobby_option("team_mode", team_mode)
			Game.goto("lobby")
		else:
			Audio.ui("error")
	, UI.PINK, 40, Vector2(340, 110)))
	var join_panel := UI.panel()
	join_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if compact:
		join_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(join_panel)
	if compact:
		row.move_child(join_panel, 0)
	var j := UI.vbox(14)
	join_panel.add_child(j)
	j.add_child(UI.label("پیوستن به اتاق", 34, UI.GOLD))
	code_edit = LineEdit.new()
	code_edit.placeholder_text = "کد ۳ حرفی اتاق"
	code_edit.max_length = 3
	code_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	code_edit.custom_minimum_size.y = 62 if compact else 76
	code_edit.add_theme_font_size_override("font_size", 28 if compact else 36)
	var room_scroll := UI.scroll(rooms_box)
	room_scroll.custom_minimum_size.y = 116 if compact else 150
	room_scroll.size_flags_vertical = Control.SIZE_SHRINK_BEGIN if compact else Control.SIZE_EXPAND_FILL
	j.add_child(code_edit)
	j.add_child(UI.button("پیوستن", func(): _join(code_edit.text), UI.BLUE, 30 if compact else 36, Vector2(280, 72) if compact else Vector2(340, 90)))
	if not compact:
		j.add_child(UI.label("اتاق‌های پیدا‌شده در شبکه:", 24, UI.MUTED))
		j.add_child(room_scroll)
	status = UI.label("", 28, Color(1.0, 0.75, 0.75), HORIZONTAL_ALIGNMENT_CENTER)
	body.add_child(status)
	Net.status_changed.connect(_on_status)
	Net.lobby_changed.connect(_on_lobby)
	Net.rooms_changed.connect(_rooms)
	Net.start_discovery()
	_rooms()

func _set_player_count(value: int) -> void:
	player_count = clampi(value, 2, 8)
	count_label.text = "ظرفیت اتاق: %s نفر" % Fa.num(player_count)

func _exit_tree() -> void:
	Net.stop_discovery()

func _profile() -> Dictionary:
	var id: int = Save.data.selected
	var c := Save.cosmetic(id)
	var p := Net.profile(id, c, c.alt)
	p.level = Save.pet_level(id)
	p.stage = Save.pet_stage(id)
	return p

func _join(code: String) -> void:
	if not Net.join(code, _profile()):
		Audio.ui("error")

func _rooms() -> void:
	for c in rooms_box.get_children():
		c.queue_free()
	if Net.rooms.is_empty():
		rooms_box.add_child(UI.label("در حال جست‌وجو…", 22, UI.MUTED))
	for room_code in Net.rooms:
		rooms_box.add_child(UI.button("ورود به اتاق " + room_code, func(): _join(room_code), UI.GREEN, 26))

func _on_status(text: String) -> void:
	status.text = text

func _on_lobby() -> void:
	# Defer scene replacement until the incoming RPC/signal has fully returned.
	# This avoids freeing this screen from inside its own signal callback.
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
	Net.leave()
	Game.goto("menu")
