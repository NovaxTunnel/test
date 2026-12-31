extends Control

var status: Label
var code_edit: LineEdit
var rooms_box: VBoxContainer

func _ready() -> void:
	Net.leave()
	var v := UI.page(self, "بازی دونفره روی وای‌فای", on_back)
	v.add_child(UI.paragraph("هر دو گوشی باید به یک وای‌فای وصل باشند، یا یکی نقطه‌ی اتصال (هات‌اسپات) بسازد و دیگری به آن وصل شود. اینترنت لازم نیست.", 24))
	var row := UI.hbox(24)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(row)

	var host_panel := UI.panel()
	host_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(host_panel)
	var h := UI.vbox(18)
	host_panel.add_child(h)
	h.add_child(UI.label("بازیکن اول", 34, UI.GOLD))
	h.add_child(UI.paragraph("اتاق بساز، کد اتاق را به دوستت بده و منتظر بمان.", 24))
	h.add_child(UI.spacer())
	h.add_child(UI.button("ساخت اتاق", func():
		if Net.host(_profile()):
			Game.goto("lobby")
		else:
			Audio.ui("error"), UI.PINK, 40, Vector2(340, 110)))

	var join_panel := UI.panel()
	join_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(join_panel)
	var j := UI.vbox(14)
	join_panel.add_child(j)
	j.add_child(UI.label("بازیکن دوم", 34, UI.GOLD))
	code_edit = LineEdit.new()
	code_edit.placeholder_text = "کد هشت‌نویسه‌ای اتاق"
	code_edit.max_length = 8
	code_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	code_edit.custom_minimum_size.y = 76
	code_edit.add_theme_font_size_override("font_size", 36)
	j.add_child(code_edit)
	j.add_child(UI.button("پیوستن به اتاق", func(): _join(code_edit.text), UI.BLUE, 36, Vector2(340, 90)))
	j.add_child(UI.label("اتاق‌های پیدا‌شده در شبکه:", 24, UI.MUTED))
	rooms_box = UI.vbox(8)
	j.add_child(UI.scroll(rooms_box))

	status = UI.label("", 28, Color(1.0, 0.75, 0.75), HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(status)
	Net.status_changed.connect(_on_status)
	Net.lobby_changed.connect(_on_lobby)
	Net.rooms_changed.connect(_rooms)
	Net.start_discovery()
	_rooms()

func _exit_tree() -> void:
	Net.stop_discovery()

func _profile() -> Dictionary:
	var id: int = Save.data.selected
	var c := Save.cosmetic(id)
	return Net.profile(id, c, c.alt)

func _join(code: String) -> void:
	if not Net.join(code, _profile()):
		Audio.ui("error")

func _rooms() -> void:
	for c in rooms_box.get_children():
		c.queue_free()
	if Net.rooms.is_empty():
		rooms_box.add_child(UI.label("در حال جست‌وجو…", 22, UI.MUTED))
	for code in Net.rooms:
		rooms_box.add_child(UI.button("ورود به اتاق " + code, func(): _join(code), UI.GREEN, 26))

func _on_status(text: String) -> void:
	status.text = text

func _on_lobby() -> void:
	if Net.role == "client" and Net.lobby.players[0] != null:
		Game.goto("lobby")

func on_back() -> void:
	Net.leave()
	Game.goto("menu")
