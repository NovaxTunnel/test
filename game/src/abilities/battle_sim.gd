class_name BattleSim
extends RefCounted
## Deterministic, scene-independent battle rules. Offline play and the
## multiplayer host run this; clients only mirror its snapshots.

const BTN := [1, 2, 4, 8, 16, 32]
const ULT_KINDS := ["nova", "storm", "rain", "beam", "legion", "domain"]

var radius := 14.0
var obstacles: Array = [] # [Vector2, float]
var walls: Array = []     # {pos, r, ttl}
var fighters: Array[Fighter] = []
var projectiles: Array = []
var zones: Array = []
var pending: Array = []
var events: Array = []
var state := "countdown"
var state_t := 3.0
var time_left := 100.0
var round_time := 100.0
var rounds_to_win := 2
var round_no := 1
var score := [0, 0]
var winner := -1
var mode := "duel" # duel, survival, boss, practice
var wave := 0
var wave_level := 1
var wave_wait := 0.0
var boss_timer := 6.0
var survival_pool: Array = []
var rng := RandomNumberGenerator.new()
var _next_id := 1

func _init() -> void:
	rng.randomize()

func new_id() -> int:
	_next_id += 1
	return _next_id

func add_fighter(pet: PetDef, team: int, pos: Vector2, level := 1, stage := 1, alt := false) -> Fighter:
	var f := Fighter.new()
	f.id = new_id()
	f.team = team
	f.setup(pet, level, stage, alt)
	f.pos = pos
	f.facing = Vector2(0, 1) if pos.y < 0 else Vector2(0, -1)
	f.set_meta("spawn", pos)
	fighters.append(f)
	return f

func make_boss(f: Fighter) -> void:
	f.is_boss = true
	f.max_hp *= 3.4
	f.hp = f.max_hp
	f.atk *= 1.1
	f.radius = 1.25
	f.speed *= 0.85

func get_fighter(fid: int) -> Fighter:
	for f in fighters:
		if f.id == fid:
			return f
	return null

func emit(e: String, data := {}) -> void:
	data["e"] = e
	events.append(data)

func take_events() -> Array:
	var out := events
	events = []
	return out

func nearest_enemy(f: Fighter) -> Fighter:
	var best: Fighter = null
	var best_d := INF
	for o in fighters:
		if o.alive and o.team != f.team:
			var d := f.pos.distance_squared_to(o.pos) * (2.5 if o.is_summon else 1.0)
			if d < best_d:
				best_d = d
				best = o
	return best

func target_of(f: Fighter) -> Fighter:
	var t := get_fighter(f.input.get("target", -1))
	if t and t.alive and t.team != f.team:
		return t
	return nearest_enemy(f)

# --- main loop ----------------------------------------------------------------

func step(dt: float) -> void:
	match state:
		"countdown":
			var before := int(ceil(state_t))
			state_t -= dt
			if int(ceil(state_t)) != before and state_t > 0:
				emit("count", {"n": int(ceil(state_t))})
			if state_t <= 0.0:
				state = "fight"
				emit("go")
		"fight":
			_fight(dt)
		"round_end":
			state_t -= dt
			if state_t <= 0.0:
				var best_score := -1
				winner = 0
				for i in score.size():
					if score[i] > best_score:
						best_score = score[i]
						winner = i
				if best_score >= rounds_to_win:
					state = "over"
					emit("over", {"winner": winner})
				else:
					_reset_round()

func _fight(dt: float) -> void:
	for f in fighters:
		if f.alive:
			_update_fighter(f, dt)
	_separate()
	_update_pending(dt)
	_update_projectiles(dt)
	_update_zones(dt)
	for i in range(walls.size() - 1, -1, -1):
		walls[i].ttl -= dt
		if walls[i].ttl <= 0.0:
			walls.remove_at(i)
	for i in range(fighters.size() - 1, -1, -1):
		var f := fighters[i]
		if f.is_summon:
			f.ttl -= dt
			if f.ttl <= 0.0 or not f.alive:
				fighters.remove_at(i)
	_rules(dt)

func _rules(dt: float) -> void:
	match mode:
		"practice":
			for f in fighters:
				if f.team == 0:
					f.energy = 100.0
					f.ult = minf(100.0, f.ult + 25.0 * dt)
				if f.is_dummy:
					f.hp = minf(f.max_hp, f.hp + f.max_hp * 0.12 * dt)
					if not f.alive:
						f.alive = true
						f.hp = f.max_hp
		"survival":
			var enemies := 0
			var alive := false
			for f in fighters:
				if f.alive and f.team == 1:
					enemies += 1
				if f.alive and f.team == 0 and not f.is_summon:
					alive = true
			if not alive:
				_finish(1)
			elif enemies == 0:
				wave_wait -= dt
				if wave_wait <= 0.0:
					_spawn_wave()
		"boss":
			var boss_alive := false
			var player_alive := false
			for f in fighters:
				if f.alive and f.is_boss:
					boss_alive = true
					boss_timer -= dt
					if boss_timer <= 0.0:
						_boss_attack(f)
						boss_timer = 7.0 if f.hp > f.max_hp * 0.5 else 4.5
				if f.alive and f.team == 0 and not f.is_summon:
					player_alive = true
			if not boss_alive:
				_finish(0)
			elif not player_alive:
				_finish(1)
		_:
			var team_total := 0
			for f in fighters:
				if not f.is_summon:
					team_total = maxi(team_total, f.team + 1)
			while score.size() < team_total:
				score.append(0)
			var alive: Array[bool] = []
			var ratio: Array[float] = []
			for i in score.size():
				alive.append(false)
				ratio.append(0.0)
			for f in fighters:
				if f.alive and not f.is_summon and f.team < alive.size():
					alive[f.team] = true
					ratio[f.team] = maxf(ratio[f.team], f.hp / f.max_hp)
			var living_teams := 0
			var winner_team := -1
			var best_ratio := -1.0
			for i in alive.size():
				if alive[i]:
					living_teams += 1
					if ratio[i] > best_ratio:
						best_ratio = ratio[i]
						winner_team = i
			time_left -= dt
			if living_teams <= 1 or time_left <= 0.0:
				if winner_team < 0:
					winner_team = 0
				score[winner_team] += 1
				emit("round", {"winner": winner_team})
				if score[winner_team] >= rounds_to_win or living_teams <= 1:
					_finish(winner_team)
				else:
					state = "round_end"
					state_t = 2.4
func _finish(w: int) -> void:
	winner = w
	state = "over"
	emit("over", {"winner": w})

## Forfeit, used when a networked opponent leaves.
func forfeit(team: int) -> void:
	if state != "over":
		score[1 - team] = rounds_to_win
		_finish(1 - team)

func _spawn_wave() -> void:
	wave += 1
	wave_wait = 2.0
	emit("wave", {"n": wave})
	var count := mini(1 + wave / 3, 4)
	for i in count:
		var pid: int = survival_pool[rng.randi() % survival_pool.size()]
		var a := rng.randf() * TAU
		var f := add_fighter(PetDB.get_pet(pid), 1, Vector2(cos(a), sin(a)) * (radius - 2.0), 1 + wave, 1 + mini(wave / 5, 2))
		var soften := 0.4 + 0.035 * wave
		f.max_hp *= soften
		f.hp = f.max_hp
		f.atk *= minf(0.55 + wave * 0.035, 1.15)
	for f in fighters:
		if f.team == 0 and f.alive and wave > 1:
			f.hp = minf(f.max_hp, f.hp + f.max_hp * 0.3)

func _boss_attack(boss: Fighter) -> void:
	emit("announce", {"text": "حمله‌ی ویژه‌ی غول!"})
	for f in fighters:
		if f.alive and f.team != boss.team and not f.is_summon:
			for i in 4:
				var off := Vector2.ZERO if i == 0 else Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(1.5, 4.0)
				_zone(boss, "meteor", f.pos + off, 2.0, {"delay": 1.0 + i * 0.25, "dmg": 130.0, "status": Elements.INFO[boss.pet.element].status, "st": 1.0})

func _reset_round() -> void:
	round_no += 1
	projectiles.clear()
	zones.clear()
	walls.clear()
	pending.clear()
	for i in range(fighters.size() - 1, -1, -1):
		var f := fighters[i]
		if f.is_summon:
			fighters.remove_at(i)
			continue
		f.pos = f.get_meta("spawn")
		f.vel = Vector2.ZERO
		f.hp = f.max_hp
		f.alive = true
		f.energy = 100.0
		f.shield = 0.0
		f.status.clear()
		f.cds = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
		f.dash_t = 0.0
		f.invuln = 0.0
	time_left = round_time
	state = "countdown"
	state_t = 3.0

# --- fighters -------------------------------------------------------------------

func _update_fighter(f: Fighter, dt: float) -> void:
	for i in 6:
		f.cds[i] = maxf(0.0, f.cds[i] - dt)
	for s in f.status.keys():
		f.status[s] -= dt
		if f.status[s] <= 0.0:
			f.status.erase(s)
			if s == "freeze" or s == "shock" or s == "root":
				f.status["immune"] = 2.0
	if f.has("burn"):
		f.hp -= 20.0 * dt
		if f.hp <= 0.0:
			_kill(f)
			return
	if f.has("regen"):
		f.hp = minf(f.max_hp, f.hp + f.max_hp * 0.025 * dt)
	f.energy = minf(100.0, f.energy + f.pet.energy_regen * dt)
	f.ult = minf(100.0, f.ult + 1.6 * dt)
	f.invuln = maxf(0.0, f.invuln - dt)
	if f.shield_t > 0.0:
		f.shield_t -= dt
		if f.shield_t <= 0.0:
			f.shield = 0.0

	# Practice dummy is a stationary, non-combat target: no movement, AI, or casts.
	if f.is_dummy:
		f.input = {"mv": Vector2.ZERO, "btn": 0, "aim": Vector2.ZERO, "target": -1}
		f.vel = Vector2.ZERO
		return
	if f.is_summon:
		_summon_brain(f)
	var mv: Vector2 = f.input.get("mv", Vector2.ZERO)
	mv = mv.limit_length(1.0)
	f.vel = f.vel.move_toward(mv * f.move_speed(), f.accel() * dt)
	if mv.length() > 0.15 and not f.stunned():
		f.facing = mv.normalized()

	if f.dash_t > 0.0:
		f.dash_t -= dt
		f.pos += f.dash_vel * dt
		if f.dash_power > 0.0:
			for o in fighters:
				if o.alive and o.team != f.team and not f.dash_hit.has(o.id) and o.pos.distance_to(f.pos) < f.radius + o.radius + 0.4:
					f.dash_hit.append(o.id)
					damage(f, o, f.dash_power, f.pet.element)
		if f.dash_t <= 0.0 and f.leap_power > 0.0:
			_burst(f, f.pos, f.leap_radius, f.leap_power, Elements.INFO[f.pet.element].status, 1.2, 1.6, "leap")
			f.leap_power = 0.0
	else:
		f.pos += f.vel * dt
	f.pos = resolve_position(f.pos, f.radius, obstacles, walls, radius, f.dash_t > 0.0 and f.leap_power > 0.0)

	var btn: int = f.input.get("btn", 0)
	if btn != 0 and not f.stunned():
		for slot in [4, 5, 2, 3, 1, 0]:
			if btn & BTN[slot] and try_cast(f, slot):
				break

static func resolve_position(p: Vector2, r: float, obs: Array, wall_list: Array, arena_r: float, airborne := false) -> Vector2:
	if not airborne:
		for o in obs:
			var d: Vector2 = p - o[0]
			var m: float = o[1] + r
			if d.length_squared() < m * m:
				p = o[0] + (d.normalized() if d.length_squared() > 0.0001 else Vector2.RIGHT) * m
	if p.length() > arena_r - r:
		p = p.normalized() * (arena_r - r)
	return p

func _separate() -> void:
	for i in fighters.size():
		var a := fighters[i]
		if not a.alive:
			continue
		for j in range(i + 1, fighters.size()):
			var b := fighters[j]
			if not b.alive:
				continue
			if a.is_dummy or b.is_dummy:
				continue # Keep practice dummy fixed in place.
			var d := b.pos - a.pos
			var m := a.radius + b.radius
			var l := d.length()
			if l < m and a.invuln <= 0.0 and b.invuln <= 0.0:
				var push := (d / l if l > 0.001 else Vector2.RIGHT) * (m - l) * 0.5
				a.pos -= push
				b.pos += push

func _summon_brain(f: Fighter) -> void:
	var t := nearest_enemy(f)
	f.input = {"mv": Vector2.ZERO, "btn": 0, "aim": Vector2.ZERO, "target": -1}
	if t:
		var d := t.pos - f.pos
		if d.length() > 4.5:
			f.input.mv = d.normalized()
		elif f.cds[0] <= 0.0 and not f.stunned():
			f.cds[0] = 1.5
			f.facing = d.normalized()
			_shoot(f, d.normalized(), {"power": f.dash_power, "speed": 11.0, "range": 6.0, "radius": 0.3, "status": "", "st": 0.0}, "bolt")

# --- casting ----------------------------------------------------------------------

func can_cast(f: Fighter, slot: int) -> bool:
	if not f.alive or f.stunned() or f.cds[slot] > 0.0 or f.dash_t > 0.0 or f.is_summon:
		return false
	if slot == 4:
		return f.ult >= 100.0
	return f.energy >= f.ability(slot).get("cost", 0.0)

func aim_dir(f: Fighter, reach: float) -> Vector2:
	var aim: Vector2 = f.input.get("aim", Vector2.ZERO)
	if aim.length() > 0.1:
		return aim.normalized()
	var t := target_of(f)
	if t and f.pos.distance_to(t.pos) <= reach * 1.3 + 1.0:
		var d := (t.pos - f.pos).normalized()
		return d.rotated(rng.randf_range(-0.3, 0.3)) if f.has("blind") else d
	return f.facing

func aim_point(f: Fighter, reach: float) -> Vector2:
	var t := target_of(f)
	if t and f.pos.distance_to(t.pos) <= reach + 1.0:
		return t.pos
	return f.pos + aim_dir(f, reach) * reach * 0.8

func try_cast(f: Fighter, slot: int) -> bool:
	if not can_cast(f, slot):
		return false
	var a := f.ability(slot)
	var kind: String = a.kind
	f.cds[slot] = a.get("cd", 1.0)
	f.energy -= a.get("cost", 0.0)
	if slot == 4:
		f.ult = 0.0
		f.ults_used += 1
		emit("ultimate", {"id": f.id, "name": a.name})
	if slot == 5:
		var mv: Vector2 = f.input.get("mv", Vector2.ZERO)
		var d := mv.normalized() if mv.length() > 0.2 else -aim_dir(f, 8.0)
		f.status.erase("root")
		_start_dash(f, d, 3.0, 0.2, 0.0)
		f.invuln = 0.26
		emit("dodge", {"id": f.id})
		return true
	var reach: float = a.get("range", 9.0)
	var dir := aim_dir(f, reach)
	if slot < 2 or slot == 4:
		f.facing = dir
	emit("cast", {"id": f.id, "k": kind, "slot": slot})
	var status: String = a.get("status", "")
	var st: float = a.get("st", 0.0)
	var power: float = a.get("power", 0.0)
	match kind:
		"bolt", "lance":
			_shoot(f, dir, a, kind)
		"spread":
			for i in 3:
				_shoot(f, dir.rotated((i - 1) * 0.24), a, "bolt")
		"twin":
			_shoot(f, dir, a, "bolt")
			pending.append({"t": 0.12, "f": f.id, "a": a, "kind": "bolt"})
		"claw":
			_cone(f, dir, reach, 0.25, power, "", 0.0, 0.25, "claw")
		"wave":
			_cone(f, dir, reach, 0.6, power, status, st, 2.2, "wave")
		"chain":
			_chain(f, a)
		"trap":
			var p := aim_point(f, reach)
			_zone(f, "trap", p, a.radius, {"delay": 0.45, "ttl": 10.0, "dmg": power, "status": "root", "st": st})
		"field":
			_zone(f, "field", aim_point(f, reach), a.radius, {"ttl": 4.2, "tick": 0.5, "dmg": power, "status": status, "st": st})
		"summon":
			_summon(f, int(a.count), power, st)
		"volley":
			for i in int(a.count):
				pending.append({"t": i * 0.1, "f": f.id, "a": a, "kind": "bolt"})
		"boomerang":
			_shoot(f, dir, a, "boomerang")
		"meteor":
			_zone(f, "meteor", aim_point(f, reach), a.radius, {"delay": 0.85, "dmg": power, "status": status, "st": st})
		"shield":
			f.shield = power * (1.0 + 0.025 * (f.level - 1)) * 1.3
			f.shield_t = st
		"barrier":
			walls.append({"pos": f.pos + dir * 1.9, "r": a.radius, "ttl": st, "el": f.pet.element})
		"heal":
			heal(f, power * 1.2)
			f.status["regen"] = st
			for s in ["burn", "weaken", "break", "slow"]:
				f.status.erase(s)
		"mirror":
			f.status["mirror"] = st
		"armor":
			f.status["armor"] = st
		"counter":
			_burst(f, f.pos, a.radius, power, status, st, 3.0, "counter")
			f.shield = maxf(f.shield, 110.0)
			f.shield_t = 2.5
		"dash":
			var mv: Vector2 = f.input.get("mv", Vector2.ZERO)
			_start_dash(f, mv.normalized() if mv.length() > 0.2 else dir, reach, 0.24, power)
		"blink":
			var mv: Vector2 = f.input.get("mv", Vector2.ZERO)
			var d := mv.normalized() if mv.length() > 0.2 else f.facing
			var from := f.pos
			f.pos = resolve_position(f.pos + d * reach, f.radius, obstacles, walls, radius)
			f.invuln = 0.15
			emit("blink", {"from": from, "to": f.pos, "el": f.pet.element})
		"leap":
			var t := target_of(f)
			var mv: Vector2 = f.input.get("mv", Vector2.ZERO)
			var d := mv.normalized() if mv.length() > 0.2 else dir
			var dist := reach
			if t and mv.length() <= 0.2:
				dist = minf(reach, f.pos.distance_to(t.pos))
			_start_dash(f, d, dist, 0.45, 0.0)
			f.invuln = 0.4
			f.leap_power = power
			f.leap_radius = a.radius
		"sprint":
			f.status["haste"] = st
			f.status.erase("slow")
			f.status.erase("root")
		"phase":
			f.invuln = st * 0.7
			f.status["haste"] = st
			f.status.erase("root")
		"nova":
			_zone(f, "nova", f.pos, a.radius, {"delay": 0.55, "dmg": power, "status": status, "st": st, "follow": f.id})
		"storm":
			var t := target_of(f)
			_zone(f, "storm", t.pos if t else f.pos + dir * 5.0, a.radius, {"ttl": st, "delay": 0.4, "tick": 0.55, "dmg": power, "status": status, "st": 0.5, "follow": t.id if t else -1, "chase": 2.6})
		"rain":
			var t := target_of(f)
			var c := t.pos if t else f.pos + dir * 6.0
			for i in int(a.count):
				var off := Vector2.ZERO if i == 0 else Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.5, 3.8)
				_zone(f, "meteor", c + off, a.radius, {"delay": 0.65 + i * 0.22, "dmg": power, "status": status, "st": st})
		"beam":
			_zone(f, "beam", f.pos, a.radius, {"delay": 0.6, "dmg": power, "status": status, "st": st, "dir": dir, "len": reach})
			f.status["root"] = 0.6
		"legion":
			_summon(f, int(a.count), power, st)
			heal(f, 180.0)
		"domain":
			_zone(f, "domain", f.pos, a.radius, {"ttl": st, "tick": 0.5, "dmg": power, "status": status, "st": 0.6})
	return true

func _start_dash(f: Fighter, dir: Vector2, dist: float, dur: float, power: float) -> void:
	f.dash_t = dur
	f.dash_vel = dir * (dist / dur)
	f.dash_power = power
	f.dash_hit = []
	f.leap_power = 0.0

func _summon(f: Fighter, count: int, power: float, life: float) -> void:
	var existing := 0
	for o in fighters:
		if o.is_summon and o.team == f.team:
			existing += 1
	for i in mini(count, 6 - existing):
		var s := add_fighter(f.pet, f.team, f.pos + Vector2.from_angle(TAU * i / count) * 1.4, f.level, 1)
		s.is_summon = true
		s.ttl = life
		s.max_hp = 150.0
		s.hp = 150.0
		s.radius = 0.3
		s.speed = 5.0
		s.atk = f.atk
		s.dash_power = power

func _shoot(f: Fighter, dir: Vector2, a: Dictionary, kind: String) -> void:
	var spd: float = a.get("speed", 14.0)
	var reach: float = a.get("range", 9.0)
	projectiles.append({"id": new_id(), "owner": f.id, "team": f.team, "pos": f.pos + dir * (f.radius + 0.25), "vel": dir * spd,
		"ttl": reach / spd * (2.4 if kind == "boomerang" else 1.0), "turn": reach / spd, "r": a.get("radius", 0.45), "dmg": a.get("power", 50.0),
		"status": a.get("status", ""), "st": a.get("st", 0.0), "el": f.pet.element, "kind": kind, "hit": []})

func _cone(f: Fighter, dir: Vector2, reach: float, min_dot: float, power: float, status: String, st: float, knock: float, kind: String) -> void:
	emit("cone", {"pos": f.pos, "dir": dir, "r": reach, "el": f.pet.element, "k": kind})
	for o in fighters:
		if o.alive and o.team != f.team:
			var d := o.pos - f.pos
			if d.length() <= reach + o.radius and d.normalized().dot(dir) >= min_dot:
				damage(f, o, power, f.pet.element, status, st)
				_knock(o, d.normalized() * knock)

func _burst(f: Fighter, at: Vector2, r: float, power: float, status: String, st: float, knock: float, kind: String) -> void:
	emit("burst", {"pos": at, "r": r, "el": f.pet.element, "k": kind})
	for o in fighters:
		if o.alive and o.team != f.team and o.pos.distance_to(at) <= r + o.radius:
			damage(f, o, power, f.pet.element, status, st)
			_knock(o, (o.pos - at).normalized() * knock)

func _knock(o: Fighter, v: Vector2) -> void:
	if o.alive and not o.is_boss and o.invuln <= 0.0 and not o.has("armor"):
		o.pos = resolve_position(o.pos + v * 0.45, o.radius, obstacles, walls, radius)

func _chain(f: Fighter, a: Dictionary) -> void:
	var from := f.pos
	var done := []
	var mult := 1.1
	var reach: float = a.range
	for i in int(a.count):
		var best: Fighter = null
		var best_d := reach
		for o in fighters:
			if o.alive and o.team != f.team and not done.has(o.id) and from.distance_to(o.pos) < best_d:
				best = o
				best_d = from.distance_to(o.pos)
		if best == null:
			break
		emit("chain", {"from": from, "to": best.pos, "el": f.pet.element})
		damage(f, best, a.power * mult, f.pet.element, a.status, a.st)
		done.append(best.id)
		from = best.pos
		reach = 6.0
		mult *= 0.8
	if done.is_empty():
		emit("chain", {"from": from, "to": from + f.facing * 4.0, "el": f.pet.element})

func _zone(f: Fighter, kind: String, at: Vector2, r: float, opts: Dictionary) -> void:
	var z := {"id": new_id(), "kind": kind, "owner": f.id, "team": f.team, "pos": at.limit_length(radius), "r": r,
		"delay": 0.0, "ttl": 0.0, "tick": 0.0, "tt": 0.0, "dmg": 0.0, "status": "", "st": 0.0, "el": f.pet.element,
		"follow": -1, "chase": 0.0, "dir": Vector2.ZERO, "len": 0.0}
	z.merge(opts, true)
	zones.append(z)

func _update_pending(dt: float) -> void:
	for i in range(pending.size() - 1, -1, -1):
		var p: Dictionary = pending[i]
		p.t -= dt
		if p.t <= 0.0:
			pending.remove_at(i)
			var f := get_fighter(p.f)
			if f and f.alive and not f.stunned():
				var d := aim_dir(f, p.a.get("range", 9.0))
				_shoot(f, d, p.a, p.kind)

func _update_projectiles(dt: float) -> void:
	for i in range(projectiles.size() - 1, -1, -1):
		var p: Dictionary = projectiles[i]
		p.ttl -= dt
		p.turn -= dt
		var owner := get_fighter(p.owner)
		if p.kind == "boomerang" and p.turn <= 0.0 and owner:
			if not p.has("back"):
				p["back"] = true
				p.hit = []
			p.vel = (owner.pos - p.pos).normalized() * p.vel.length()
			if p.pos.distance_to(owner.pos) < 0.8:
				p.ttl = 0.0
		p.pos += p.vel * dt
		var dead: bool = p.ttl <= 0.0 or p.pos.length() > radius + 2.0
		for o in obstacles:
			if p.pos.distance_to(o[0]) < o[1] + p.r * 0.5:
				dead = true
		for w in walls:
			if p.pos.distance_to(w.pos) < w.r + p.r * 0.5:
				dead = true
		if not dead:
			for o in fighters:
				if not o.alive or o.team == p.team or p.hit.has(o.id) or o.invuln > 0.0:
					continue
				if p.pos.distance_to(o.pos) <= p.r + o.radius:
					if o.has("mirror"):
						p.vel = -p.vel
						p.team = o.team
						p.owner = o.id
						p.hit = []
						p.ttl = 1.2
						emit("reflect", {"pos": p.pos})
						break
					p.hit.append(o.id)
					o.hits_taken += 1
					damage(owner, o, p.dmg, p.el, p.status, p.st)
					if p.kind != "lance" and p.kind != "boomerang":
						dead = true
						break
		if dead:
			emit("pop", {"pos": p.pos, "el": p.el})
			projectiles.remove_at(i)

func _update_zones(dt: float) -> void:
	for i in range(zones.size() - 1, -1, -1):
		var z: Dictionary = zones[i]
		var owner := get_fighter(z.owner)
		var fol := get_fighter(z.follow)
		if fol and fol.alive:
			if z.chase > 0.0:
				z.pos = z.pos.move_toward(fol.pos, z.chase * dt)
			else:
				z.pos = fol.pos
		if z.delay > 0.0:
			z.delay -= dt
			if z.delay > 0.0:
				continue
			if z.kind in ["meteor", "nova"]:
				_burst_zone(z, owner)
				zones.remove_at(i)
				continue
			if z.kind == "beam":
				_fire_beam(z, owner)
				zones.remove_at(i)
				continue
		z.ttl -= dt
		var done: bool = z.ttl <= 0.0
		if z.kind == "trap":
			for o in fighters:
				if o.alive and o.team != z.team and o.pos.distance_to(z.pos) <= z.r * 0.8 + o.radius:
					_burst_zone(z, owner)
					done = true
					break
		elif z.tick > 0.0:
			z.tt -= dt
			if z.tt <= 0.0:
				z.tt = z.tick
				for o in fighters:
					if o.alive and o.pos.distance_to(z.pos) <= z.r + o.radius:
						if o.team != z.team:
							damage(owner, o, z.dmg, z.el, z.status, z.st)
						elif z.kind == "domain" and o.id == z.owner:
							heal(o, z.dmg * 0.45)
		if done:
			zones.remove_at(i)

func _burst_zone(z: Dictionary, owner: Fighter) -> void:
	emit("burst", {"pos": z.pos, "r": z.r, "el": z.el, "k": z.kind})
	for o in fighters:
		if o.alive and o.team != z.team and o.pos.distance_to(z.pos) <= z.r + o.radius:
			damage(owner, o, z.dmg, z.el, z.status, z.st)
			_knock(o, (o.pos - z.pos).normalized() * 1.5)

func _fire_beam(z: Dictionary, owner: Fighter) -> void:
	emit("beam", {"from": z.pos, "dir": z.dir, "len": z.len, "w": z.r, "el": z.el})
	for o in fighters:
		if o.alive and o.team != z.team:
			var rel: Vector2 = o.pos - z.pos
			var along: float = rel.dot(z.dir)
			if along >= 0.0 and along <= z.len and absf(rel.cross(z.dir)) <= z.r + o.radius:
				damage(owner, o, z.dmg, z.el, z.status, z.st)

# --- damage, status and elemental reactions --------------------------------------

func heal(f: Fighter, amount: float) -> void:
	var v := minf(amount, f.max_hp - f.hp)
	f.hp += v
	emit("heal", {"id": f.id, "v": int(v)})

func damage(src: Fighter, dst: Fighter, power: float, element: String, status := "", st := 0.0) -> float:
	if not dst.alive or dst.invuln > 0.0:
		return 0.0
	var mult := Elements.multiplier(element, dst.pet.element)
	var atk := 100.0
	if src:
		atk = src.atk * (0.8 if src.has("weaken") else 1.0) * (0.85 if src.has("blind") else 1.0)
	var combo := ""
	if dst.has("freeze") and element in ["fire", "earth", "crystal"]:
		mult *= 1.4
		combo = "ذوب ناگهانی!" if element == "fire" else "خرد شدن!"
		dst.status.erase("freeze")
	elif dst.has("wet") and element == "lightning":
		mult *= 1.4
		combo = "رعدِ خیس!"
		dst.status.erase("wet")
		status = "shock"
		st = 0.7
	elif dst.has("wet") and element == "ice":
		combo = "یخ‌زدگی کامل!"
		dst.status.erase("wet")
		status = "freeze"
		st = 1.6
	elif dst.has("burn") and element == "wind":
		mult *= 1.35
		combo = "گردباد آتش!"
	elif dst.has("root") and element == "fire":
		mult *= 1.3
		combo = "آتش در بیشه!"
	elif dst.has("weaken") and element == "light":
		mult *= 1.3
		combo = "تابش پاک‌کننده!"
	var amount := power * atk / maxf(40.0, dst.dfn) * mult
	if dst.has("break"):
		amount *= 1.18
	if dst.has("armor"):
		amount *= 0.4
	var absorbed := 0.0
	if dst.shield > 0.0:
		absorbed = minf(dst.shield, amount)
		dst.shield -= absorbed
		amount -= absorbed
	dst.hp -= amount
	if src:
		src.damage_done += amount + absorbed
		src.ult = minf(100.0, src.ult + (amount + absorbed) * 0.055)
	dst.ult = minf(100.0, dst.ult + amount * 0.04)
	emit("hit", {"id": dst.id, "dmg": int(amount), "el": element, "pos": dst.pos, "mult": mult, "blocked": absorbed > 0.0 and amount <= 0.0})
	if combo != "":
		emit("combo", {"id": dst.id, "text": combo, "pos": dst.pos})
	if status != "" and st > 0.0:
		apply_status(dst, status, st)
	if dst.hp <= 0.0:
		_kill(dst)
	return amount

func apply_status(f: Fighter, s: String, t: float) -> void:
	if s in ["freeze", "shock", "root"]:
		if f.has("immune") or f.has("armor"):
			return
		if s == "freeze":
			t = minf(t * 0.6, 1.0)
		elif s == "shock":
			t = minf(t * 0.3, 0.45)
		else:
			t = minf(t, 1.5)
		if f.is_boss:
			t *= 0.4
	f.status[s] = maxf(f.status.get(s, 0.0), t)

func _kill(f: Fighter) -> void:
	f.hp = 0.0
	f.alive = false
	f.vel = Vector2.ZERO
	emit("ko", {"id": f.id, "pos": f.pos})

# --- network snapshots -------------------------------------------------------------

func snapshot() -> Array:
	var fs := []
	for f in fighters:
		fs.append([f.id, f.pet.id, f.team, f.pos, f.vel, f.facing, f.hp, f.max_hp, f.energy, f.ult, f.shield, f.cds.duplicate(), f.status.duplicate(), f.alive, f.level, f.stage, f.is_summon, f.is_boss, f.alt_special, f.dash_t > 0.0, f.invuln, f.damage_done, f.ults_used])
	var ps := []
	for p in projectiles:
		ps.append([p.id, p.pos, p.vel, p.r, p.el, p.kind])
	var zs := []
	for z in zones:
		zs.append([z.id, z.kind, z.pos, z.r, z.delay, z.ttl, z.el, z.dir, z.len, z.team])
	var ws := []
	for w in walls:
		ws.append([w.pos, w.r, w.ttl, w.el])
	return [state, state_t, time_left, round_no, score.duplicate(), winner, fs, ps, zs, ws, wave]

## Client side: mirror the host's state. No rules are evaluated here.
func apply_snapshot(s: Array) -> void:
	state = s[0]
	state_t = s[1]
	time_left = s[2]
	round_no = s[3]
	score = s[4]
	winner = s[5]
	var seen := {}
	for d in s[6]:
		var f := get_fighter(d[0])
		if f == null:
			f = Fighter.new()
			f.id = d[0]
			f.setup(PetDB.get_pet(d[1]), d[14], d[15], d[18])
			f.pos = d[3]
			fighters.append(f)
		seen[f.id] = true
		f.team = d[2]
		f.pos = d[3]
		f.vel = d[4]
		f.facing = d[5]
		f.hp = d[6]
		f.max_hp = d[7]
		f.energy = d[8]
		f.ult = d[9]
		f.shield = d[10]
		f.cds = d[11]
		f.status = d[12]
		f.alive = d[13]
		f.is_summon = d[16]
		f.is_boss = d[17]
		if f.is_summon:
			f.radius = 0.3
		f.dash_t = 0.1 if d[19] else 0.0
		f.invuln = d[20]
		f.damage_done = d[21]
		f.ults_used = d[22]
	for i in range(fighters.size() - 1, -1, -1):
		if not seen.has(fighters[i].id):
			fighters.remove_at(i)
	projectiles = s[7].map(func(p): return {"id": p[0], "pos": p[1], "vel": p[2], "r": p[3], "el": p[4], "kind": p[5]})
	zones = s[8].map(func(z): return {"id": z[0], "kind": z[1], "pos": z[2], "r": z[3], "delay": z[4], "ttl": z[5], "el": z[6], "dir": z[7], "len": z[8], "team": z[9]})
	walls = s[9].map(func(w): return {"pos": w[0], "r": w[1], "ttl": w[2], "el": w[3]})
	wave = s[10]
