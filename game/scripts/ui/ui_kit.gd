class_name UI
extends RefCounted
## Shared look of the interface (glass panels, turquoise and saffron accents, Vazirmatn).

const ACCENT := Color(0.1, 0.78, 0.76)
const GOLD := Color(1.0, 0.76, 0.3)
const INK := Color(0.03, 0.06, 0.11)

static var _theme: Theme

static func font(weight := "Regular") -> Font:
	return load("res://assets/fonts/Vazirmatn-%s.ttf" % weight)

static func box(color: Color, radius := 18, border := Color(1, 1, 1, 0.1), width := 1, pad := 16) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.border_color = border
	s.set_border_width_all(width)
	s.set_content_margin_all(pad)
	return s

static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = 26
	t.set_stylebox("normal", "Button", box(Color(0.07, 0.12, 0.2, 0.86), 16, Color(1, 1, 1, 0.14), 1, 12))
	t.set_stylebox("hover", "Button", box(Color(0.06, 0.3, 0.34, 0.95), 16, ACCENT, 2, 12))
	t.set_stylebox("pressed", "Button", box(Color(0.08, 0.55, 0.53, 0.98), 16, GOLD, 2, 12))
	t.set_stylebox("disabled", "Button", box(Color(0.07, 0.09, 0.12, 0.6), 16, Color(1, 1, 1, 0.05), 1, 12))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_disabled_color", "Button", Color(1, 1, 1, 0.3))
	t.set_stylebox("panel", "PanelContainer", box(Color(0.03, 0.06, 0.11, 0.9), 24, Color(0.4, 0.9, 0.9, 0.22), 1, 22))
	t.set_stylebox("slider", "HSlider", box(Color(1, 1, 1, 0.16), 6, Color.TRANSPARENT, 0, 5))
	t.set_stylebox("grabber_area", "HSlider", box(ACCENT, 6, Color.TRANSPARENT, 0, 5))
	t.set_stylebox("grabber_area_highlight", "HSlider", box(ACCENT, 6, Color.TRANSPARENT, 0, 5))
	_theme = t
	return t

static func label(text: String, size := 26, color := Color.WHITE, weight := "Regular", align := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if weight != "Regular":
		l.add_theme_font_override("font", font(weight))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.65))
	l.add_theme_constant_override("outline_size", 5)
	return l

static func button(text: String, action: Callable, min_size := Vector2(320, 62)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.pressed.connect(func():
		Audio.play("click")
		action.call())
	return b
