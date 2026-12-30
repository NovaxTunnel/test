class_name Actors
extends Node2D
## همه‌ی اشیای پویا را در یک CanvasItem و از یک اطلس رسم می‌کند (فقط آنچه در دید است).

var game: Game
var view := Rect2()
var _dyn: Array[PackedInt32Array] = [] # کاشی‌های پویا به تفکیک ستون (یک بار ساخته می‌شود)

func _index_dynamic(L: LevelData) -> void:
	for x in L.width:
		var col := PackedInt32Array()
		for y in L.height:
			if L.grid[y * L.width + x] >= LevelData.CRUMBLE:
				col.append(y)
		_dyn.append(col)

func _r(name: String, center: Vector2, size: Vector2, mod := Color.WHITE) -> void:
	draw_texture_rect_region(App.atlas, Rect2(center - size * 0.5, size), App.region(name), mod)

func _rx(name: String, center: Vector2, size: Vector2, angle := 0.0, flip := 1.0, mod := Color.WHITE) -> void:
	draw_set_transform(center, angle, Vector2(flip, 1))
	draw_texture_rect_region(App.atlas, Rect2(-size * 0.5, size), App.region(name), mod)
	draw_set_transform(Vector2.ZERO)

func _see(x: float, pad := 120.0) -> bool:
	return x > view.position.x - pad and x < view.end.x + pad

func _draw() -> void:
	if game == null or game.level == null:
		return
	var L := game.level
	var s := game.state
	var alpha := Engine.get_physics_interpolation_fraction()
	# زمانِ رندر هم‌گام با interpolation بازیکن، تا در ۹۰/۱۲۰ هرتز سکوها نلرزند.
	var t := s.t - (1.0 - alpha) * Motor.STEP * game.motor.world_time_scale
	var rt := game.real_time
	var frame := int(rt * 6.0) % 2

	# کاشی‌های پویا
	var x0 := maxi(0, floori(view.position.x / 48.0))
	var x1 := mini(L.width, ceili(view.end.x / 48.0) + 1)
	if _dyn.is_empty():
		_index_dynamic(L)
	for x in range(x0, x1):
		for y in _dyn[x]:
			var c := L.grid[y * L.width + x]
			var p := Vector2(x, y) * 48.0
			var mid := p + Vector2(24, 24)
			match c:
				LevelData.CRUMBLE:
					var k := y * L.width + x
					var shake := Vector2.ZERO
					var a := 1.0
					if s.crumbles.has(k):
						var age: float = t - s.crumbles[k]
						if age < LevelData.CRUMBLE_DELAY:
							shake = Vector2(randf_range(-2, 2), age * 8.0)
						elif age <= LevelData.CRUMBLE_RESPAWN:
							a = 0.0
					if a > 0.0:
						_r("crumble", mid + shake, Vector2(48, 48))
				LevelData.PHASE_A, LevelData.PHASE_B:
					var on := LevelData.phase_solid(c, t)
					var soon := on and not LevelData.phase_solid(c, t + 0.4)
					var a := 1.0 if on else 0.18
					if soon:
						a = 0.55 + 0.45 * sin(rt * 30.0)
					_r("phasea" if c == LevelData.PHASE_A else "phaseb", p + Vector2(24, 9), Vector2(50, 21), Color(1, 1, 1, a))
				LevelData.DOOR, LevelData.GATE:
					var bit: int = L.link_ids.get(y * L.width + x, 0)
					var open := ((s.keys if c == LevelData.DOOR else s.levers) & (1 << bit)) != 0
					_r("door" if c == LevelData.DOOR else "gate", mid, Vector2(48, 48), Color(1, 1, 1, 0.12 if open else 1.0))
				LevelData.LAVA:
					if L.tile(x, y - 1) != LevelData.LAVA:
						_r("lava%d" % ((frame + x) % 2), mid, Vector2(48, 48))
					else:
						_r("white", mid, Vector2(48, 48), Color(0.54, 0.09, 0.01))
				LevelData.BOUNCE:
					_r("glow", p + Vector2(24, -8), Vector2(60, 30), Color(0.4, 1.0, 0.7, 0.35 + 0.2 * sin(rt * 5.0)))
				LevelData.WIND:
					var u := fposmod(y * 0.37 + x * 0.61 - rt * 1.7, 1.0)
					_r("rain", p + Vector2(24.0 + sin(rt * 3.0 + y) * 12.0, u * 48.0), Vector2(5, 30), Color(0.75, 0.95, 1.0, 0.55))

	for m: Dictionary in L.movers:
		var mp := L.mover_pos(m, t)
		if _see(mp.x, 200):
			_r("mover", mp + Vector2(m.w * 0.5, 12), Vector2(m.w + 4, 30))
	for w: Dictionary in L.saws:
		var p := L.saw_pos(w, t)
		if _see(p.x):
			draw_line(Vector2(w.x, w.y), Vector2(w.x + w.dx, w.y + w.dy), Color(0.1, 0.08, 0.15, 0.8), 4.0)
			_rx("saw", p, Vector2(w.r, w.r) * 2.4, rt * 7.0)
	for q: Dictionary in L.pendulums:
		if _see(q.x, q.len + 60):
			var p := L.pendulum_pos(q, t)
			var o := Vector2(q.x, q.y)
			draw_line(o, p, Color(0.12, 0.1, 0.18), 5.0, true)
			_r("emitter", o, Vector2(26, 26))
			_r("orb", p, Vector2(64, 64))
	for b: Dictionary in L.beams:
		if _see(b.x):
			var on := LevelData.cycle_on(b, t)
			var soon := not on and LevelData.cycle_on(b, t + 0.45)
			if on:
				draw_line(Vector2(b.x, b.y0), Vector2(b.x, b.y1), Color(0.95, 0.3, 0.55, 0.55), 13.0 + sin(rt * 40.0) * 2.0)
				draw_line(Vector2(b.x, b.y0), Vector2(b.x, b.y1), Color(1, 0.9, 1), 4.0)
			elif soon:
				draw_dashed_line(Vector2(b.x, b.y0), Vector2(b.x, b.y1), Color(1, 0.5, 0.7, 0.6), 2.0, 10.0)
			_r("emitter", Vector2(b.x, b.y0), Vector2(30, 30))
			_r("emitter", Vector2(b.x, b.y1), Vector2(30, 30))
	for j: Dictionary in L.jets:
		if _see(j.x):
			var on := LevelData.cycle_on(j, t)
			var soon := not on and LevelData.cycle_on(j, t + 0.45)
			if on:
				for i in 7:
					var u := fposmod(rt * 2.6 + i / 7.0, 1.0)
					var sz := 46.0 * (1.0 - u * 0.5)
					_r("glow", Vector2(j.x + sin(rt * 20.0 + i) * 3.0, j.y - u * j.h), Vector2(sz, sz * 1.4), Color(1.0, 0.75 - u * 0.5, 0.15))
			elif soon:
				_r("glow", Vector2(j.x, j.y - 8), Vector2(40, 24), Color(1, 0.5, 0.1, 0.5 + 0.5 * sin(rt * 25.0)))
			_r("emitter", Vector2(j.x, j.y), Vector2(34, 22))
	for c: Dictionary in L.crushers:
		if _see(c.x, 200):
			var p := L.crusher_pos(c, t)
			draw_line(Vector2(p.x + 48, c.y - 260), p + Vector2(48, 4), Color(0.1, 0.09, 0.12), 14.0)
			_r("crusher", p + Vector2(48, 48), Vector2(100, 100))

	# آیتم‌ها
	for i in L.coins.size():
		if game.coin_taken[i]:
			continue
		var p: Vector2 = game.coin_pos[i]
		if _see(p.x):
			_r("coin%d" % (int(rt * 8.0 + i) % 4), p + Vector2(0, sin(rt * 3.0 + p.x * 0.05) * 3.0), Vector2(26, 26))
	for k: Dictionary in L.keys:
		if not (s.keys & (1 << k.id)) and _see(k.pos.x):
			_r("key", k.pos + Vector2(0, sin(rt * 3.0) * 4.0), Vector2(44, 44))
	for k: Dictionary in L.levers:
		if _see(k.pos.x):
			_r("lever%d" % int((s.levers & (1 << k.id)) != 0), k.pos + Vector2(0, 8), Vector2(44, 44))
	for i in L.scrolls.size():
		if not game.scroll_taken and _see(L.scrolls[i].x):
			_r("scroll", L.scrolls[i] + Vector2(0, sin(rt * 2.4) * 4.0), Vector2(40, 40))
	for p: Vector2 in L.relics:
		if not game.relic_taken and _see(p.x):
			_rx("relic", p, Vector2(42, 42), rt)
	for i in L.checkpoints.size():
		var p: Vector2 = L.checkpoints[i]
		if _see(p.x):
			_r("check%d" % int(i <= game.checkpoint_i), p + Vector2(0, -38), Vector2(42, 84))
	for n: Dictionary in L.npcs:
		if _see(n.pos.x):
			_r("sage", n.pos + Vector2(0, -40 + sin(rt * 2.0)), Vector2(62, 84))
	if _see(L.exit_pos.x):
		var locked := game.boss != null and not game.boss.defeated
		_r("exit", L.exit_pos + Vector2(0, -54), Vector2(92, 112), Color(0.35, 0.3, 0.45) if locked else Color.WHITE)

	# دشمنان
	for f in game.foes.list:
		if not f.alive or not _see(f.pos.x):
			continue
		var p: Vector2 = f.prev.lerp(f.pos, alpha)
		var sz := {"crawler": Vector2(58, 58), "wisp": Vector2(62, 62), "totem": Vector2(62, 72), "hopper": Vector2(56, 56), "bat": Vector2(68, 49), "guardian": Vector2(66, 77)}[f.kind] as Vector2
		var flip := float(f.dir if f.dir != 0 else 1)
		if f.kind == "crawler":
			flip = flip
		_rx("e_%s%d" % [f.kind, int(rt * (10.0 if f.kind == "bat" else 5.0)) % 2], p + Vector2(0, -sz.y * 0.5 + 3), sz, 0.0, flip)
		if f.alert:
			_r("dot", p + Vector2(0, -sz.y - 6), Vector2(9, 9), Color(1, 0.35, 0.3))
	for b in game.foes.bullets:
		if b.on and _see(b.pos.x):
			_r("orb", b.pos - b.vel * (1.0 - alpha) * Motor.STEP, Vector2(34, 34))

	var boss := game.boss
	if boss and not boss.defeated:
		var p := boss.prev.lerp(boss.pos, alpha)
		for w in boss.warn:
			if w[1] > 0.0:
				draw_rect(Rect2(w[0] - 22.0, boss.home.y - 300.0, 44.0, boss.ground - boss.home.y + 300.0), Color(1, 0.3, 0.4, 0.12 + 0.1 * sin(rt * 24.0)))
			elif boss.state == "beam":
				draw_line(Vector2(w[0], boss.home.y - 300.0), Vector2(w[0], boss.ground), Color(1, 0.55, 0.75, 0.75), 46.0)
				draw_line(Vector2(w[0], boss.home.y - 300.0), Vector2(w[0], boss.ground), Color(1, 1, 1), 16.0)
		for sh in boss.shocks:
			_r("glow", Vector2(sh[0], boss.ground - 14), Vector2(58, 44), Color(1, 0.7, 0.3))
			_rx("slash", Vector2(sh[0], boss.ground - 18), Vector2(44, 44), -1.57, sh[1])
		var mod := Color(3, 3, 3) if boss.flash > 0.3 else Color.WHITE
		var breath := 1.0 + sin(rt * 3.0) * 0.03
		_r("glow", p, Vector2(300, 300), Color(1.0, 0.82, 0.62, 0.34))
		_rx("boss%d" % boss.world, p, Vector2(160, 160) * breath, sin(rt * 1.4) * 0.06, 1.0, mod)
		if boss.vulnerable():
			var r := 46.0 + sin(rt * 10.0) * 6.0
			_r("glow", p + Vector2(0, 16), Vector2(r, r) * 1.8, Color(1, 0.95, 0.5))
			draw_arc(p + Vector2(0, 16), r * 0.7, 0, TAU, 32, Color(1, 1, 0.8), 3.0, true)
		elif boss.state != "sleep":
			draw_arc(p, 90.0, rt, rt + TAU * 0.8, 40, Color(0.6, 0.5, 1.0, 0.35), 4.0, true)
