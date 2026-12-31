class_name AIController
extends RefCounted
## Drives a Fighter through the same input struct human players use.

const NAMES := ["آسان", "معمولی", "سخت", "حرفه‌ای"]
const REACTION := [0.55, 0.34, 0.2, 0.1]
const AIM_ERROR := [0.38, 0.2, 0.08, 0.0]
const DODGE := [0.08, 0.3, 0.6, 0.85]
const SKILL := [0.2, 0.45, 0.75, 0.95]
const BASIC_RATE := [0.45, 0.7, 0.9, 1.0]

var difficulty := 1
var think_t := 0.0
var strafe := 1.0
var strafe_t := 0.0
var rng := RandomNumberGenerator.new()
var _mv := Vector2.ZERO
var _btn := 0
var _aim := Vector2.ZERO
var _seen := {}
var _caution := 0.0
var _last_hits := 0

func _init(diff := 1, seed_value := 0) -> void:
	difficulty = diff
	if seed_value != 0:
		rng.seed = seed_value
	else:
		rng.randomize()

func update(sim: BattleSim, f: Fighter, dt: float) -> void:
	strafe_t -= dt
	if strafe_t <= 0.0:
		strafe_t = rng.randf_range(0.6, 1.8)
		strafe = -strafe if rng.randf() < 0.6 else strafe
	think_t -= dt
	if think_t <= 0.0:
		think_t = REACTION[difficulty] * rng.randf_range(0.8, 1.2)
		_think(sim, f)
	f.input = {"mv": _mv, "btn": _btn, "aim": _aim, "target": -1}
	_btn &= 1 # abilities are single presses; the basic attack is held

func _think(sim: BattleSim, f: Fighter) -> void:
	var t := sim.nearest_enemy(f)
	_btn = 0
	_aim = Vector2.ZERO
	if t == null or not f.alive:
		_mv = Vector2.ZERO
		return
	# Adapt: players who keep landing shots make the AI move and dodge more.
	if f.hits_taken > _last_hits:
		_caution = minf(1.0, _caution + 0.12 * (f.hits_taken - _last_hits))
		_last_hits = f.hits_taken
	_caution = maxf(0.0, _caution - 0.02)

	var to := t.pos - f.pos
	var dist := to.length()
	var dir := to.normalized()
	var basic := f.ability(0)
	var melee: bool = basic.kind == "claw"
	var want: float = 1.6 if melee else clampf(basic.get("range", 9.0) * 0.65, 4.0, 8.0)
	var hp := f.hp / f.max_hp
	if hp < 0.3 and difficulty > 0 and t.hp / t.max_hp > hp:
		want += 3.0

	var side := dir.orthogonal() * strafe
	if dist > want + 0.8:
		_mv = (dir + side * 0.35 * float(difficulty > 0)).normalized()
	elif dist < want - 0.8:
		_mv = (-dir + side * 0.6).normalized()
	else:
		_mv = side * (0.45 + 0.18 * difficulty + _caution * 0.3)

	# Escape hostile zones and dodge incoming shots.
	for z in sim.zones:
		if z.team != f.team and difficulty > 0 and f.pos.distance_to(z.pos) < z.r + 0.8 and rng.randf() < SKILL[difficulty]:
			if z.kind == "beam":
				_mv = z.dir.orthogonal() * (1.0 if (f.pos - z.pos).dot(z.dir.orthogonal()) >= 0 else -1.0)
			else:
				_mv = (f.pos - z.pos).normalized() if f.pos.distance_to(z.pos) > 0.1 else side
	var threat := false
	for p in sim.projectiles:
		if p.team == f.team or _seen.has(p.id):
			continue
		var rel: Vector2 = f.pos - p.pos
		if rel.length() < 4.5 and p.vel.normalized().dot(rel.normalized()) > 0.9:
			_seen[p.id] = true
			if rng.randf() < DODGE[difficulty] + _caution * 0.1:
				threat = true
				_mv = p.vel.normalized().orthogonal() * strafe
	if _seen.size() > 200:
		_seen.clear()

	# Stay off the boundary and steer around obstacles.
	if f.pos.length() > sim.radius - 2.0 and _mv.dot(f.pos) > 0:
		_mv = (_mv.slide(f.pos.normalized()) - f.pos.normalized() * 0.5).normalized()
	for o in sim.obstacles:
		var rel: Vector2 = o[0] - f.pos
		if rel.length() < o[1] + 1.4 and _mv.dot(rel.normalized()) > 0.5:
			_mv = rel.normalized().orthogonal() * (1.0 if rel.cross(_mv) < 0 else -1.0)

	# Aim, leading the target on higher difficulties.
	var aim := to
	if difficulty >= 2:
		var spd: float = basic.get("speed", 15.0)
		aim = to + t.vel * (dist / spd) * (1.0 if difficulty == 3 else 0.6)
	_aim = aim.normalized().rotated(rng.randf_range(-1, 1) * AIM_ERROR[difficulty])

	var skill: float = SKILL[difficulty]
	if threat:
		if sim.can_cast(f, 2) and f.ability(2).kind in ["shield", "mirror", "armor", "barrier"] and rng.randf() < skill * 0.6:
			_btn |= 4
		elif sim.can_cast(f, 5) and rng.randf() < skill:
			_btn |= 32
	if sim.can_cast(f, 4) and rng.randf() < skill and (dist < f.ability(4).get("range", 5.0) or dist < 5.0):
		_btn |= 16
	if sim.can_cast(f, 1) and rng.randf() < skill * 0.7 and dist < f.ability(1).get("range", 8.0) + 0.5:
		# Experts keep energy back for defence when nearly defeated.
		if difficulty < 3 or hp > 0.35 or f.energy > 60:
			_btn |= 2
	if sim.can_cast(f, 2) and rng.randf() < skill * 0.6:
		var k: String = f.ability(2).kind
		if (k == "heal" and hp < 0.65) or (k == "counter" and dist < 3.0) or (k in ["shield", "armor"] and (hp < 0.6 or dist < 4.0)):
			_btn |= 4
	if sim.can_cast(f, 3) and rng.randf() < skill * 0.5:
		var k: String = f.ability(3).kind
		if melee and dist > 3.5 and dist < 8.0:
			_btn |= 8
			_mv = dir
		elif hp < 0.35 and dist < 4.0 and k in ["blink", "sprint", "phase", "dash"]:
			_btn |= 8
			_mv = -dir
		elif k == "leap" and dist < 6.0:
			_btn |= 8
			_mv = Vector2.ZERO
	var reach: float = basic.get("range", 9.0)
	if dist < reach + (0.8 if melee else 0.0) and rng.randf() < BASIC_RATE[difficulty]:
		_btn |= 1
