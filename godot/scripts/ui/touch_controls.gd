class_name TouchControls
extends Control
## کنترل چندلمسی قابل شخصی‌سازی + کیبورد (برای آزمایش روی دسکتاپ).

const BUTTONS := ["left", "right", "jump", "dash", "slash", "slide", "shield", "time"]
const DEFAULT := {
	"left": [0.085, 0.82, 1.15], "right": [0.215, 0.82, 1.15], "jump": [0.915, 0.79, 1.3], "dash": [0.805, 0.87, 1.0],
	"slash": [0.815, 0.66, 1.05], "slide": [0.695, 0.87, 0.9], "shield": [0.93, 0.56, 0.75], "time": [0.93, 0.41, 0.75],
}
const BASE_R := 62.0

var edit_mode := false
var selected := ""
var enabled := {"shield": true, "time": true}
var cooldowns := {}
var _fingers := {}
var _held := {}
var _pressed_edges := {}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func layout(name: String) -> Array:
	var c: Dictionary = SaveData.data.settings.controls
	return c.get(name, DEFAULT[name])

## ناحیه‌ی امن (بریدگی دوربین) را رعایت می‌کند.
func center_of(name: String) -> Vector2:
	var l := layout(name)
	var p := Vector2(l[0], l[1]) * size
	var win := Vector2(DisplayServer.window_get_size())
	var safe := DisplayServer.get_display_safe_area()
	if OS.has_feature("mobile") and win.x > 0:
		var k := size.x / win.x
		p.x = clampf(p.x, safe.position.x * k + 40.0, safe.end.x * k - 40.0)
	return p

func radius_of(name: String) -> float:
	return BASE_R * layout(name)[2]

func _hit(pos: Vector2) -> String:
	var best := ""
	var bd := 1.45
	for n: String in BUTTONS:
		if not enabled.get(n, true):
			continue
		var d := pos.distance_to(center_of(n)) / radius_of(n)
		if d < bd:
			bd = d
			best = n
	return best

func _input(e: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			var n := _hit(e.position)
			_fingers[e.index] = n
			if edit_mode:
				if n != "":
					selected = n
			elif n != "":
				_press(n)
		else:
			_fingers.erase(e.index)
			_refresh()
	elif e is InputEventScreenDrag and _fingers.has(e.index):
		if edit_mode:
			var n: String = _fingers[e.index]
			if n != "":
				var l := layout(n).duplicate()
				l[0] = clampf(e.position.x / size.x, 0.04, 0.96)
				l[1] = clampf(e.position.y / size.y, 0.2, 0.95)
				SaveData.data.settings.controls[n] = l
				SaveData.save()
		else:
			# لغزاندن انگشت بین چپ و راست بدون برداشتن
			var cur: String = _fingers[e.index]
			if cur == "left" or cur == "right":
				var n := _hit(e.position)
				if (n == "left" or n == "right") and n != cur:
					_fingers[e.index] = n
					_press(n)
					_refresh()
	queue_redraw()

func _press(n: String) -> void:
	_held[n] = true
	_pressed_edges[n] = true

func _refresh() -> void:
	_held.clear()
	for n: String in _fingers.values():
		if n != "":
			_held[n] = true

func release_all() -> void:
	_fingers.clear()
	_held.clear()
	_pressed_edges.clear()

func held(n: String) -> bool:
	if _held.get(n, false):
		return true
	match n:
		"left": return Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)
		"right": return Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)
		"jump": return Input.is_physical_key_pressed(KEY_SPACE) or Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)
		"slide": return Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)
	return false

var _key_prev := {}

## لبه‌ی فشردن از آخرین گام فیزیک (ضربه‌های خیلی کوتاه هم گم نمی‌شوند).
func just(n: String) -> bool:
	var key: int = {"jump": KEY_SPACE, "dash": KEY_SHIFT, "slash": KEY_J, "shield": KEY_K, "time": KEY_L}.get(n, 0)
	var down := key != 0 and Input.is_physical_key_pressed(key)
	if n == "jump":
		down = down or Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)
	var edge: bool = (down and not _key_prev.get(n, false)) or _pressed_edges.get(n, false)
	_key_prev[n] = down
	_pressed_edges.erase(n)
	return edge

func _draw() -> void:
	var op: float = SaveData.setting("opacity")
	for n: String in BUTTONS:
		if not enabled.get(n, true):
			continue
		var c := center_of(n)
		var r := radius_of(n)
		var down: bool = _held.get(n, false)
		draw_circle(c, r, Color(0.08, 0.05, 0.18, op * (0.85 if down else 0.55)))
		draw_arc(c, r, 0, TAU, 48, Color(1.0, 0.85, 0.55, op * (1.0 if down else 0.7)), 3.0, true)
		if edit_mode and selected == n:
			draw_arc(c, r + 8, 0, TAU, 48, Color(0.4, 1, 0.8), 4.0, true)
		var s := r * (1.0 if down else 1.08)
		draw_texture_rect_region(App.atlas, Rect2(c - Vector2(s, s) * 0.5, Vector2(s, s)), App.region("i_" + n), Color(1, 1, 1, minf(1.0, op + 0.2)))
		var cd: float = cooldowns.get(n, 0.0)
		if cd > 0.0:
			draw_arc(c, r * 0.82, -PI / 2, -PI / 2 + TAU * cd, 40, Color(0.5, 0.9, 1.0, 0.85), 7.0, true)
