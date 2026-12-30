class_name Foes
extends RefCounted
## دشمنان و گلوله‌ها به‌صورت «داده» (بدون Node): استخر ثابت، پردازش فقط نزدیک بازیکن.

const ACTIVE_RANGE := 1000.0
const BULLETS := 64

class Foe:
	var kind := ""
	var pos := Vector2.ZERO
	var prev := Vector2.ZERO
	var home := Vector2.ZERO
	var vel := Vector2.ZERO
	var dir := -1
	var timer := 0.0
	var state := 0
	var alive := true
	var alert := false

class Bullet:
	var on := false
	var pos := Vector2.ZERO
	var vel := Vector2.ZERO
	var life := 0.0
	var grav := 0.0

var level: LevelData
var motor: Motor
var list: Array[Foe] = []
var bullets: Array[Bullet] = []

func _init(p_level: LevelData, p_motor: Motor) -> void:
	level = p_level
	motor = p_motor
	for i in BULLETS:
		bullets.append(Bullet.new())
	for e: Dictionary in level.enemies:
		list.append(_make(e.kind, e.pos))

func _make(kind: String, at: Vector2) -> Foe:
	var f := Foe.new()
	f.kind = kind
	f.pos = at
	f.prev = at
	f.home = at
	f.timer = randf_range(0.3, 1.5)
	return f

## احضار توسط باس؛ از خانه‌های خالی استخر استفاده می‌شود.
func summon(kind: String, at: Vector2) -> void:
	for f in list:
		if not f.alive:
			f.kind = kind; f.pos = at; f.prev = at; f.home = at; f.alive = true; f.state = 0; f.vel = Vector2.ZERO
			return
	if list.size() < 24:
		list.append(_make(kind, at))

func shoot(from: Vector2, vel: Vector2, grav := 0.0, life := 4.0) -> void:
	for b in bullets:
		if not b.on:
			b.on = true; b.pos = from; b.vel = vel; b.grav = grav; b.life = life
			return

func _solid_at(p: Vector2, s: MotorState) -> bool:
	return motor.solid(floori(p.x / LevelData.T), floori(p.y / LevelData.T), s)

func _ground_ahead(f: Foe, s: MotorState) -> bool:
	var x := f.pos.x + f.dir * 22.0
	var below := level.tile(floori(x / 48.0), floori((f.pos.y + 4.0) / 48.0))
	return (_solid_at(Vector2(x, f.pos.y + 4.0), s) or below == LevelData.ONEWAY) and not _solid_at(Vector2(x, f.pos.y - 20.0), s)

func step(dt: float, s: MotorState) -> void:
	var target := Vector2(s.x, s.y - 30.0)
	for f in list:
		if not f.alive or absf(f.pos.x - s.x) > ACTIVE_RANGE:
			f.prev = f.pos
			continue
		f.prev = f.pos
		f.timer -= dt
		var to := target - (f.pos + Vector2(0, -26))
		var see := to.length() < 340.0 and not s.dead
		f.alert = see
		match f.kind:
			"crawler", "guardian":
				var sp := 55.0 if f.kind == "guardian" else 75.0
				if see and absf(to.y) < 70.0:
					if absf(to.x) > 20.0 and (f.kind == "crawler" or f.timer <= 0.0):
						f.dir = signi(int(to.x))
						f.timer = 0.9 # نگهبان کند می‌چرخد تا بتوان از پشت ضربه زد
					sp *= 1.7
				if _ground_ahead(f, s):
					f.pos.x += f.dir * sp * dt
				elif not see:
					f.dir = -f.dir
				if absf(f.pos.x - f.home.x) > 140.0 and not see:
					f.dir = signi(int(f.home.x - f.pos.x))
			"wisp":
				var goal := target if see else f.home + Vector2(sin(f.timer * 1.3) * 60.0, cos(f.timer * 2.1) * 20.0)
				f.pos = f.pos.move_toward(goal + Vector2(0, 24), (105.0 if see else 45.0) * dt)
				f.dir = signi(int(to.x)) if to.x != 0.0 else f.dir
			"bat":
				f.dir = signi(int(to.x)) if absf(to.x) > 4.0 else f.dir
				if f.state == 0:
					f.pos = f.pos.move_toward(f.home + Vector2(0, sin(f.timer * 3.0) * 10.0), 140.0 * dt)
					if see and f.timer <= 0.0:
						f.state = 1
						f.vel = to.normalized() * 330.0
						f.timer = 0.85
						Audio.play("shoot", 1.7, -12)
				else:
					f.pos += f.vel * dt
					f.vel.y -= 260.0 * dt
					if f.timer <= 0.0:
						f.state = 0
						f.timer = 1.6
			"hopper":
				if f.state == 0:
					if f.timer <= 0.0:
						f.dir = signi(int(to.x)) if see and absf(to.x) > 10.0 else -f.dir
						f.vel = Vector2(f.dir * (150.0 if see else 70.0), -520.0)
						f.state = 1
				else:
					f.vel.y += 1500.0 * dt
					var nx := f.pos.x + f.vel.x * dt
					if not _solid_at(Vector2(nx + signf(f.vel.x) * 18.0, f.pos.y - 16.0), s):
						f.pos.x = nx
					f.pos.y += f.vel.y * dt
					if f.vel.y > 0.0 and (_solid_at(f.pos, s) or level.tile(floori(f.pos.x / 48.0), floori(f.pos.y / 48.0)) == LevelData.ONEWAY):
						f.pos.y = floorf(f.pos.y / 48.0) * 48.0
						f.state = 0
						f.timer = 0.55 if see else 1.4
					if f.pos.y > level.height * 48.0:
						f.alive = false
			"totem":
				f.dir = signi(int(to.x)) if to.x != 0.0 else f.dir
				if f.timer <= 0.0 and to.length() < 540.0:
					f.timer = 2.3
					var from := f.pos + Vector2(f.dir * 14.0, -46.0)
					shoot(from, (target - from).normalized() * 250.0)
					Audio.play("shoot", 1.0, -8)
	for b in bullets:
		if not b.on:
			continue
		b.vel.y += b.grav * dt
		b.pos += b.vel * dt
		b.life -= dt
		if b.life <= 0.0 or _solid_at(b.pos, s) or b.pos.y > level.height * 48.0:
			b.on = false

func center(f: Foe) -> Vector2:
	return f.pos + Vector2(0, -28)
