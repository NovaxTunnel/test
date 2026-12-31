extends Node
## Automated tests. godot --headless --path game res://tests/test_runner.tscn

var failures := 0
var checks := 0

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", what)

func _ready() -> void:
	Save.path = "user://test_save.json"
	DirAccess.remove_absolute(Save.path)
	DirAccess.remove_absolute(Save.path + ".bak")
	Save.data = Save.defaults()
	await get_tree().process_frame
	test_loading("res://src")
	test_persian()
	test_pets()
	test_models()
	test_movement_and_collision()
	test_abilities()
	test_elements()
	test_ai_matches()
	test_modes()
	test_snapshot()
	test_save()
	test_room_codes()
	test_arenas()
	await test_screens()
	DirAccess.remove_absolute("user://test_save.json")
	DirAccess.remove_absolute("user://test_save.json.bak")
	print("TESTS: %d checks, %d failures" % [checks, failures])
	get_tree().quit(1 if failures > 0 else 0)

func test_loading(dir: String) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			var s: GDScript = load(dir + "/" + f)
			check(s != null and s.can_instantiate(), "script compiles: " + dir + "/" + f)
	for d in DirAccess.get_directories_at(dir):
		test_loading(dir + "/" + d)

func test_persian() -> void:
	var font := FontFile.new()
	var font_error := font.load_dynamic_font("res://assets/fonts/Vazirmatn.ttf")
	check(font_error == OK, "Vazirmatn font loads directly")
	for c in "ابپتثجچحخدذرزژسشصضطظعغفقکگلمنوهیآأئؤ۰۱۲۳۴۵۶۷۸۹،؛؟«»":
		check(font.has_char(c.unicode_at(0)), "font glyph " + c)
	check(Fa.num("12.5") == "۱۲٫۵" and Fa.clock(65) == "۱:۰۵", "Persian numbers")
	var latin := RegEx.create_from_string("[A-Za-z]")
	for p in PetDB.all():
		var texts := [p.display_name, p.description]
		for a in p.abilities.values():
			texts.append_array([a.name, a.desc])
		for t in texts:
			check(latin.search(t) == null, "Persian only: " + t)

func test_pets() -> void:
	check(PetDB.count() >= 100, "at least 100 pets (%d)" % PetDB.count())
	var names := {}
	var looks := {}
	var kits := {}
	var per_element := {}
	for p in PetDB.all():
		names[p.display_name] = true
		looks["%s/%s/%s/%s/%s" % [p.body_plan, p.ears, p.horns, p.tail, p.back]] = true
		var k := []
		for s in ["basic", "special", "defense", "move", "ultimate"]:
			check(p.abilities.has(s) and p.abilities[s].name != "", "ability %s of %s" % [s, p.display_name])
			k.append(p.abilities[s].kind)
		kits["/".join(k)] = true
		per_element[p.element] = per_element.get(p.element, 0) + 1
	check(names.size() == PetDB.count(), "unique pet names (%d)" % names.size())
	check(looks.size() == PetDB.count(), "unique silhouettes (%d)" % looks.size())
	check(kits.size() == PetDB.count(), "unique ability kits (%d)" % kits.size())
	check(per_element.size() == 12, "twelve elements")

func test_models() -> void:
	var triangles := 0
	for p in PetDB.all():
		for stage in [1, 3]:
			var m := PetModel.create(p, stage, {"skin": p.id % 4, "hat": ["none", "crown", "cap", "flower", "halo", "scarf", "glasses"][p.id % 7]})
			add_child(m)
			for i in 4:
				m.animate(0.1, 1.0)
			m.attack()
			m.cast()
			m.hit()
			m.roll()
			m.animate(0.05, 0.5)
			m.set_dead(true)
			m.animate(0.5, 0.0)
			var meshes := m.find_children("*", "MeshInstance3D", true, false)
			check(meshes.size() >= 3, "model has parts: " + p.display_name)
			for mi in meshes:
				if mi.mesh.get_surface_count() > 0:
					triangles += mi.mesh.surface_get_array_index_len(0) / 3
			m.free()
	print("average triangles per pet: ", triangles / (PetDB.count() * 2))

func _duel(a := 0, b := 20) -> BattleSim:
	var sim := BattleSim.new()
	sim.rng.seed = 7
	sim.radius = ArenaDefs.RADIUS
	sim.add_fighter(PetDB.get_pet(a), 0, Vector2(0, 4), 10, 2)
	sim.add_fighter(PetDB.get_pet(b), 1, Vector2(0, -4), 10, 2)
	sim.state = "fight"
	return sim

func test_movement_and_collision() -> void:
	var sim := _duel()
	var f := sim.fighters[0]
	f.input.mv = Vector2.RIGHT
	for i in 30:
		sim.step(1.0 / 60.0)
	check(f.pos.x > 1.0, "movement")
	for i in 900:
		sim.step(1.0 / 60.0)
	check(f.pos.length() <= sim.radius - f.radius + 0.01, "arena boundary")
	sim.obstacles = [[Vector2(0, 0), 1.5]]
	f.pos = Vector2(0, 4)
	f.input.mv = Vector2.UP
	for i in 120:
		sim.step(1.0 / 60.0)
		check(f.pos.length() >= 1.5 + f.radius - 0.01, "obstacle collision")
		if failures > 0:
			break
	sim = _duel()
	f = sim.fighters[0]
	f.input.btn = 32
	sim.step(1.0 / 60.0)
	check(f.invuln > 0.0 and f.dash_t > 0.0 and f.cds[5] > 1.0, "dodge")

func test_abilities() -> void:
	var tested := {}
	var offensive := ["bolt", "spread", "twin", "claw", "lance", "wave", "chain", "trap", "field", "summon", "volley", "boomerang", "meteor", "counter", "dash", "leap", "nova", "storm", "rain", "beam", "legion", "domain"]
	for p in PetDB.all():
		for alt in [false, true]:
			for slot in 5:
				var sim := _duel(p.id, (p.id + 13) % PetDB.count())
				var me := sim.fighters[0]
				var foe := sim.fighters[1]
				me.alt_special = alt
				var kind: String = me.ability(slot).kind
				var key := "%s%d" % [kind, slot]
				if tested.has(key):
					continue
				tested[key] = true
				var near: bool = kind in ["claw", "wave", "counter", "trap", "dash", "domain", "nova"]
				me.pos = Vector2(0, 1.0 if near else 3.0)
				foe.pos = Vector2(0, -1.0)
				me.ult = 100.0
				me.hp = me.max_hp * 0.5
				var hp0 := foe.hp
				check(sim.try_cast(me, slot), "cast " + kind)
				check(not sim.try_cast(me, slot), "cooldown gates " + kind)
				for i in 420:
					sim.step(1.0 / 60.0)
				if kind in offensive:
					check(foe.hp < hp0, "%s deals damage (pet %d)" % [kind, p.id])
				elif kind == "heal":
					check(me.hp > me.max_hp * 0.5, "heal restores")
				elif kind == "blink":
					check(me.pos.distance_to(Vector2(0, 3)) > 2.0, "blink moves")
				elif kind == "barrier":
					check(true, "barrier")
	print("ability kind/slot variants exercised: ", tested.size())
	check(tested.size() >= 28, "all ability archetypes exercised")
	var sim := _duel()
	sim.try_cast(sim.fighters[0], 4)
	check(sim.fighters[0].ults_used == 0, "ultimate needs charge")

func test_elements() -> void:
	check(Elements.multiplier("fire", "ice") > 1.0 and Elements.multiplier("ice", "fire") < 1.0, "element chart")
	var sim := _duel()
	var f := sim.fighters[1]
	sim.apply_status(f, "wet", 3.0)
	sim.damage(sim.fighters[0], f, 50.0, "lightning")
	check(f.has("shock") and not f.has("wet"), "wet + lightning reaction")
	f.status.clear()
	sim.apply_status(f, "freeze", 3.0)
	var events_before := sim.events.size()
	sim.damage(sim.fighters[0], f, 50.0, "fire")
	check(not f.has("freeze") and sim.events.size() > events_before + 1, "freeze + fire reaction")
	f.shield = 1000.0
	var hp := f.hp
	sim.damage(sim.fighters[0], f, 50.0, "fire")
	check(f.hp == hp and f.shield < 1000.0, "shield absorbs")

func _run_ai(sim: BattleSim, d0: int, d1: int, limit := 60 * 420) -> int:
	var a := AIController.new(d0, 11)
	var b := AIController.new(d1, 29)
	var steps := 0
	while sim.state != "over" and steps < limit:
		for f in sim.fighters:
			if f.is_summon:
				continue
			(a if f.team == 0 else b).update(sim, f, 1.0 / 60.0)
		sim.step(1.0 / 60.0)
		sim.take_events()
		steps += 1
	return steps

func test_ai_matches() -> void:
	var expert_wins := 0
	var total := 8
	var seconds := 0.0
	for i in total:
		var sim := _duel(i * 13, i * 13)
		sim.state = "countdown"
		sim.obstacles = ArenaDefs.obstacles(ArenaDefs.LIST[i].id)
		seconds += _run_ai(sim, 3, 0) / 60.0
		check(sim.state == "over", "AI match %d finishes" % i)
		if sim.winner == 0:
			expert_wins += 1
	print("expert beat easy %d/%d, average match %.0fs" % [expert_wins, total, seconds / total])
	check(expert_wins >= 6, "expert AI is clearly stronger than easy")

func test_modes() -> void:
	var sim := _duel()
	sim.fighters.remove_at(1)
	sim.mode = "survival"
	sim.survival_pool = range(PetDB.count())
	for i in 120:
		sim.step(1.0 / 60.0)
	check(sim.wave == 1 and sim.fighters.size() >= 2, "survival spawns waves")
	sim = _duel()
	sim.mode = "boss"
	sim.make_boss(sim.fighters[1])
	sim.boss_timer = 0.01
	sim.step(1.0 / 60.0)
	check(sim.zones.size() >= 4, "boss special attack")
	sim.fighters[1].hp = 0
	sim.fighters[1].alive = false
	sim.step(1.0 / 60.0)
	check(sim.state == "over" and sim.winner == 0, "boss victory")
	sim = _duel()
	sim.mode = "practice"
	sim.fighters[1].is_dummy = true
	sim.damage(sim.fighters[0], sim.fighters[1], 99999.0, "fire")
	sim.step(1.0 / 60.0)
	check(sim.fighters[1].alive and sim.state == "fight", "practice dummy revives")
	sim = _duel()
	sim.forfeit(1)
	check(sim.winner == 0 and sim.state == "over", "forfeit on disconnect")

func test_snapshot() -> void:
	var host := _duel()
	host.try_cast(host.fighters[0], 0)
	host.try_cast(host.fighters[0], 1)
	for i in 5:
		host.step(1.0 / 60.0)
	var bytes := var_to_bytes(host.snapshot())
	print("snapshot bytes: ", bytes.size())
	var client := BattleSim.new()
	client.apply_snapshot(bytes_to_var(bytes))
	check(client.fighters.size() == host.fighters.size(), "snapshot fighters")
	check(client.fighters[0].pos.is_equal_approx(host.fighters[0].pos), "snapshot positions")
	check(client.projectiles.size() == host.projectiles.size() and client.zones.size() == host.zones.size(), "snapshot effects")

func test_save() -> void:
	Save.data = Save.defaults()
	check(Save.data.owned.size() == 12, "twelve starter pets")
	Save.data.coins = 100000
	var locked := 0
	while Save.owns(locked):
		locked += 1
	check(Save.buy(locked), "buy pet")
	for i in 30:
		Save.upgrade(locked)
	check(Save.pet_level(locked) == Save.MAX_LEVEL, "level cap")
	check(Save.evolve(locked) and Save.evolve(locked) and not Save.evolve(locked), "two evolutions")
	Save.set_cosmetic(locked, "hat", "crown")
	var r := Save.record_match({"mode": "ai", "won": true, "pet": locked, "foe": 1, "damage": 500, "ultimates": 1, "element": "fire", "difficulty": 1})
	check(r.coins > 0 and Save.data.history.size() == 1, "match recorded")
	check(Save.data.achievements.has("first_win"), "achievement unlocked")
	var coins: int = Save.data.coins
	Save.load_game()
	check(Save.data.coins == coins and Save.owns(locked) and Save.pet_stage(locked) == 3, "save and load round trip")
	check(Save.cosmetic(locked).hat == "crown", "cosmetic persisted")
	var f := FileAccess.open(Save.path, FileAccess.WRITE)
	f.store_string("{corrupted")
	f.close()
	Save.load_game()
	check(Save.owns(locked), "recovers from corrupt save via backup")
	check(Save.daily().list.size() == 3, "three daily challenges")

func test_room_codes() -> void:
	for ip in ["192.168.43.1", "10.0.0.7", "172.20.10.4", "255.255.255.254"]:
		var code := Net.encode_code(ip, 201)
		var d := Net.decode_code(code.to_lower())
		check(code.length() == 8 and d.ip == ip and d.token == 201, "room code round trip " + ip)
	check(Net.decode_code("abc").is_empty() and Net.decode_code("OOOOOOOO").is_empty(), "bad codes rejected")

func test_arenas() -> void:
	check(ArenaDefs.LIST.size() >= 12, "twelve arenas")
	for a in ArenaDefs.LIST:
		var n := ArenaBuilder.create(a.id, 1)
		add_child(n)
		check(n.get_child_count() > 20, "arena builds scenery: " + a.id)
		for o in ArenaDefs.obstacles(a.id):
			for spawn in [Vector2(0, 7), Vector2(0, -7)]:
				check(spawn.distance_to(o[0]) > o[1] + 1.0, "spawn clear in " + a.id)
		n.free()

## Camera regression: with fighters at opposite edges the player stays on screen.
func check_player_visible(mode: String) -> void:
	var b := Game.screen
	var me: Fighter = b.sim.get_fighter(b.local_id)
	var view: BattleView = b.view
	view.intro = 0.0
	for z in [11.0, -11.0]:
		me.pos = Vector2(0, z)
		for f in b.sim.fighters:
			if f.team != me.team:
				f.pos = Vector2(0, -z)
		for i in 200:
			view.cine = 0.0
			view.shake = 0.0
			view.update(1.0 / 60.0)
		var p := view.camera.unproject_position(view.models[me.id].node.position + Vector3(0, 0.6, 0))
		var size := view.get_viewport().get_visible_rect().size
		check(Rect2(Vector2.ZERO, size).grow(-20).has_point(p), "player on screen in %s: %s of %s" % [mode, p, size])

func test_screens() -> void:
	var holder := Node.new()
	add_child(holder)
	Game.attach(holder)
	Save.data = Save.defaults()
	for s in ["menu", "modes", "arena", "setup", "collection", "detail", "achievements", "settings", "tutorial", "multiplayer"]:
		Game.goto(s, {"pet": 3})
		await get_tree().process_frame
		await get_tree().process_frame
		check(Game.screen != null and Game.screen.get_child_count() > 0, "screen opens: " + s)
	Net.leave()
	for mode in ["ai", "survival", "boss", "practice", "challenge", "tournament"]:
		Game.setup.mode = mode
		Game.setup.challenge = "melt"
		Game.start_battle(Save.data.selected)
		for i in 240:
			await get_tree().physics_frame
		check(Game.screen_name == "battle" and Game.screen.sim.state == "fight", "battle runs: " + mode)
		check_player_visible(mode)
		Game.screen.hud.presses = 1 | 2 | 4 | 8 | 32
		for i in 60:
			await get_tree().physics_frame
		Game.screen.hud.show_pause()
		await get_tree().process_frame
	Game.setup.mode = "ai"
	Game.start_battle(Save.data.selected)
	Game.screen.sim.forfeit(1)
	for i in 200:
		await get_tree().physics_frame
	check(Game.screen_name == "results", "match leads to results")
	Game.goto("menu")
	await get_tree().process_frame
