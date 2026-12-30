class_name UIKit
extends RefCounted
## سازنده‌ی مشترک رابط کاربری (تم، دکمه، پنل، ارقام فارسی).

static var _theme: Theme
static var bold: Font

static func fa(v: Variant) -> String:
	var s := str(int(v)) if v is float and v == floorf(v) else str(v)
	for i in 10:
		s = s.replace(str(i), "۰۱۲۳۴۵۶۷۸۹"[i])
	return s

static func clock(t: float) -> String:
	return fa("%d:%02d" % [int(t) / 60, int(t) % 60])

static func box(bg: Color, border: Color, radius := 18, width := 2, shadow := 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.shadow_color = Color(0, 0, 0, 0.45)
	s.shadow_size = shadow
	s.set_content_margin_all(12)
	return s

static func theme() -> Theme:
	if _theme:
		return _theme
	_theme = Theme.new()
	_theme.default_font = load("res://assets/fonts/Vazirmatn-Regular.ttf")
	_theme.default_font_size = 24
	bold = load("res://assets/fonts/Vazirmatn-ExtraBold.ttf")
	_theme.set_stylebox("normal", "Button", box(Color(0.09, 0.07, 0.2, 0.88), Color("c9a45a")))
	_theme.set_stylebox("hover", "Button", box(Color(0.16, 0.12, 0.32, 0.92), Color("ffd98a")))
	_theme.set_stylebox("pressed", "Button", box(Color(0.45, 0.3, 0.12, 0.95), Color("fff0c0")))
	_theme.set_stylebox("disabled", "Button", box(Color(0.07, 0.07, 0.1, 0.7), Color(0.35, 0.33, 0.4), 18, 1, 0))
	_theme.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	_theme.set_color("font_color", "Button", Color("fff3d6"))
	_theme.set_color("font_disabled_color", "Button", Color(0.55, 0.53, 0.6))
	_theme.set_font("font", "Button", bold)
	_theme.set_stylebox("panel", "PanelContainer", box(Color(0.06, 0.05, 0.14, 0.9), Color("8a74c8"), 24, 2, 18))
	_theme.set_color("font_color", "Label", Color("f2eefc"))
	return _theme

static func label(text: String, size := 24, color := Color("f2eefc"), center := true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.12, 0.9))
	l.add_theme_constant_override("outline_size", maxi(4, size / 6))
	if size >= 30:
		theme()
		l.add_theme_font_override("font", bold)
	if center:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

static func button(text: String, action: Callable, min_size := Vector2(260, 66), font_size := 26) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.add_theme_font_size_override("font_size", font_size)
	b.pressed.connect(func() -> void:
		Audio.play("ui")
		action.call())
	return b

static func vbox(sep := 14) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v

static func hbox(sep := 14) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	return h

static func scroller(content: Control) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(content)
	return s
