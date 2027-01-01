class_name BattleHud
extends CanvasLayer
## Touch controls and match information.

var screen: Node
var canvas: Control
var overlay: Control
var banner_label: Label
var banner_t := 0.0
var target_id := -1
var time := 0.0

var stick_finger := -1
var stick_origin := Vector2.ZERO
var stick_value := Vector2.ZERO
var buttons: Array = [] # {slot, pos, r, finger}
var presses := 0
var _basic_held := false
var _font: Font

func _fixed_stick_origin() -> Vector2:
	return Vector2(200, canvas.size.y - 160)

const SLOT_COLORS := [Color(0.95, 0.45, 0.3), Color(0.55, 0.4, 0.95), Color(0.25, 0.68, 0.95), Color(0.25, 0.75, 0.5), Color(1.0, 0.72, 0.2), Color(0.6, 0.62, 0.75)]
const SLOT_NAMES := ["ضربه", "ویژه", "دفاع", "حرکت", "نهایی", "جاخالی"]
const KEYS := [KEY_J, KEY_K, KEY_L, KEY_I, KEY_U, KEY_SPACE]

func setup(s: Node) -> void:
	screen = s
	layer = 10
	canvas = Control.new()
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.draw.connect(_draw_hud)
	add_child(canvas)
	_font = canvas.get_theme_default_font()
	banner_label = UI.label("", 90, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	banner_label.set_anchors_preset(Control.PRESET_CENTER)
	banner_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	banner_label.grow_vertical = Control.GROW_DIRECTION_BOTH
	banner_label.offset_top = -110
	banner_label.offset_bottom = -110
	banner_label.add_theme_constant_override("outline_size", 22)
	add_child(banner_label)
	var pause := UI.button("توقف", show_pause, Color(0.25, 0.2, 0.45), 22, Vector2(110, 54))
	pause.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	pause.offset_left = -130
	pause.offset_right = -20
	pause.offset_top = 122
	add_child(pause)
	for i in 6:
		buttons.append({"slot": i, "pos": Vector2.ZERO, "r": 50.0, "finger": -1})

func _layout() -> void:
	var s := canvas.size
	var base := Vector2(s.x - 150, s.y - 140)
	var spec := [[Vector2.ZERO, 92.0], [Vector2(-185, 40), 62.0], [Vector2(-160, -105), 60.0], [Vector2(-20, -178), 56.0], [Vector2(-305, -45), 70.0], [Vector2(-325, 68), 52.0]]
	for i in 6:
		buttons[i].pos = base + spec[i][0]
		buttons[i].r = spec[i][1]

func move_vector() -> Vector2:
	var k := Vector2(
		float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),
		float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)))
	if k != Vector2.ZERO:
		return k.normalized()
	return stick_value

func held_bits() -> int:
	return 1 if _basic_held or Input.is_physical_key_pressed(KEY_J) else 0

func take_presses() -> int:
	var p := presses
	presses = 0
	return p

func _input(event: InputEvent) -> void:
	if overlay:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_down(event.index, event.position)
		else:
			_up(event.index)
	elif event is InputEventScreenDrag:
		_drag(event.index, event.position)
	elif not DisplayServer.is_touchscreen_available():
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_down(99, event.position)
			else:
				_up(99)
		elif event is InputEventMouseMotion:
			_drag(99, event.position)
	if event is InputEventKey and event.pressed and not event.echo:
		if Game.is_tv_build():
			_handle_tv_key(event)
		else:
			var i := KEYS.find(event.physical_keycode)
			if i >= 0:
				presses |= 1 << i

func _handle_tv_key(event: InputEventKey) -> void:
	var code := int(event.keycode)
	var physical := int(event.physical_keycode)
	# Android TV remotes: D-pad moves; OK/Enter attacks; Menu triggers Ultimate.
	if code in [KEY_ENTER, KEY_KP_ENTER] or physical in [KEY_ENTER, KEY_KP_ENTER]:
		presses |= 1 << 0
		return
	if code == KEY_MENU or physical == KEY_MENU:
		presses |= 1 << 4
		return
	# Standard Android TV colored-key codes (PROG_RED/GREEN/YELLOW/BLUE).
	match code:
		183: presses |= 1 << 5 # Red: dodge
		184: presses |= 1 << 1 # Green: special
		185: presses |= 1 << 2 # Yellow: defense
		186: presses |= 1 << 3 # Blue: dash
		KEY_ESCAPE, KEY_BACK:
			screen.on_back()
		_:
			pass

func _down(finger: int, p: Vector2) -> void:
	for b in buttons:
		if p.distance_to(b.pos) <= b.r * 1.12:
			b.finger = finger
			presses |= 1 << b.slot
			if b.slot == 0:
				_basic_held = true
			return
	if p.y < 160:
		return
	if p.x < canvas.size.x * 0.45:
		stick_finger = finger
		stick_origin = _fixed_stick_origin() if bool(Save.data.settings.get("stick_fixed", false)) else p
		stick_value = Vector2.ZERO
		return
	# Tap on an enemy to lock it as the target.
	var sim: BattleSim = screen.sim
	var me := sim.get_fighter(screen.local_id)
	for f in sim.fighters:
		if f.alive and me and f.team != me.team and (screen.view.screen_pos(f) + Vector2(0, 70)).distance_to(p) < 110:
			target_id = -1 if target_id == f.id else f.id

func _drag(finger: int, p: Vector2) -> void:
	if finger == stick_finger:
		var d := p - stick_origin
		if d.length() > 100.0:
			stick_origin += d - d.limit_length(100.0)
		stick_value = (d / 90.0).limit_length(1.0)
		if stick_value.length() < 0.12:
			stick_value = Vector2.ZERO

func _up(finger: int) -> void:
	if finger == stick_finger:
		stick_finger = -1
		stick_value = Vector2.ZERO
	for b in buttons:
		if b.finger == finger:
			b.finger = -1
			if b.slot == 0:
				_basic_held = false

func refresh(delta: float) -> void:
	time += delta
	_layout()
	banner_t -= delta
	banner_label.visible = banner_t > 0.0
	banner_label.modulate.a = clampf(banner_t * 2.5, 0.0, 1.0)
	var sim: BattleSim = screen.sim
	if sim.state == "countdown" and sim.state_t > 0.0 and sim.state_t <= 3.0:
		banner(Fa.num(int(ceil(sim.state_t))), 0.2)
	canvas.queue_redraw()

func banner(text: String, dur := 1.4) -> void:
	banner_label.text = text
	banner_t = dur

func handle_event(ev: Dictionary) -> void:
	match ev.e:
		"go": banner("بجنگ!", 0.9)
		"round":
			var me: Fighter = screen.sim.get_fighter(screen.local_id)
			banner("دور از آنِ تو!" if me and ev.winner == me.team else "دور از دست رفت", 1.8)
		"wave": banner("موج " + Fa.num(ev.n), 1.6)
		"announce": banner(ev.text, 1.4)

func _text(pos: Vector2, text: String, size: int, color := Color.WHITE, width := 360.0, align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	var p := pos - Vector2(width * 0.5, 0)
	canvas.draw_string_outline(_font, p, text, align, width, size, 8, Color(0.05, 0.02, 0.12, 0.9), TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_RTL)
	canvas.draw_string(_font, p, text, align, width, size, color, TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_RTL)

func _rrect(r: Rect2, color: Color, radius := 10) -> void:
	canvas.draw_style_box(UI.box(color, radius), r)

func _draw_hud() -> void:
	var sim: BattleSim = screen.sim
	var view: BattleView = screen.view
	var me := sim.get_fighter(screen.local_id)
	var w := canvas.size.x
	var my_team := me.team if me else 0

	# Overhead bars.
	for f in sim.fighters:
		if not f.alive:
			continue
		var p := view.screen_pos(f)
		var bw := 60.0 if f.is_summon else (190.0 if f.is_boss else 110.0)
		var col := Color(0.35, 0.95, 0.45) if f.team == my_team else Color(1.0, 0.35, 0.35)
		_rrect(Rect2(p.x - bw / 2 - 3, p.y - 3, bw + 6, 16), Color(0.05, 0.02, 0.1, 0.8), 8)
		var ratio := clampf(f.hp / f.max_hp, 0.0, 1.0)
		if ratio > 0.0:
			_rrect(Rect2(p.x - bw / 2, p.y, bw * ratio, 10), col, 5)
		if f.shield > 0.0:
			_rrect(Rect2(p.x - bw / 2, p.y, bw * clampf(f.shield / f.max_hp, 0.0, 1.0), 4), Color(0.8, 0.95, 1.0), 2)
		if not f.is_summon:
			var tags := []
			for s in f.status:
				if Elements.STATUS_NAMES.has(s):
					tags.append(Elements.STATUS_NAMES[s])
			if not tags.is_empty():
				_text(p + Vector2(0, -12), "، ".join(tags), 22, Color(1.0, 0.85, 0.5))
		if f.id == target_id:
			canvas.draw_arc(p + Vector2(0, 75), 58 + sin(time * 6) * 4, 0, TAU, 32, Color(1, 0.3, 0.3), 4)

	# Fighter panels: self on the right (RTL reading start), opponent on the left.
	if me:
		_panel(me, Rect2(w - 470, 14, 450, 98), true)
	var foe: Fighter = null
	for f in sim.fighters:
		if f.team != my_team and not f.is_summon and f.alive and (foe == null or f.is_boss):
			foe = f
	if foe:
		_panel(foe, Rect2(20, 14, 450, 98), false)

	# Center information.
	var center := Vector2(w / 2, 56)
	_rrect(Rect2(w / 2 - 110, 10, 220, 74), Color(0.1, 0.06, 0.24, 0.85), 26)
	match sim.mode:
		"survival":
			_text(center, "موج " + Fa.num(sim.wave), 38, UI.GOLD)
		"practice":
			_text(center, "تمرین آزاد", 30, UI.GOLD)
		"boss":
			_text(center, "نبرد غول", 34, Color(1.0, 0.5, 0.4))
		_:
			_text(center, Fa.clock(sim.time_left), 40, Color.WHITE if sim.time_left > 15 else Color(1.0, 0.4, 0.35))
			if sim.score.size() <= 2:
				for i in sim.rounds_to_win:
					canvas.draw_circle(Vector2(w / 2 + 130 + i * 30, 46), 10, Color(0.35, 0.95, 0.45) if sim.score[my_team] > i else Color(1, 1, 1, 0.25))
					var foe_team := 1 - my_team
					canvas.draw_circle(Vector2(w / 2 - 130 - i * 30, 46), 10, Color(1.0, 0.35, 0.35) if foe_team < sim.score.size() and sim.score[foe_team] > i else Color(1, 1, 1, 0.25))
			else:
				for team in sim.score.size():
					var x := w / 2.0 + (float(team) - float(sim.score.size() - 1) * 0.5) * 42.0
					var col: Color = BattleView.TEAM_PALETTE[team % BattleView.TEAM_PALETTE.size()]
					for round_index in sim.rounds_to_win:
						canvas.draw_circle(Vector2(x, 46 + round_index * 22), 8, col if sim.score[team] > round_index else Color(col.r, col.g, col.b, 0.22))

	# Joystick.
	var origin := _fixed_stick_origin() if bool(Save.data.settings.get("stick_fixed", false)) else (stick_origin if stick_finger >= 0 else _fixed_stick_origin())
	canvas.draw_circle(origin, 108, Color(0.1, 0.06, 0.25, 0.35))
	canvas.draw_arc(origin, 108, 0, TAU, 48, Color(1, 1, 1, 0.45), 4, true)
	canvas.draw_circle(origin + stick_value * 80.0, 48, Color(1, 1, 1, 0.75 if stick_finger >= 0 else 0.45))

	if me == null:
		return
	for b in buttons:
		var slot: int = b.slot
		var a := me.ability(slot)
		var p: Vector2 = b.pos
		var r: float = b.r * (0.92 if b.finger >= 0 else 1.0)
		var col: Color = SLOT_COLORS[slot]
		var ready = me.cds[slot] <= 0.0 and me.energy >= a.get("cost", 0.0) and (slot != 4 or me.ult >= 100.0)
		canvas.draw_circle(p + Vector2(0, 5), r, Color(0, 0, 0, 0.3))
		canvas.draw_circle(p, r, col.darkened(0.05) if ready else col.darkened(0.62))
		canvas.draw_circle(p - Vector2(0, r * 0.18), r * 0.7, Color(1, 1, 1, 0.1))
		canvas.draw_arc(p, r, 0, TAU, 48, col.lightened(0.45) if ready else Color(1, 1, 1, 0.2), 4, true)
		_icon(slot, p - Vector2(0, r * 0.18), r * 0.34, Color(1, 1, 1, 1.0 if ready else 0.45))
		_text(p + Vector2(0, r * 0.55), SLOT_NAMES[slot], int(r * 0.3))
		if me.cds[slot] > 0.05:
			var frac := clampf(me.cds[slot] / maxf(0.1, a.get("cd", 1.0) if slot != 5 else 2.6), 0.0, 1.0)
			canvas.draw_arc(p, r - 9, -PI / 2, -PI / 2 + TAU * frac, 48, Color(1, 1, 1, 0.8), 8, true)
			if me.cds[slot] > 1.0:
				_text(p + Vector2(0, 6), Fa.num(int(ceil(me.cds[slot]))), int(r * 0.6))
		if slot == 4:
			canvas.draw_arc(p, r + 8, -PI / 2, -PI / 2 + TAU * me.ult / 100.0, 56, UI.GOLD, 7, true)
			if me.ult >= 100.0:
				canvas.draw_arc(p, r + 17 + sin(time * 8) * 4, 0, TAU, 48, Color(1.0, 0.85, 0.3, 0.6), 4, true)

func _panel(f: Fighter, r: Rect2, mine: bool) -> void:
	_rrect(r, Color(0.1, 0.06, 0.24, 0.85), 22)
	var c := Elements.color(f.pet.element)
	var badge := Vector2(r.end.x - 48, r.position.y + 49) if mine else Vector2(r.position.x + 48, r.position.y + 49)
	canvas.draw_circle(badge, 36, c)
	canvas.draw_circle(badge, 27, c.darkened(0.45))
	_text(badge + Vector2(0, 8), Elements.title(f.pet.element), 20, Color.WHITE, 90)
	var x := r.position.x + (14 if mine else 96)
	var bw := r.size.x - 110
	_text(Vector2(x + bw / 2, r.position.y + 32), f.pet.display_name + " · سطح " + Fa.num(f.level), 24, Color.WHITE, bw)
	_rrect(Rect2(x, r.position.y + 42, bw, 24), Color(0, 0, 0, 0.55), 8)
	var ratio := clampf(f.hp / f.max_hp, 0.0, 1.0)
	if ratio > 0.0:
		_rrect(Rect2(x + bw * (1.0 - ratio), r.position.y + 42, bw * ratio, 24), Color(0.3, 0.85, 0.4) if mine else Color(0.92, 0.3, 0.35), 8)
	_text(Vector2(x + bw / 2, r.position.y + 62), Fa.num(int(ceil(f.hp))), 20, Color.WHITE, bw)
	var e := clampf(f.energy / 100.0, 0.0, 1.0)
	_rrect(Rect2(x, r.position.y + 74, bw, 10), Color(0, 0, 0, 0.55), 5)
	if e > 0.02:
		_rrect(Rect2(x + bw * (1.0 - e), r.position.y + 74, bw * e, 10), Color(0.35, 0.7, 1.0), 5)

func _icon(slot: int, c: Vector2, s: float, col: Color) -> void:
	match slot:
		0: # claw slashes
			for i in 3:
				var o := Vector2((i - 1) * s * 0.65, 0)
				canvas.draw_line(c + o + Vector2(s * 0.45, -s), c + o + Vector2(-s * 0.45, s), col, 6, true)
		1: # star
			var pts := PackedVector2Array()
			for i in 10:
				var a := -PI / 2 + i * PI / 5
				pts.append(c + Vector2(cos(a), sin(a)) * s * (1.15 if i % 2 == 0 else 0.5))
			canvas.draw_colored_polygon(pts, col)
		2: # shield
			canvas.draw_colored_polygon(PackedVector2Array([c + Vector2(-s, -s * 0.8), c + Vector2(0, -s * 1.15), c + Vector2(s, -s * 0.8), c + Vector2(s * 0.8, s * 0.45), c + Vector2(0, s * 1.15), c + Vector2(-s * 0.8, s * 0.45)]), col)
		3, 5: # chevrons
			for i in 2:
				var o := Vector2(i * s * 0.75 - s * 0.45, 0)
				var d := 1.0 if slot == 3 else -1.0
				canvas.draw_polyline(PackedVector2Array([c + o + Vector2(-s * 0.4 * d, -s * 0.8), c + o + Vector2(s * 0.4 * d, 0), c + o + Vector2(-s * 0.4 * d, s * 0.8)]), col, 7, true)
		4: # burst
			for i in 8:
				var a := i * TAU / 8 + time
				canvas.draw_line(c + Vector2.from_angle(a) * s * 0.45, c + Vector2.from_angle(a) * s * (1.25 if i % 2 == 0 else 0.9), col, 6, true)
			canvas.draw_circle(c, s * 0.35, col)

func _overlay(title: String, lines: Array, actions: Array) -> void:
	if overlay:
		overlay.queue_free()
	overlay = ColorRect.new()
	overlay.color = Color(0.03, 0.01, 0.1, 0.75)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)
	var panel := UI.panel()
	center.add_child(panel)
	var v := UI.vbox(10)
	v.custom_minimum_size.x = 900
	panel.add_child(v)
	v.add_child(UI.label(title, 44, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	for l in lines:
		v.add_child(UI.paragraph(l, 22))
	var h := UI.hbox(20)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(h)
	for a in actions:
		h.add_child(UI.button(a[0], a[1], a[2]))

func show_pause() -> void:
	stick_value = Vector2.ZERO
	stick_finger = -1
	_basic_held = false
	for b in buttons:
		b.finger = -1
	var me: Fighter = screen.sim.get_fighter(screen.local_id)
	var lines := []
	if me:
		for i in 5:
			var a := me.ability(i)
			lines.append("%s — %s: %s" % [SLOT_NAMES[i], a.name, a.desc])
	screen.toggle_pause()
	_overlay("توقف بازی", lines, [
		["ادامه", func():
			overlay.queue_free()
			overlay = null
			screen.toggle_pause(), UI.GREEN],
		["خروج از مبارزه", func(): screen.quit_match(), UI.PINK],
	])

func disconnected(reason: String) -> void:
	_overlay("قطع اتصال", [reason if reason != "" else "ارتباط با حریف قطع شد."], [["بازگشت", func(): Game.goto("multiplayer"), UI.VIOLET]])
