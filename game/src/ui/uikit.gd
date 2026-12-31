class_name UI
## Shared widgets and visual style.

const BG_TOP := Color(0.13, 0.09, 0.3)
const BG_BOTTOM := Color(0.05, 0.03, 0.13)
const PANEL := Color(0.16, 0.12, 0.34, 0.92)
const GOLD := Color(1.0, 0.78, 0.27)
const PINK := Color(0.93, 0.34, 0.62)
const BLUE := Color(0.27, 0.6, 1.0)
const GREEN := Color(0.24, 0.76, 0.5)
const VIOLET := Color(0.5, 0.36, 0.9)
const MUTED := Color(0.72, 0.7, 0.88)

static func box(color: Color, radius := 22, border := Color(0, 0, 0, 0), bw := 0, shadow := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.set_border_width_all(bw)
	s.border_color = border
	s.set_content_margin_all(14)
	s.shadow_size = shadow
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_offset = Vector2(0, shadow * 0.5)
	return s

static func label(text: String, size := 28, color := Color.WHITE, align := HORIZONTAL_ALIGNMENT_RIGHT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	# Alignment values are mirrored automatically in RTL layouts.
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if align == HORIZONTAL_ALIGNMENT_RIGHT else align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if size >= 34:
		l.add_theme_constant_override("outline_size", 8)
		l.add_theme_color_override("font_outline_color", Color(0.06, 0.03, 0.16, 0.9))
	return l

static func paragraph(text: String, size := 24, color := MUTED) -> Label:
	var l := label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.custom_minimum_size.x = 100
	return l

static func button(text: String, action: Callable, color := VIOLET, size := 30, min_size := Vector2(180, 76)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_outline_color", color.darkened(0.6))
	b.add_theme_constant_override("outline_size", 7)
	var normal := box(color, 26, color.lightened(0.35), 3, 8)
	var down := box(color.darkened(0.2), 26, color.lightened(0.2), 3, 2)
	var off := box(Color(0.3, 0.28, 0.4, 0.8), 26, Color(0.45, 0.42, 0.55), 2)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", normal)
	b.add_theme_stylebox_override("pressed", down)
	b.add_theme_stylebox_override("disabled", off)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pressed.connect(func():
		Audio.ui("click")
		b.pivot_offset = b.size * 0.5
		if b.is_inside_tree():
			var t := b.create_tween()
			t.tween_property(b, "scale", Vector2.ONE * 0.93, 0.06)
			t.tween_property(b, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK)
		action.call())
	return b

static func panel(color := PANEL, radius := 28) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(color, radius, Color(0.55, 0.45, 0.95, 0.45), 2, 10))
	return p

static func vbox(sep := 14) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v

static func hbox(sep := 14) -> HBoxContainer:
	var v := HBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v

static func spacer() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

static func _scroll_child_added(child: Node) -> void:
	_make_scroll_controls_pass(child)

static func _make_scroll_controls_pass(node: Node) -> void:
	if node is Control and not node is ScrollContainer:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_PASS
	if not node.child_entered_tree.is_connected(_scroll_child_added):
		node.child_entered_tree.connect(_scroll_child_added)
	for child in node.get_children():
		_make_scroll_controls_pass(child)

static func scroll(child: Control) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	s.scroll_deadzone = 6
	s.mouse_filter = Control.MOUSE_FILTER_STOP
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	child.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_make_scroll_controls_pass(child)
	s.add_child(child)
	return s

static func bar(value: float, maximum: float, color: Color, height := 18) -> ProgressBar:
	var p := ProgressBar.new()
	p.show_percentage = false
	p.max_value = maximum
	p.value = value
	p.custom_minimum_size = Vector2(160, height)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("background", box(Color(0, 0, 0, 0.4), height / 2))
	p.add_theme_stylebox_override("fill", box(color, height / 2))
	return p

## Standard screen skeleton: gradient backdrop, header with back button, body.
static func page(owner_node: Control, title: String, back: Callable) -> VBoxContainer:
	owner_node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	owner_node.layout_direction = Control.LAYOUT_DIRECTION_RTL
	var bg := Backdrop.new()
	owner_node.add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 46)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	owner_node.add_child(margin)
	var v := vbox(16)
	margin.add_child(v)
	var head := hbox(20)
	v.add_child(head)
	head.add_child(button("بازگشت", func():
		Audio.ui("back")
		back.call(), PINK, 26, Vector2(150, 68)))
	head.add_child(label(title, 44))
	head.add_child(spacer())
	head.add_child(coin_chip())
	return v

static func coin_chip() -> Control:
	var p := panel(Color(0.1, 0.07, 0.22, 0.95), 30)
	var h := hbox(18)
	p.add_child(h)
	h.add_child(label("سکه: " + Fa.num(Save.data.coins), 28, GOLD))
	h.add_child(label("سطح " + Fa.num(Save.player_level()), 28, Color(0.6, 0.85, 1.0)))
	return p

static func toast(parent: Node, text: String, color := PINK) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 40
	parent.add_child(layer)
	var p := panel(color.darkened(0.45))
	p.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	p.offset_bottom = -30
	p.offset_top = -30
	p.add_child(label(text, 28, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER))
	layer.add_child(p)
	var t := layer.create_tween()
	t.tween_interval(2.4)
	t.tween_property(p, "modulate:a", 0.0, 0.4)
	t.tween_callback(layer.queue_free)
