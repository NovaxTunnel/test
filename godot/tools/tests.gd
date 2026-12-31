extends Node
## آزمون یکپارچه (با autoload‌های واقعی):
## godot --headless --path godot res://tools/tests.tscn
## اسکریپت‌ها، صفحه‌ها، همه‌ی ۲۳۰ مرحله در صحنه‌ی بازی، ۱۰ باس، ذخیره، و تست طولانی حافظه/زمان.

var fails: Array[String] = []

func check(ok: bool, what: String) -> void:
	if not ok:
		fails.append(what)
		printerr("TEST FAIL: " + what)

func _ready() -> void:
	if FileAccess.file_exists(SaveData.PATH):
		DirAccess.remove_absolute(SaveData.PATH)
	DirAccess.remove_absolute(SaveData.PATH + ".bak")
	SaveData.load_game()
	SaveData.refresh_daily()
	_test_scripts("res://scripts")
	await _test_screens()
	_test_save()
	await _test_all_levels()
	await _test_bosses()
	await _test_boss_melee()
	await _test_combat()
	await _test_touch()
	await _test_replay()
	await _test_soak()
	print("=== TESTS DONE: %d failures ===" % fails.size())
	for f in fails:
		print(" - " + f)
	DirAccess.remove_absolute(SaveData.PATH)
	DirAccess.remove_absolute(SaveData.PATH + ".bak")
	get_tree().quit(0 if fails.is_empty() else 1)

func _test_scripts(dir: String) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			var s: GDScript = load(dir + "/" + f)
			check(s != null and s.can_instantiate(), "script " + f)
	for d in DirAccess.get_directories_at(dir):
		_test_scripts(dir + "/" + d)

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _mount(screen: String, params := {}) -> Node:
	var node: Node = (load(App.SCREENS[screen]) as PackedScene).instantiate()
	node.set_meta("params", params)
	add_child(node)
	return node

func _test_screens() -> void:
	var list := [["menu", {}], ["worlds", {}], ["settings", {}], ["shop", {}], ["upgrades", {}], ["controls", {}],
		["records", {"tab": 0}], ["records", {"tab": 1}], ["records", {"tab": 2}], ["story", {"lines": Story.PROLOGUE}]]
	for w in 10:
		list.append(["levels", {"world": w}])
	for e: Array in list:
		var n := _mount(e[0], e[1])
		await _frames(2)
		check(n.is_inside_tree() and n.get_child_count() > 0, "screen " + e[0])
		n.queue_free()
		await _frames(1)
	print("screens ok: %d" % list.size())

func _test_save() -> void:
	var r := SaveData.complete_level("w01_l01", {"coins": 999, "deaths": 0, "time": 10.0, "scrolls": [], "relic": false})
	check(r.stars == 3 and r.rank == "S", "rating")
	check(SaveData.level_unlocked(0, 1) and not SaveData.level_unlocked(0, 2), "unlock chain")
	check(not SaveData.world_unlocked(1), "world locked")
	SaveData.data.coins = 1000
	check(SaveData.buy_upgrade("dash") and SaveData.upgrade("dash") == 1 and SaveData.data.coins == 900, "upgrade purchase")
	check(SaveData.buy_skin("azure") and SaveData.data.skin == "azure", "skin purchase")
	SaveData.flush()
	SaveData.data = {}
	SaveData.load_game()
	check(SaveData.stars("w01_l01") == 3 and SaveData.upgrade("dash") == 1 and SaveData.data.skin == "azure", "save/load roundtrip")
	# فایل اصلی خراب → نسخه‌ی پشتیبان
	SaveData.flush()
	FileAccess.open(SaveData.PATH, FileAccess.WRITE).store_string("{broken")
	SaveData.load_game()
	check(SaveData.stars("w01_l01") == 3, "backup recovery")
	print("save ok")

func _spawn_game(id: String) -> Game:
	var g := _mount("game", {"id": id}) as Game
	return g

func _test_all_levels() -> void:
	var load_ms: Array[float] = []
	for l: Dictionary in SaveData.index.levels:
		var t0 := Time.get_ticks_usec()
		var g := _spawn_game(l.id)
		load_ms.append((Time.get_ticks_usec() - t0) / 1000.0)
		g.bot_input = Motor.RIGHT
		for i in 20:
			g._physics_process(Motor.STEP)
		g._process(Motor.STEP)
		check(g.level.coins.size() > 0 or l.kind == "boss", "coins " + l.id)
		check(g.level.exit_pos != Vector2.ZERO, "exit " + l.id)
		g.free()
		if load_ms.size() % 23 == 0:
			await _frames(1)
	load_ms.sort()
	print("levels instantiated: %d  build ms median %.1f  p95 %.1f  max %.1f" % [load_ms.size(), load_ms[load_ms.size() / 2], load_ms[int(load_ms.size() * 0.95)], load_ms[-1]])

func _test_bosses() -> void:
	for w in 10:
		var g := _spawn_game(SaveData.level_id(w, 19))
		var arena_start: Vector2 = g.level.checkpoints[-1]
		g.state = g.motor.spawn(arena_start + Vector2(400, 0))
		g.spawn_point = arena_start
		g.bot_input = 0
		var phases := {}
		var states := {}
		for i in 60 * 120:
			g.invuln = 1.0 # فقط منطق باس سنجیده می‌شود
			g._physics_process(Motor.STEP)
			phases[g.boss.phase()] = true
			states[g.boss.state] = true
			if g.boss.vulnerable() and g.boss.pos.y > g.boss.ground - 90.0 and i % 40 == 0:
				g.boss.flash = 0.0
				g.boss.hit()
			if g.boss.defeated:
				break
			if i % 600 == 0:
				g._process(Motor.STEP)
		check(g.boss.defeated, "boss %d defeatable (hp %d, state %s)" % [w + 1, g.boss.hp, g.boss.state])
		check(phases.size() == 3 and states.size() >= 5, "boss %d phases/patterns %s" % [w + 1, states.keys()])
		g.free()
		await _frames(1)
	print("bosses ok")

func _test_combat() -> void:
	var g := _spawn_game("w02_l05")
	g.bot_input = 0
	var f := g.foes.list[0] if g.foes.list.size() > 0 else null
	if f == null:
		g.foes.summon("wisp", g.level.start + Vector2(30, 0))
		f = g.foes.list[0]
	f.kind = "crawler"
	f.pos = Vector2(g.state.x + 40.0, g.state.y)
	f.dir = 1
	g.state.facing = 1
	g.slash()
	g._physics_process(Motor.STEP)
	check(not f.alive, "slash defeats crawler")
	for i in 12:
		g._physics_process(Motor.STEP)
	var hp := g.hearts
	g.invuln = 0.0
	g.foes.summon("crawler", Vector2(g.state.x, g.state.y))
	g._physics_process(Motor.STEP)
	check(g.hearts == hp - 1, "contact damage")
	g.hearts = 1
	g.state.y = g.level.height * 48.0 + 200.0
	g._physics_process(Motor.STEP)
	check(g.hearts == 0 and g.hud.is_open(), "fall -> fail screen")
	get_tree().paused = false
	g.revive()
	check(g.hearts == g.max_hearts and not g.state.dead, "revive")
	g.hud.close()
	g.finish()
	await get_tree().create_timer(1.0, true).timeout
	check(g.hud.is_open(), "complete screen")
	get_tree().paused = false
	g.free()
	await _frames(1)
	print("combat ok")

## اجرای طولانی: ۱۵ دقیقه‌ی بازی شبیه‌سازی‌شده با ورودی تصادفی + صحنه‌ی شلوغ.
func _test_soak() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var mem0 := 0.0
	var objects0 := 0.0
	var phys: Array[float] = []
	var draw: Array[float] = []
	for round in 12:
		var g := _spawn_game(SaveData.level_id(round % 10, (round * 7) % 19))
		for k in 24: # صحنه‌ی شلوغ
			g.foes.summon(["wisp", "bat", "hopper", "totem"][k % 4], g.level.start + Vector2(150 + k * 26, -80))
		var bits := 0
		for i in 60 * 75:
			if i % 20 == 0:
				bits = [Motor.RIGHT, Motor.RIGHT | Motor.JUMP, Motor.LEFT, Motor.RIGHT | Motor.DASH_PRESS, Motor.RIGHT | Motor.JUMP | Motor.JUMP_PRESS][rng.randi() % 5]
				g.slash()
			g.bot_input = bits
			bits &= ~(Motor.JUMP_PRESS | Motor.DASH_PRESS)
			g.hearts = 3
			var t0 := Time.get_ticks_usec()
			g._physics_process(Motor.STEP)
			phys.append((Time.get_ticks_usec() - t0) / 1000.0)
			if i % 3 == 0:
				t0 = Time.get_ticks_usec()
				g._process(Motor.STEP * 3)
				g.fx._process(Motor.STEP * 3)
				draw.append((Time.get_ticks_usec() - t0) / 1000.0)
			if i % 900 == 0:
				await _frames(1)
		g.free()
		await _frames(3)
		if round == 1:
			mem0 = Performance.get_monitor(Performance.MEMORY_STATIC)
			objects0 = Performance.get_monitor(Performance.OBJECT_COUNT)
	var mem1 := Performance.get_monitor(Performance.MEMORY_STATIC)
	var objects1 := Performance.get_monitor(Performance.OBJECT_COUNT)
	var orphans := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	phys.sort()
	draw.sort()
	print("soak: %d physics steps | physics ms avg-ish(median) %.3f p99 %.3f max %.3f" % [phys.size(), phys[phys.size() / 2], phys[int(phys.size() * 0.99)], phys[-1]])
	print("soak: _process (script only) ms median %.3f p99 %.3f" % [draw[draw.size() / 2], draw[int(draw.size() * 0.99)]])
	print("soak: static mem %.1f -> %.1f MB | objects %d -> %d | orphan nodes %d" % [mem0 / 1048576.0, mem1 / 1048576.0, objects0, objects1, orphans])
	check(mem1 - mem0 < 8.0 * 1048576.0, "memory growth")
	check(objects1 - objects0 < 300, "object leak")

func _touch(index: int, at: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = get_viewport().get_final_transform() * at
	e.pressed = pressed
	Input.parse_input_event(e)
	Input.flush_buffered_events()

## رویدادهای لمسی واقعی و چندانگشتی روی دکمه‌ها.
func _test_touch() -> void:
	var g := _spawn_game("w01_l01")
	await _frames(3)
	var x0 := g.state.x
	var c := g.controls
	_touch(0, c.center_of("right"), true)
	check(c.held("right"), "touch: hold right")
	for i in 30:
		await get_tree().physics_frame
	check(g.state.x > x0 + 60.0, "touch: player runs (%.0f)" % (g.state.x - x0))
	_touch(1, c.center_of("jump"), true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(g.state.vy < -100.0 and c.held("right"), "touch: multitouch jump while running")
	_touch(1, c.center_of("jump"), false)
	_touch(0, c.center_of("right"), false)
	check(not c.held("right") and not c.held("jump"), "touch: release")
	_touch(2, c.center_of("dash"), true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(g.state.dash_cd > 0.0, "touch: dash")
	_touch(2, c.center_of("dash"), false)
	g.free()
	await _frames(1)
	print("touch ok")

## حل‌کننده هر مرحله را حل می‌کند و همان ورودی‌ها در خود صحنه‌ی بازی بازپخش می‌شوند.
func _test_replay() -> void:
	var solver: Object = load("res://tools/verify_levels.gd").new()
	var done := 0
	var total := 0
	for w in 10:
		for idx: int in [0, 5, 11, 17, 20, 22]:
			var id := SaveData.level_id(w, idx)
			var level := LevelData.load_file("res://levels/%s.json" % id)
			if solver.solve(level) >= 0:
				check(false, "solve " + id)
				continue
			total += 1
			var g := _spawn_game(id)
			g.set_physics_process(false)
			g.motor.max_air_jumps = 1
			g.motor.dash_cooldown_scale = 1.0
			g.time_limit = 0.0
			g.state = g.motor.spawn(g.level.start)
			g.foes.list.clear()
			for bits: int in solver.tape:
				g.bot_input = bits
				g._physics_process(Motor.STEP)
				if g.finished or g.hearts < g.max_hearts:
					break
			check(g.finished and g.deaths == 0, "replay %s (finished=%s deaths=%d)" % [id, g.finished, g.deaths])
			done += int(g.finished)
			g.free()
			get_tree().paused = false
		await _frames(1)
	solver.free()
	print("replay end-to-end: %d/%d levels finished inside the real game scene" % [done, total])

## باس با ورودی واقعی: بازیکن راه می‌رود، می‌پرد و ضربه می‌زند (آسیب خاموش است).
func _test_boss_melee() -> void:
	var beaten := 0
	for w in 10:
		var g := _spawn_game(SaveData.level_id(w, 19))
		g.set_physics_process(false)
		var at: Vector2 = g.level.checkpoints[-1] + Vector2(300, 0)
		g.state = g.motor.spawn(at)
		g.spawn_point = at
		var frames := 0
		while frames < 60 * 240 and not g.boss.defeated:
			frames += 1
			g.invuln = 1.0
			var dx := g.boss.pos.x - g.state.x
			var bits := Motor.RIGHT if g.boss.state == "sleep" else 0
			if g.boss.vulnerable() and absf(dx) > 45.0:
				bits = Motor.RIGHT if dx > 0.0 else Motor.LEFT
			elif g.boss.vulnerable():
				g.state.facing = 1 if dx >= 0.0 else -1
				g.slash()
			g.bot_input = bits
			g._physics_process(Motor.STEP)
			g.hearts = g.max_hearts
		check(g.boss.defeated, "boss melee %d (hp %d)" % [w + 1, g.boss.hp])
		beaten += int(g.boss.defeated)
		g.free()
		get_tree().paused = false
		await _frames(1)
	print("boss melee: %d/10 defeated through player attacks" % beaten)
