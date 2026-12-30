class_name Boss
extends RefCounted
## نگهبانِ هر دنیا: ۹ جان در سه مرحله؛ سه الگوی حمله‌ی مخصوص دنیا؛ پنجره‌ی آسیب‌پذیری.

const PATTERNS := [
	["volley", "dive", "rain"], ["beam", "volley", "shock"], ["rain", "dive", "beam"], ["shock", "rain", "volley"],
	["summon", "dive", "shock"], ["volley", "summon", "beam"], ["dive", "shock", "beam"], ["rain", "volley", "summon"],
	["beam", "shock", "volley"], ["volley", "rain", "dive"],
]
const MAX_HP := 9

var world := 0
var pos := Vector2.ZERO
var prev := Vector2.ZERO
var home := Vector2.ZERO
var ground := 0.0
var hp := MAX_HP
var state := "sleep"
var timer := 0.0
var t := 0.0
var attack_i := 0
var shots := 0
var hits_this_window := 0
var flash := 0.0
var warn: Array = [] # ستون‌های هشدار: [x, زمان باقی‌مانده]
var shocks: Array = [] # [x, جهت]
var foes: Foes
var defeated := false

func _init(data: Dictionary, p_foes: Foes, p_ground: float) -> void:
	world = data.world
	home = data.pos + Vector2(0, -60)
	pos = home
	prev = home
	ground = p_ground
	foes = p_foes

func phase() -> int:
	return clampi(3 - int(ceil(hp / 3.0)) + 1, 1, 3)

func vulnerable() -> bool:
	return state == "open"

func _go(s: String, time: float) -> void:
	state = s
	timer = time
	shots = 0

func step(dt: float, target: Vector2) -> void:
	prev = pos
	if defeated:
		return
	t += dt
	timer -= dt
	flash = maxf(0.0, flash - dt)
	var speed := 1.0 + (phase() - 1) * 0.28
	for w in warn:
		w[1] -= dt
	warn = warn.filter(func(w: Array) -> bool: return w[1] > -0.35)
	for s in shocks:
		s[0] += s[1] * 300.0 * speed * dt
	shocks = shocks.filter(func(s: Array) -> bool: return absf(s[0] - home.x) < 680.0)
	match state:
		"sleep":
			if absf(target.x - home.x) < 520.0:
				_go("idle", 1.6)
				Audio.play("boss_roar")
		"idle":
			var goal := home + Vector2(sin(t * 0.8) * 250.0, sin(t * 1.9) * 26.0)
			pos = pos.move_toward(goal, 260.0 * dt)
			if timer <= 0.0:
				var list: Array = PATTERNS[world]
				if attack_i >= phase() + 1:
					attack_i = 0
					hits_this_window = 0
					_go("open", 4.0)
				else:
					_go(list[(attack_i + int(t)) % 3], 2.2 / speed + 0.5)
					attack_i += 1
		"volley":
			if timer < 1.8 and shots < 2 + phase() and fmod(t, 0.3 / speed) < dt:
				shots += 1
				var base := (target - pos).angle()
				for k in range(-1, 2):
					foes.shoot(pos, Vector2.from_angle(base + k * 0.28) * 250.0 * speed)
				Audio.play("shoot", 0.8)
			if timer <= 0.0:
				_go("idle", 1.0 / speed)
		"rain":
			if shots < 6 + phase() * 2 and fmod(t, 0.2) < dt:
				var x := home.x + randf_range(-520.0, 520.0) if shots % 3 != 0 else target.x
				foes.shoot(Vector2(x, home.y - 260.0), Vector2(0, 90.0 * speed), 320.0)
				shots += 1
			if timer <= 0.0:
				_go("idle", 1.2 / speed)
		"beam":
			if shots == 0:
				shots = 1
				warn.append([target.x, 0.95 / speed])
				for k in phase():
					warn.append([home.x + randf_range(-480.0, 480.0), 1.15 / speed])
				Audio.play("time", 1.6, -6)
			if timer <= 0.0:
				_go("idle", 0.8 / speed)
		"shock":
			var goal := Vector2(home.x, ground - 70.0)
			pos = pos.move_toward(goal, 520.0 * speed * dt)
			if shots == 0 and pos.distance_to(goal) < 4.0:
				shots = 1
				timer = 1.1
				shocks.append([pos.x, 1.0])
				shocks.append([pos.x, -1.0])
				Audio.play("boom")
			if timer <= 0.0:
				_go("idle", 1.0 / speed)
		"dive":
			if shots == 0:
				pos = pos.move_toward(Vector2(target.x, home.y - 40.0), 420.0 * speed * dt)
				if timer < 1.6:
					shots = 1
					warn.append([pos.x, 0.45])
					timer = 1.6
			elif timer < 1.15:
				pos.y = move_toward(pos.y, ground - 60.0, 900.0 * speed * dt)
				if shots == 1 and pos.y >= ground - 61.0:
					shots = 2
					Audio.play("boom", 1.3)
			if timer <= 0.0:
				_go("idle", 1.0 / speed)
		"summon":
			if shots == 0:
				shots = 1
				for k in phase() + 1:
					foes.summon("wisp", pos + Vector2((k - 1) * 90.0, 60.0))
				Audio.play("boss_roar", 1.5, -6)
			if timer <= 0.0:
				_go("idle", 2.0 / speed)
		"open":
			pos = pos.move_toward(Vector2(pos.x, ground - 72.0), 340.0 * dt)
			if timer <= 0.0:
				_go("idle", 1.0)
		"stagger":
			pos = pos.move_toward(home, 380.0 * dt)
			if timer <= 0.0:
				_go("idle", 0.8)

## یک ضربه‌ی بازیکن؛ فقط در حالت آسیب‌پذیر. true یعنی ثبت شد.
func hit() -> bool:
	if state != "open" or flash > 0.0 or defeated:
		return false
	hp -= 1
	flash = 0.45
	hits_this_window += 1
	if hp <= 0:
		defeated = true
		warn.clear()
		shocks.clear()
		for f in foes.list:
			f.alive = false
		for b in foes.bullets:
			b.on = false
	elif hits_this_window >= 3 or hp % 3 == 0:
		_go("stagger", 1.3)
		Audio.play("boss_roar", 1.2)
	return true

## آیا این جعبه با حمله‌ای از باس برخورد دارد؟
func hurts(box: Rect2) -> bool:
	if defeated or state == "sleep":
		return false
	if state != "open" and state != "stagger":
		var c := pos.clamp(box.position, box.end)
		if c.distance_to(pos) < 52.0:
			return true
	for w in warn:
		if state == "beam" and w[1] <= 0.0 and absf(box.get_center().x - w[0]) < 26.0:
			return true
	for s in shocks:
		if box.intersects(Rect2(s[0] - 16.0, ground - 30.0, 32.0, 30.0)):
			return true
	return false
