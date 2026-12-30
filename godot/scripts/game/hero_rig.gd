class_name HeroRig
extends Node2D
## انیمیشن اسکلتی رویه‌ای (cut-out) هماهنگ با سرعت و وضعیت بدن + شال با فیزیک Verlet.

var motor_state: MotorState
var run_phase := 0.0
var squash := 0.0
var slash_t := 0.0
var blink := 0.0
var shield_on := false
var scarf := PackedVector2Array()
var _scarf_prev := PackedVector2Array()
var scarf_color := Color("e0515f")
var _t := 0.0
var _base := Transform2D.IDENTITY

const SEG := 7.0

func reset_scarf(at: Vector2) -> void:
	scarf.resize(9)
	_scarf_prev.resize(9)
	for i in 9:
		scarf[i] = at + Vector2(-i * SEG, -46)
		_scarf_prev[i] = scarf[i]

func animate(delta: float, s: MotorState) -> void:
	motor_state = s
	_t += delta
	if s.on_ground:
		run_phase += absf(s.vx) * delta / 26.0
	squash = move_toward(squash, 0.0, delta * 1.6)
	slash_t = maxf(0.0, slash_t - delta)
	blink = maxf(0.0, blink - delta)
	var anchor := position + Vector2(-3.0 * s.facing, -46.0 if not s.crouched else -20.0)
	scarf[0] = anchor
	var wind := Vector2(-s.facing * 260.0 - s.vx * 1.2, 240.0 - s.vy * 0.5)
	var h := minf(delta, 1.0 / 40.0)
	for i in range(1, scarf.size()):
		var cur := scarf[i]
		var next := cur + (cur - _scarf_prev[i]) * 0.86 + wind * h * h + Vector2(0, sin(_t * 14.0 - i * 0.9) * 0.45)
		_scarf_prev[i] = cur
		scarf[i] = next
	for it in 2:
		for i in range(1, scarf.size()):
			var d := scarf[i] - scarf[i - 1]
			scarf[i] = scarf[i - 1] + d.normalized() * SEG
	queue_redraw()

func _part(name: String, pivot: Vector2, angle: float, size: Vector2, top: float, mod := Color.WHITE) -> void:
	draw_set_transform_matrix(_base * Transform2D(angle, pivot))
	draw_texture_rect_region(App.atlas, Rect2(-size.x * 0.5, -top, size.x, size.y), App.region(name), mod)

func _leg(hip: Vector2, thigh: float, knee: float, mod: Color) -> void:
	_part("h_thigh", hip, thigh, Vector2(15, 25), 5.0, mod)
	var k := hip + Vector2(0, 15).rotated(thigh)
	_part("h_shin", k, thigh + knee, Vector2(20, 26), 4.0, mod)

func _arm(sh: Vector2, upper: float, elbow: float, mod: Color, blade := false) -> void:
	_part("h_uarm", sh, upper, Vector2(12, 23), 4.0, mod)
	var e := sh + Vector2(0, 14).rotated(upper)
	_part("h_farm", e, upper + elbow, Vector2(12, 23), 4.0, mod)
	if blade:
		var hand := e + Vector2(0, 14).rotated(upper + elbow)
		_part("h_blade", hand, upper + elbow - 0.5, Vector2(12, 46), 6.0)

func _draw() -> void:
	var s := motor_state
	if s == null:
		return
	# شال (مختصات جهان → محلی)
	for i in range(scarf.size() - 1):
		var w := 8.0 * (1.0 - float(i) / scarf.size()) + 1.5
		draw_line(scarf[i] - position, scarf[i + 1] - position, scarf_color.darkened(i * 0.035), w, true)
	if blink > 0.0 and fmod(_t * 14.0, 2.0) < 1.0:
		return
	var f := float(s.facing)
	var sq := Vector2(1.0 + squash * 0.5, 1.0 - squash * 0.5)
	var hip := Vector2(0, -28)
	var lean := 0.04
	var t1 := 0.1; var k1 := 0.08; var t2 := -0.14; var k2 := 0.14
	var a1 := 0.22; var e1 := -0.35; var a2 := -0.2; var e2 := -0.3
	var speed := clampf(absf(s.vx) / 330.0, 0.0, 1.3)
	var blade := slash_t > 0.0
	if s.crouched:
		hip = Vector2(-4, -13)
		lean = 1.3
		t1 = -1.45; k1 = 0.1; t2 = -0.6; k2 = 1.6; a1 = 0.9; e1 = -0.3; a2 = 1.5; e2 = -0.2
	elif s.dash_t > 0.0:
		lean = 0.95
		t1 = 0.95; k1 = 0.5; t2 = 1.35; k2 = 0.2; a1 = 1.3; e1 = 0.1; a2 = 1.5; e2 = 0.1
		hip = Vector2(0, -26)
	elif s.climbing:
		var c := sin(s.y * 0.085)
		t1 = -0.7 - c * 0.5; k1 = 1.2; t2 = -0.7 + c * 0.5; k2 = 1.2; a1 = -2.7 + c * 0.4; e1 = -0.3; a2 = -2.7 - c * 0.4; e2 = -0.3
		lean = 0.08
	elif not s.on_ground and s.wall != 0:
		lean = -0.18
		t1 = -0.9; k1 = 1.3; t2 = -0.2; k2 = 0.7; a1 = -2.3; e1 = -0.4; a2 = 0.8; e2 = -0.5
	elif not s.on_ground:
		var up := clampf(-s.vy / 700.0, -1.0, 1.0)
		var u := (up + 1.0) * 0.5
		lean = 0.16
		t1 = lerpf(-0.5, -1.25, u); k1 = lerpf(0.55, 1.7, u); t2 = lerpf(0.35, 0.3, u); k2 = lerpf(0.5, 0.9, u)
		a1 = lerpf(-2.2, 0.9, u); e1 = -0.5; a2 = lerpf(2.0, -1.4, u); e2 = -0.5
	elif speed > 0.08:
		var p := run_phase
		t1 = sin(p) * 0.95 * speed - 0.12
		t2 = sin(p + PI) * 0.95 * speed - 0.12
		k1 = (0.25 + maxf(0.0, -cos(p)) * 1.5) * speed
		k2 = (0.25 + maxf(0.0, -cos(p + PI)) * 1.5) * speed
		a1 = -sin(p) * 0.9 * speed + 0.3; a2 = sin(p) * 0.9 * speed + 0.3; e1 = -1.1; e2 = -1.1
		lean = 0.24 * speed
		hip.y += absf(cos(p)) * 2.5 - 1.5
	else:
		var br := sin(_t * 2.6)
		hip.y += br * 0.7
		a1 += br * 0.04; a2 -= br * 0.04
	if slash_t > 0.0:
		var k := 1.0 - slash_t / 0.22
		a1 = lerpf(-3.1, 0.3, ease(k, 0.4))
		e1 = -0.2
	_base = Transform2D(0.0, Vector2(f * sq.x, sq.y), 0.0, Vector2.ZERO)
	var far := Color(0.62, 0.62, 0.78)
	var sh := hip + Vector2(1, -20).rotated(lean)
	_arm(sh, a2, e2, far)
	_leg(hip + Vector2(-2, 0), t2, k2, far)
	_leg(hip + Vector2(2, 0), t1, k1, Color.WHITE)
	_part("h_torso", hip, lean, Vector2(26, 33), 28.0)
	var head := hip + Vector2(0, -34).rotated(lean)
	_part("h_head", head, lean * 0.35, Vector2(30, 30), 17.0)
	_arm(sh + Vector2(2, 1), a1, e1, Color.WHITE, blade)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	if slash_t > 0.04:
		var k := slash_t / 0.22
		draw_set_transform_matrix(Transform2D((1.0 - k) * 2.2 - 1.1, Vector2(f, 1), 0.0, Vector2(f * 26, -32)))
		draw_texture_rect_region(App.atlas, Rect2(-42, -42, 84, 84), App.region("slash"), Color(1, 1, 1, k))
		draw_set_transform_matrix(Transform2D.IDENTITY)
	if shield_on:
		var r := 46.0 + sin(_t * 6.0) * 2.0
		draw_texture_rect_region(App.atlas, Rect2(Vector2(-r, -32 - r), Vector2(r, r) * 2), App.region("glow"), Color(0.45, 0.85, 1.0, 0.5))
		draw_arc(Vector2(0, -32), r * 0.82, 0, TAU, 40, Color(0.7, 0.95, 1.0, 0.8), 2.5, true)
