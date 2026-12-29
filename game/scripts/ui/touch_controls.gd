class_name TouchControls
extends Control
## Multitouch joystick, camera drag and action buttons.

signal pressed(id: String)
signal look(delta: Vector2)

var stick := Vector2.ZERO
var car_mode := false
var enabled := false
var interact_visible := false
var enter_visible := false
var _stick_finger := -1
var _stick_origin := Vector2.ZERO
var _look_finger := -1
var _held := {}  # finger -> button id

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout_direction = Control.LAYOUT_DIRECTION_LTR

func set_enabled(on: bool) -> void:
	enabled = on
	visible = on
	stick = Vector2.ZERO
	_stick_finger = -1
	_look_finger = -1
	_held.clear()

func buttons() -> Dictionary:
	## id -> [centre, radius, text key]
	var s := size
	var out := {
		"pause": [Vector2(s.x * 0.5 - 70, 50), 34.0, "BTN_PAUSE"],
		"phone": [Vector2(s.x * 0.5 + 70, 50), 34.0, "BTN_PHONE"],
	}
	if car_mode:
		out["camera"] = [Vector2(s.x * 0.5 - 70, 105), 30.0, "BTN_CAMERA"]
		out["gas"] = [Vector2(s.x - 135, s.y - 150), 92.0, "BTN_GAS"]
		out["brake"] = [Vector2(s.x - 325, s.y - 105), 74.0, "BTN_BRAKE"]
		out["handbrake"] = [Vector2(s.x - 280, s.y - 275), 58.0, "BTN_HANDBRAKE"]
		out["exit"] = [Vector2(s.x - 85, s.y - 320), 54.0, "BTN_EXIT"]
		out["horn"] = [Vector2(s.x - 460, s.y - 70), 42.0, "BTN_HORN"]
		out["lights"] = [Vector2(s.x - 455, s.y - 180), 42.0, "BTN_LIGHTS"]
		if interact_visible:
			out["interact"] = [Vector2(s.x - 190, s.y - 410), 58.0, "BTN_INTERACT"]
	else:
		out["jump"] = [Vector2(s.x - 165, s.y - 270), 52.0, "BTN_JUMP"]
		out["sit"] = [Vector2(s.x - 285, s.y - 270), 48.0, "BTN_SIT"]
		out["sprint"] = [Vector2(s.x - 420, s.y - 145), 54.0, "BTN_SPRINT"]
		out["camera"] = [Vector2(s.x * 0.5 - 70, 105), 30.0, "BTN_CAMERA"]
		if not G.state.get("gear", []).filter(func(id): return id in ["fire_orb", "water_blaster"]).is_empty():
			out["shoot"] = [Vector2(s.x - 145, s.y - 405), 58.0, "BTN_GADGET"]
			out["switch"] = [Vector2(s.x - 275, s.y - 405), 48.0, "BTN_SWITCH"]
		if interact_visible:
			out["interact"] = [Vector2(s.x - 150, s.y - 140), 78.0, "BTN_INTERACT"]
		if enter_visible:
			out["enter"] = [Vector2(s.x - 320, s.y - 120), 70.0, "BTN_ENTER"]
	return out

func held(id: String) -> bool:
	return id in _held.values()

func _hit(p: Vector2) -> String:
	var all := buttons()
	for id in all:
		if p.distance_to(all[id][0]) <= all[id][1] * 1.15:
			return id
	return ""

func _input(event: InputEvent) -> void:
	if not enabled:
		return
	if event is InputEventScreenTouch:
		var p: Vector2 = make_input_local(event).position
		if event.pressed:
			var id := _hit(p)
			if id != "":
				_held[event.index] = id
				pressed.emit(id)
			elif p.x < size.x * 0.42 and p.y > size.y * 0.35:
				_stick_finger = event.index
				_stick_origin = p
			else:
				_look_finger = event.index
		else:
			_held.erase(event.index)
			if event.index == _stick_finger:
				_stick_finger = -1
				stick = Vector2.ZERO
			if event.index == _look_finger:
				_look_finger = -1
	elif event is InputEventScreenDrag:
		if event.index == _stick_finger:
			var p: Vector2 = make_input_local(event).position
			stick = ((p - _stick_origin) / 95.0).limit_length(1.0)
		elif event.index == _look_finger:
			look.emit(event.relative)

func _process(_delta: float) -> void:
	if enabled:
		queue_redraw()

func _draw() -> void:
	var font := UI.font("Bold")
	var origin := _stick_origin if _stick_finger >= 0 else Vector2(175, size.y - 165)
	draw_circle(origin, 105, Color(0.02, 0.06, 0.1, 0.35))
	draw_arc(origin, 105, 0, TAU, 64, Color(1, 1, 1, 0.35), 3.0, true)
	draw_circle(origin + stick * 80.0, 48, Color(0.1, 0.78, 0.76, 0.75))
	draw_arc(origin + stick * 80.0, 48, 0, TAU, 40, Color.WHITE, 2.0, true)
	var all := buttons()
	for id in all:
		var c: Vector2 = all[id][0]
		var r: float = all[id][1]
		var down := held(id)
		var col := Color(0.02, 0.06, 0.11, 0.55)
		if id == "gas":
			col = Color(0.05, 0.4, 0.36, 0.65)
		elif id == "brake":
			col = Color(0.5, 0.1, 0.1, 0.62)
		elif id == "interact" or id == "enter" or id == "jump" or id == "sit" or id == "shoot" or id == "switch" or id == "sprint":
			col = Color(0.55, 0.38, 0.05, 0.75)
		if down:
			col = col.lightened(0.3)
		draw_circle(c, r, col)
		draw_arc(c, r, 0, TAU, 56, Color(1, 1, 1, 0.55 if down else 0.32), 2.5, true)
		var fs := int(clampf(r * 0.36, 16.0, 30.0))
		draw_string(font, c + Vector2(-r, fs * 0.38), tr(all[id][2]), HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, fs, Color.WHITE)
