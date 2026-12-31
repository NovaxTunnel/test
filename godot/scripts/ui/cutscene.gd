extends Control
## میان‌پرده‌ی سینمایی: نقاشی با حرکت آرام دوربین، نوارهای سینمایی، چهره و دیالوگ تایپی.

const PORTRAITS := {"رادین": ["h_head", "ffffff"], "سروش": ["sage", "ffffff"], "نیلا": ["e_wisp0", "ffd0f0"], "زَروا": ["boss9", "ff9ab0"], "راوی": ["exit", "ffffff"]}

var lines: Array = []
var i := 0
var _chars := 0.0
var _text: Label
var _name: Label
var _face: TextureRect
var _bg: TextureRect
var _t := 0.0
var _next: Array = ["menu", {}]

func _ready() -> void:
	var p: Dictionary = get_meta("params", {})
	lines = p.get("lines", Story.PROLOGUE)
	_next = p.get("next", ["menu", {}])
	theme = UIKit.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Audio.music("menu")
	_bg = TextureRect.new()
	_bg.texture = load(App.world_bg_path(p.get("world", 0)))
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_bg)
	for top: bool in [true, false]:
		var bar := ColorRect.new()
		bar.color = Color(0, 0, 0, 0.9)
		bar.set_anchors_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
		bar.offset_top = 0.0 if top else -230.0
		bar.offset_bottom = 70.0 if top else 0.0
		add_child(bar)
	_face = TextureRect.new()
	_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_face.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_face.offset_left = -250
	_face.offset_top = -270
	_face.offset_right = -40
	_face.offset_bottom = -30
	add_child(_face)
	_name = UIKit.label("", 34, Color("ffe39a"), false)
	_name.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_name.offset_top = -214
	_name.offset_left = 80
	_name.offset_right = -280
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_name)
	_text = UIKit.label("", 28, Color.WHITE, false)
	_text.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_text.offset_top = -160
	_text.offset_left = 80
	_text.offset_right = -280
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	add_child(_text)
	var skip := UIKit.button("رد کردن", _finish, Vector2(150, 52), 20)
	skip.position = Vector2(24, 10)
	add_child(skip)
	_show()

func _show() -> void:
	var line: Array = lines[i]
	_name.text = line[0]
	_text.text = line[1]
	_chars = 0.0
	var face: Array = PORTRAITS.get(line[0], PORTRAITS["راوی"])
	_face.texture = App.icon(face[0])
	_face.modulate = Color(face[1])

func _process(delta: float) -> void:
	_t += delta
	_chars += delta * 45.0
	_text.visible_characters = int(_chars)
	_bg.pivot_offset = size * 0.5
	_bg.scale = Vector2.ONE * (1.08 + 0.05 * sin(_t * 0.12))
	_bg.position.x = sin(_t * 0.09) * 24.0

func _gui_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch and e.pressed:
		_advance()

func _advance() -> void:
	if _chars < _text.text.length():
		_chars = 10000.0
		return
	Audio.play("ui")
	i += 1
	if i >= lines.size():
		i = lines.size() - 1
		_finish()
	else:
		_show()

func _finish() -> void:
	App.goto(_next[0], _next[1])

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_finish()
