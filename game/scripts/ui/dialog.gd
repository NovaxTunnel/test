class_name DialogBox
extends Control
## Story subtitles with typewriter effect and talking animation.

var lines: Array = []
var index := 0
var speaker: Character
var done: Callable
var name_label: Label
var text_label: Label
var panel: PanelContainer

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UI.theme()
	panel = PanelContainer.new()
	panel.anchor_left = 0.12
	panel.anchor_right = 0.88
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_top = -240
	panel.offset_bottom = -24
	panel.layout_direction = Control.LAYOUT_DIRECTION_RTL
	var v := VBoxContainer.new()
	panel.add_child(v)
	name_label = UI.label("", 28, UI.GOLD, "Black", HORIZONTAL_ALIGNMENT_LEFT)
	text_label = UI.label("", 28, Color.WHITE, "Regular", HORIZONTAL_ALIGNMENT_LEFT)
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.text_direction = Control.TEXT_DIRECTION_RTL
	text_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(name_label)
	v.add_child(text_label)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_child(UI.button(tr("BTN_SKIP"), skip, Vector2(160, 52)))
	row.add_child(UI.button(tr("BTN_NEXT"), advance, Vector2(220, 52)))
	v.add_child(row)
	add_child(panel)
	panel.visible = false

func play(new_lines: Array, who: Character, when_done: Callable) -> void:
	lines = new_lines
	index = 0
	speaker = who
	done = when_done
	panel.visible = true
	_show()

func _show() -> void:
	name_label.text = tr(lines[index][0])
	text_label.text = tr(lines[index][1])
	text_label.visible_ratio = 0.0
	if speaker:
		speaker.talking(lines[index][0] != "NAME_ARASH")

func advance() -> void:
	if text_label.visible_ratio < 1.0:
		text_label.visible_ratio = 1.0
		return
	index += 1
	if index >= lines.size():
		skip()
	else:
		_show()

func skip() -> void:
	var cb := done
	close()
	if cb.is_valid():
		cb.call()

func close() -> void:
	if panel:
		panel.visible = false
	if speaker:
		speaker.talking(false)
	speaker = null
	done = Callable()

func is_open() -> bool:
	return panel.visible

func _process(delta: float) -> void:
	if panel.visible:
		text_label.visible_ratio = minf(1.0, text_label.visible_ratio + delta * 45.0 / maxf(1.0, text_label.text.length()))
