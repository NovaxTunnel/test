class_name Screen
extends Control
## پایه‌ی صفحه‌های منو: پس‌زمینه‌ی نقاشی، ذرات شناور، عنوان و دکمه‌ی بازگشت (Back اندروید).

var body: VBoxContainer
var back_target := "menu"
var back_params := {}
var _motes: Array[Vector3] = []
var _t := 0.0
var _bg: TextureRect

func setup(title: String, bg_world := 0, dim := 0.45) -> void:
	theme = UIKit.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg = TextureRect.new()
	_bg.texture = load(App.world_bg_path(bg_world))
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.modulate = Color(1 - dim, 1 - dim, 1 - dim * 0.8)
	_bg.show_behind_parent = true
	add_child(_bg)
	for i in 40:
		_motes.append(Vector3(randf(), randf(), randf()))
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 56)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	add_child(margin)
	body = UIKit.vbox(16)
	margin.add_child(body)
	if title != "":
		var head := HBoxContainer.new()
		var back := UIKit.button("بازگشت", go_back, Vector2(160, 56), 22)
		head.add_child(back)
		var l := UIKit.label(title, 40, Color("ffe7b0"))
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(l)
		var coins := UIKit.label("◆ " + UIKit.fa(SaveData.data.coins), 30, Color("9ff4ff"))
		coins.name = "Coins"
		coins.custom_minimum_size.x = 160
		head.add_child(coins)
		body.add_child(head)

func refresh_coins() -> void:
	var c := find_child("Coins", true, false) as Label
	if c:
		c.text = "◆ " + UIKit.fa(SaveData.data.coins)

func go_back() -> void:
	App.goto(back_target, back_params)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		go_back()

func _process(delta: float) -> void:
	_t += delta
	queue_redraw()

func _draw() -> void:
	var r: Rect2 = App.region("glow")
	for m in _motes:
		var p := Vector2(fposmod(m.x + _t * 0.008 * (m.z + 0.3), 1.0), fposmod(m.y - _t * 0.015 * (m.z + 0.2), 1.0)) * size
		var s := 6.0 + m.z * 16.0
		draw_texture_rect_region(App.atlas, Rect2(p - Vector2(s, s) * 0.5, Vector2(s, s)), r, Color(1, 0.85, 0.55, 0.35 + 0.3 * sin(_t * 2.0 + m.x * 20.0)))
