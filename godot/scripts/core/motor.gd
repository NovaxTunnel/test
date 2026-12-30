class_name Motor
extends RefCounted
## فیزیک پلتفرمر با گام ثابت (۶۰Hz) و برخورد دقیق محوربه‌محور روی شبکه.
## همین کلاس هم بازی را اجرا می‌کند و هم اثبات‌کننده‌ی قابل‌بازی‌بودن مراحل را.

const T := LevelData.T
const STEP := 1.0 / 60.0
const LEFT := 1
const RIGHT := 2
const UP := 4
const DOWN := 8
const JUMP := 16
const JUMP_PRESS := 32
const DASH_PRESS := 64

const EV_JUMP := 1
const EV_DOUBLE := 2
const EV_LAND := 4
const EV_DASH := 8
const EV_WALLJUMP := 16
const EV_SLIDE := 32
const EV_BOUNCE := 64
const EV_KEY := 128
const EV_LEVER := 256
const EV_CRUMBLE := 512

var cfg: PhysicsConfig
var level: LevelData
var max_air_jumps := 1
var dash_cooldown_scale := 1.0
## سرعت گذر زمان دنیا (توانایی «پرده‌ی زمان» آن را کم می‌کند).
var world_time_scale := 1.0

func _init(p_level: LevelData, p_cfg: PhysicsConfig = null) -> void:
	level = p_level
	cfg = p_cfg if p_cfg else PhysicsConfig.new()

func spawn(pos: Vector2) -> MotorState:
	var s := MotorState.new()
	s.x = pos.x
	s.y = pos.y
	s.on_ground = true
	s.air_jumps = max_air_jumps
	return s

func height_of(s: MotorState) -> float:
	return cfg.slide_height if s.crouched else cfg.stand_height

func solid(tx: int, ty: int, s: MotorState) -> bool:
	var c := level.tile(tx, ty)
	match c:
		LevelData.SOLID, LevelData.ICE, LevelData.BOUNCE:
			return true
		LevelData.EMPTY:
			return false
		LevelData.CRUMBLE:
			var k := ty * level.width + tx
			if not s.crumbles.has(k):
				return true
			var dt: float = s.t - s.crumbles[k]
			return dt < LevelData.CRUMBLE_DELAY or dt > LevelData.CRUMBLE_RESPAWN
		LevelData.PHASE_A, LevelData.PHASE_B:
			return LevelData.phase_solid(c, s.t)
		LevelData.DOOR:
			return (s.keys & (1 << level.link_ids.get(ty * level.width + tx, 0))) == 0
		LevelData.GATE:
			return (s.levers & (1 << level.link_ids.get(ty * level.width + tx, 0))) == 0
	return false

func box_free(cx: float, feet: float, h: float, s: MotorState) -> bool:
	var hw := cfg.body_width * 0.5
	for ty in range(floori((feet - h + 0.01) / T), floori((feet - 0.01) / T) + 1):
		for tx in range(floori((cx - hw + 0.01) / T), floori((cx + hw - 0.01) / T) + 1):
			if solid(tx, ty, s):
				return false
	return true

func step(s: MotorState, input: int) -> void:
	s.events = 0
	if s.dead:
		return
	var dt := STEP
	var dir := int(input & RIGHT != 0) - int(input & LEFT != 0)
	if s.lock_t > 0.0:
		s.lock_t -= dt
		dir = signi(int(s.vx))
	elif dir != 0:
		s.facing = dir
	s.dash_cd = maxf(0.0, s.dash_cd - dt)
	s.buffer = maxf(0.0, s.buffer - dt)
	s.coyote = cfg.coyote_time if s.on_ground else maxf(0.0, s.coyote - dt)
	if input & JUMP_PRESS:
		s.buffer = cfg.jump_buffer

	_ride(s, dt)
	var next_t := s.t + dt * world_time_scale

	var on_ice := s.on_ground and level.tile(floori(s.x / T), floori((s.y + 1.0) / T)) == LevelData.ICE
	var in_vine := _touching(s, LevelData.VINE)

	# --- جهش سریع ---
	if input & DASH_PRESS and s.dash_cd <= 0.0 and s.dash_t <= 0.0 and (s.on_ground or not s.air_dash):
		s.dash_t = cfg.dash_time
		s.dash_cd = cfg.dash_cooldown * dash_cooldown_scale
		if not s.on_ground:
			s.air_dash = true
		if s.wall != 0 and not s.on_ground:
			s.facing = -s.wall
		s.climbing = false
		s.events |= EV_DASH

	# --- بالا رفتن ---
	if in_vine and input & (UP | JUMP) and s.vy > -250.0 and s.dash_t <= 0.0:
		s.climbing = true
	if s.climbing and not in_vine:
		s.climbing = false
		if input & (UP | JUMP):
			s.vy = -560.0 # جهش بالای پیچک
			s.air_jumps = max_air_jumps

	# --- سُر خوردن ---
	if input & DOWN and s.on_ground and s.slide_t <= 0.0 and not s.crouched and not s.climbing:
		s.slide_t = cfg.slide_time
		s.crouched = true
		s.events |= EV_SLIDE
		if dir == 0:
			dir = s.facing
	if s.slide_t > 0.0:
		s.slide_t -= dt
	if s.crouched and s.slide_t <= 0.0 and not (input & DOWN) and box_free(s.x, s.y, cfg.stand_height, s):
		s.crouched = false

	# --- سرعت افقی ---
	if s.dash_t > 0.0:
		s.dash_t -= dt
		s.vx = s.facing * cfg.dash_speed
		s.vy = 0.0
		if s.dash_t <= 0.0:
			s.vx = s.facing * cfg.run_speed
	elif s.slide_t > 0.0:
		s.vx = s.facing * cfg.slide_speed
	else:
		var target := dir * (cfg.crawl_speed if s.crouched else cfg.run_speed)
		var rate: float
		if s.on_ground:
			rate = cfg.ground_accel if dir != 0 else cfg.ground_decel
			if dir != 0 and s.vx * dir < 0.0:
				rate *= cfg.turn_multiplier
			if on_ice:
				rate *= cfg.ice_grip
		else:
			rate = cfg.air_accel if dir != 0 else cfg.air_decel
		s.vx = move_toward(s.vx, target, rate * dt)

	# --- پرش ---
	if s.buffer > 0.0 and s.dash_t <= 0.0:
		var can_stand := not s.crouched or box_free(s.x, s.y, cfg.stand_height, s)
		if can_stand:
			if (s.coyote > 0.0 or s.climbing) and not (s.climbing and dir == 0):
				_jump(s, cfg.jump_velocity, EV_JUMP)
			elif not s.on_ground and s.wall != 0 and not s.climbing:
				_jump(s, cfg.wall_jump_y, EV_WALLJUMP)
				s.vx = -s.wall * cfg.wall_jump_x
				s.facing = -s.wall
				s.lock_t = cfg.wall_jump_lock
				s.air_jumps = max_air_jumps
				s.air_dash = false
			elif not s.climbing and s.air_jumps > 0:
				_jump(s, cfg.double_jump_velocity, EV_DOUBLE)
				s.air_jumps -= 1
	if s.jumping and not (input & JUMP) and s.vy < -cfg.jump_release_velocity:
		s.vy = -cfg.jump_release_velocity
		s.jumping = false

	# --- گرانش ---
	if s.dash_t <= 0.0:
		if s.climbing:
			if input & DOWN:
				s.vy = cfg.climb_speed
			elif input & (UP | JUMP):
				s.vy = -cfg.climb_speed
			else:
				s.vy = 0.0
			s.air_jumps = max_air_jumps
			s.air_dash = false
		else:
			var g := cfg.gravity * (cfg.fall_gravity_multiplier if s.vy > 0.0 else 1.0)
			s.vy = minf(s.vy + g * dt, cfg.max_fall_speed)
			if _touching(s, LevelData.WIND):
				s.vy = maxf(s.vy - cfg.wind_accel * dt, -cfg.wind_max_rise)
				s.air_dash = false
			if s.wall != 0 and s.vy > cfg.wall_slide_speed and dir == s.wall:
				s.vy = cfg.wall_slide_speed

	s.t = next_t
	_move_x(s, s.vx * dt)
	_move_y(s, s.vy * dt)

	# دیوار
	s.wall = 0
	if not s.on_ground:
		var hw := cfg.body_width * 0.5 + 2.0
		if dir != 0 and not box_free(s.x + dir * 2.0, s.y - 10.0, height_of(s) - 24.0, s):
			s.wall = dir
		elif input & JUMP_PRESS or s.buffer > 0.0:
			for d: int in [-1, 1]:
				if solid(floori((s.x + d * (hw + 3.0)) / T), floori((s.y - 30.0) / T), s):
					s.wall = d
	_interact(s)

func _jump(s: MotorState, v: float, ev: int) -> void:
	s.vy = -v
	s.buffer = 0.0
	s.coyote = 0.0
	s.on_ground = false
	s.jumping = true
	s.climbing = false
	s.slide_t = 0.0
	s.crouched = false
	s.ride = -1
	s.events |= ev

func _ride(s: MotorState, dt: float) -> void:
	if s.ride < 0:
		return
	var m: Dictionary = level.movers[s.ride]
	var a := level.mover_pos(m, s.t)
	var b := level.mover_pos(m, s.t + dt * world_time_scale)
	_move_x(s, b.x - a.x)
	var ny := s.y + (b.y - a.y)
	if box_free(s.x, ny, height_of(s), s):
		s.y = ny
	else:
		s.ride = -1

func _move_x(s: MotorState, dx: float) -> void:
	if dx == 0.0:
		return
	var hw := cfg.body_width * 0.5
	var h := height_of(s)
	var nx := s.x + dx
	var edge := nx + (hw if dx > 0.0 else -hw)
	var tx := floori(edge / T)
	var top := floori((s.y - h + 0.01) / T)
	var bot := floori((s.y - 0.01) / T)
	for ty in range(top, bot + 1):
		if solid(tx, ty, s):
			# کمک لبه: اگر فقط پاها به لبه گیر کرده، بالا بکش.
			var ledge := ty * T
			if ty == bot and s.y - ledge <= cfg.ledge_assist and s.vy >= -120.0 and box_free(nx, ledge, h, s):
				s.y = ledge
				s.x = nx
				s.vy = minf(s.vy, 0.0)
				return
			s.x = (tx * T - hw) if dx > 0.0 else ((tx + 1) * T + hw)
			s.vx = 0.0
			s.dash_t = minf(s.dash_t, 0.0)
			return
	s.x = nx

func _move_y(s: MotorState, dy: float) -> void:
	var was_ground := s.on_ground
	var fall_speed := s.vy
	s.on_ground = false
	var hw := cfg.body_width * 0.5
	var h := height_of(s)
	var ny := s.y + dy
	var lx := floori((s.x - hw + 0.01) / T)
	var rx := floori((s.x + hw - 0.01) / T)
	if dy < 0.0:
		var ty := floori((ny - h) / T)
		var hit_l := solid(lx, ty, s)
		var hit_r := solid(rx, ty, s)
		if hit_l or hit_r:
			# اصلاح گوشه: برخورد جزئی سر را دور بزن.
			if hit_l != hit_r:
				var shift := ((lx + 1) * T - (s.x - hw)) if hit_l else (rx * T - (s.x + hw))
				if absf(shift) <= cfg.corner_correction and box_free(s.x + shift, ny, h, s):
					s.x += shift
					s.y = ny
					return
			s.y = (ty + 1) * T + h
			s.vy = 0.0
			s.jumping = false
		else:
			s.y = ny
		s.ride = -1
		return
	# در حال فرود
	var first := floori((s.y - 0.01) / T) + 1
	var last := floori(ny / T)
	for ty in range(first, last + 1):
		var landed := -1
		for tx in [lx, rx]:
			if solid(tx, ty, s) or level.tile(tx, ty) == LevelData.ONEWAY:
				landed = tx
				break
		if landed >= 0:
			_land(s, ty * T, was_ground, fall_speed)
			s.ride = -1
			for tx in [lx, rx]:
				var c := level.tile(tx, ty)
				if c == LevelData.CRUMBLE:
					var k: int = ty * level.width + tx
					if not s.crumbles.has(k) or s.t - s.crumbles[k] > LevelData.CRUMBLE_RESPAWN:
						s.crumbles[k] = s.t
						s.events |= EV_CRUMBLE
				elif c == LevelData.BOUNCE:
					s.vy = -cfg.bounce_velocity
					s.on_ground = false
					s.jumping = false
					s.air_jumps = max_air_jumps
					s.air_dash = false
					s.events |= EV_BOUNCE
			return
	for i in level.movers.size():
		var m: Dictionary = level.movers[i]
		var p := level.mover_pos(m, s.t)
		if s.x + hw > p.x and s.x - hw < p.x + m.w:
			var prev := level.mover_pos(m, s.t - STEP * world_time_scale)
			if s.y <= prev.y + 6.0 + maxf(0.0, p.y - prev.y) and ny >= p.y - 1.0:
				_land(s, p.y, was_ground, fall_speed)
				s.ride = i
				return
	s.ride = -1
	s.y = ny

func _land(s: MotorState, top: float, was_ground: bool, fall_speed: float) -> void:
	s.y = top
	if not was_ground and fall_speed > 260.0:
		s.events |= EV_LAND
	s.vy = 0.0
	s.on_ground = true
	s.jumping = false
	s.air_jumps = max_air_jumps
	s.air_dash = false
	s.climbing = false

func _touching(s: MotorState, code: int) -> bool:
	var tx := floori(s.x / T)
	return level.tile(tx, floori((s.y - 4.0) / T)) == code or level.tile(tx, floori((s.y - 40.0) / T)) == code

func _interact(s: MotorState) -> void:
	var c := Vector2(s.x, s.y - 30.0)
	for k: Dictionary in level.keys:
		if not (s.keys & (1 << k.id)) and c.distance_squared_to(k.pos) < 1600.0:
			s.keys |= 1 << k.id
			s.events |= EV_KEY
	for k: Dictionary in level.levers:
		if not (s.levers & (1 << k.id)) and c.distance_squared_to(k.pos) < 1600.0:
			s.levers |= 1 << k.id
			s.events |= EV_LEVER
	if _hazard(s):
		s.dead = true

static func _circle_box(p: Vector2, r: float, box: Rect2) -> bool:
	var q := p.clamp(box.position, box.end)
	return q.distance_squared_to(p) < r * r

func _hazard(s: MotorState) -> bool:
	var h := height_of(s)
	if s.y - h > level.height * T:
		return true
	var box := Rect2(s.x - cfg.body_width * 0.5 + 3.0, s.y - h + 4.0, cfg.body_width - 6.0, h - 6.0)
	for ty in range(floori(box.position.y / T), floori((s.y - 1.0) / T) + 1):
		for tx in range(floori(box.position.x / T), floori(box.end.x / T) + 1):
			match level.tile(tx, ty):
				LevelData.SPIKE:
					if s.y > ty * T + 26.0: return true
				LevelData.SPIKE_DOWN:
					if box.position.y < ty * T + 22.0: return true
				LevelData.LAVA:
					if s.y > ty * T + 14.0: return true
	for w: Dictionary in level.saws:
		if absf(w.x - s.x) < 700.0 and _circle_box(level.saw_pos(w, s.t), w.r - 3.0, box):
			return true
	for q: Dictionary in level.pendulums:
		if absf(q.x - s.x) < 500.0 and _circle_box(level.pendulum_pos(q, s.t), 20.0, box):
			return true
	for b: Dictionary in level.beams:
		if absf(b.x - s.x) < 60.0 and LevelData.cycle_on(b, s.t) and box.intersects(Rect2(b.x - 6.0, b.y0, 12.0, b.y1 - b.y0)):
			return true
	for j: Dictionary in level.jets:
		if absf(j.x - s.x) < 60.0 and LevelData.cycle_on(j, s.t) and box.intersects(Rect2(j.x - 14.0, j.y - j.h, 28.0, j.h)):
			return true
	for cr: Dictionary in level.crushers:
		if absf(cr.x - s.x) < 160.0 and box.intersects(Rect2(level.crusher_pos(cr, s.t) + Vector2(4, 0), Vector2(88, 94))):
			return true
	return false
