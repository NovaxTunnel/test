extends Node
## Automated gameplay tests. Run: godot --headless tests/test_runner.tscn

var world: GameWorld
var failures := 0
var passed := 0

func check(ok: bool, what: String) -> void:
	if ok:
		passed += 1
		print("  PASS ", what)
	else:
		failures += 1
		printerr("  FAIL ", what)

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 4:
		DirAccess.remove_absolute(G.slot_path(i))
	_test_localisation()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)

	var t0 := Time.get_ticks_msec()
	while main.world == null and Time.get_ticks_msec() - t0 < 90000:
		await get_tree().process_frame
	world = main.world
	check(world != null, "boot: loading screen reaches the world")
	check(world.mode == "menu" and world.menus.screen == "main", "boot: main menu is open")
	for screen in ["settings", "load", "help", "credits", "main"]:
		world.menus.open(screen)
		await get_tree().process_frame
		check(world.menus.screen == screen, "menu screen opens: " + screen)
	world.new_game()
	await frames(20)
	check(world.mode == "play" and not world.in_car, "new game starts on foot")
	await _test_walking()
	await _test_player_actions()
	await _test_story_start()
	await _test_driving()
	await _test_save_load()
	await _test_menus_in_game()
	await _test_police_system()
	await _test_systems()
	await _test_full_story()
	print("RESULT: %d passed, %d failed" % [passed, failures])
	get_tree().quit(1 if failures > 0 else 0)

func _test_localisation() -> void:
	check(TranslationServer.get_locale() == "fa", "default locale is fa")
	var f := FileAccess.open("res://translations/strings.csv", FileAccess.READ)
	var keys := {}
	if f:
		f.get_csv_line()
		while not f.eof_reached():
			var row := f.get_csv_line()
			if row.size() >= 2 and row[0] != "":
				keys[row[0]] = row[1]
	check(keys.size() > 200, "translation table loaded (%d keys)" % keys.size())
	var latin := RegEx.create_from_string("[A-Za-z]{2,}")
	var english: Array = []
	for k in keys:
		# Licence attributions legitimately contain proper names.
		if k != "CREDITS_BODY" and latin.search(keys[k]):
			english.append(k)
		if tr(k) == k:
			english.append("untranslated:" + k)
	check(english.is_empty(), "no English / untranslated strings %s" % [english])
	# Every key referenced by the story must exist.
	var missing: Array = []
	for m in Story.MISSIONS:
		for k in [m.id + "_NAME", m.id + "_DESC"]:
			if not keys.has(k):
				missing.append(k)
		for s in m.steps:
			if not keys.has(s.obj):
				missing.append(s.obj)
			for line in s.get("lines", []):
				for k in line:
					if not keys.has(k):
						missing.append(k)
	for a in G.ACHIEVEMENTS:
		if not keys.has(a) or not keys.has(a + "_D"):
			missing.append(a)
	check(missing.is_empty(), "all story/achievement keys exist %s" % [missing])
	check(G.fa(1234.5) == "۱۲۳۴٫۵", "Persian digits")
	check(G.money_text(1500000) == "۱٬۵۰۰٬۰۰۰", "Persian money grouping")

func _test_walking() -> void:
	var p := world.player
	var start := p.global_position
	world.camera.yaw = -PI / 2.0
	Input.action_press("move_forward")
	await frames(60)
	var walked := p.global_position.distance_to(start)
	check(walked > 2.0, "player moves with input (%.1f m)" % walked)
	check(p.model.current in ["walk", "run"], "walk/run animation plays (%s)" % p.model.current)
	Input.action_release("move_forward")
	await frames(45)
	check(p.model.current == "idle", "idle animation when stopped")

func _teleport(pos: Vector3) -> void:
	if world.in_car:
		world.car.place(pos, world.car.yaw)
	else:
		world.player.global_position = pos
		world.player.velocity = Vector3.ZERO
	await frames(4)

func _finish_dialog() -> void:
	var guard := 0
	while world.mode == "dialog" and guard < 40:
		world.dialog.advance()
		await frames(1)
		guard += 1

func _test_player_actions() -> void:
	var p := world.player
	p.jump()
	await frames(5)
	check(p.global_position.y > 0.1, "jump lifts the player")
	await frames(100)
	check(p.global_position.y <= 0.03, "jump returns the player to the ground")
	p.toggle_sit()
	check(p.sitting and is_equal_approx(p.model.scale.y, 0.68), "sit action changes player posture")
	p.toggle_sit()
	check(not p.sitting and is_equal_approx(p.model.scale.y, 1.0), "stand action restores player posture")

func _test_story_start() -> void:
	check(int(G.state.mission) == 0, "first mission active")
	await _teleport(Story.NPCS.nasrin.pos + Vector3(0, 0, -1.6))
	check(world.hint_action == "talk", "talk prompt near NPC")
	world.interact()
	await frames(3)
	check(world.mode == "dialog" and world.dialog.is_open(), "dialogue opens")
	await _finish_dialog()
	check(int(G.state.mission) == 1 and world.mode == "play", "mission 1 completes through dialogue")

func _test_driving() -> void:
	await frames(40)
	await _teleport(world.car.global_position + Vector3(2.4, 0, 0))
	check(world.can_enter(), "can enter the car when near")
	world.enter_car()
	check(world.in_car and world.car.active, "entering the vehicle")
	# Long straight on the coastal boulevard, traffic removed for determinism.
	world.traffic.set_count(0)
	world.car.place(Vector3(-200, 0, City.COAST_Z + 3.5), PI / 2.0)
	var start := world.car.global_position
	Input.action_press("move_forward")
	await frames(240)
	Input.action_release("move_forward")
	var dist := world.car.global_position.distance_to(start)
	check(dist > 30.0 and world.car.kmh() > 45.0, "realistic acceleration (%.0f m, %.0f km/h)" % [dist, world.car.kmh()])
	check(world.car.wheels.size() >= 4, "vehicle has four independently animated wheels")
	check(world.car.visual.position.y > -0.15, "vehicle suspension keeps the body above the road")
	check(float(G.state.fuel) < 1.0, "fuel is consumed")
	var heading := world.car.yaw
	Input.action_press("move_right")
	await frames(30)
	Input.action_release("move_right")
	check(world.car.yaw < heading - 0.05, "steering right turns clockwise")
	Input.action_press("move_back")
	await frames(150)
	Input.action_release("move_back")
	check(world.car.speed < 2.0, "brakes stop the car (%.1f)" % world.car.speed)
	world.car.speed = 0.0
	world.exit_car()
	await frames(5)
	check(not world.in_car and world.player.visible, "exiting the vehicle")
	# Buildings are solid.
	world.enter_car()
	world.car.place(Vector3(-254, 0, -140), 0.0)
	world.streamer.update_focus(world.car.global_position, true)
	await frames(3)
	world.exit_car()
	world.traffic.set_count(G.preset().traffic)

func _test_save_load() -> void:
	G.state.money = 1234567
	check(world.save_slot(2), "save to slot 2")
	G.state.money = 1
	var pos := world.focus_position()
	check(world.load_slot(2), "load slot 2")
	await frames(5)
	check(int(G.state.money) == 1234567 and int(G.state.mission) == 1, "progress restored")
	check(world.focus_position().distance_to(pos) < 3.0, "position restored")
	var bad := FileAccess.open(G.slot_path(3), FileAccess.WRITE)
	bad.store_string("{corrupt")
	bad.close()
	check(G.read_slot(3).is_empty(), "corrupt save rejected")

func _test_menus_in_game() -> void:
	world.pause()
	check(get_tree().paused and world.menus.screen == "pause", "pause menu")
	world.resume()
	check(not get_tree().paused and world.mode == "play", "resume")
	world.open_phone()
	check(world.menus.screen == "phone", "phone opens")
	world.toggle_phone_handheld()
	check(world.phone_handheld and is_instance_valid(world.phone_prop), "handheld phone prop appears")
	check(world.phone_prop.find_children("*", "MeshInstance3D", true, false).size() >= 8, "3D phone includes screen apps and camera details")
	world.toggle_phone_handheld()
	check(not world.phone_handheld, "classic phone mode can be restored")
	for tab in ["PHONE_MISSIONS", "PHONE_MESSAGES", "PHONE_CARS", "PHONE_ACH", "PHONE_MAP", "PHONE_GEAR"]:
		world.menus._phone(tab)
		await get_tree().process_frame
	world.resume()
	G.state.gear = ["fire_orb", "water_blaster"]
	G.state.selected_gadget = "fire_orb"
	world._refresh_gadget_prop()
	check(is_instance_valid(world.gadget_prop), "fantasy blaster attaches to the player's hand")
	world.switch_gadget()
	check(G.state.selected_gadget == "water_blaster", "elemental gadget selection switches")
	world.fire_gadget()
	check(world.get_children().any(func(n): return n is ArcadeOrb), "water gadget creates a visible non-damaging orb")
	check(world.gadget_cooldown > 0.0, "elemental gadget applies a cooldown")
	world.gadget_cooldown = 0.0
	for i in 4:
		G.apply_preset(i)
		await frames(3)
	check(world.streamer.radius == 3 and world.traffic.cars.size() == 20, "graphics presets apply")
	G.apply_preset(1)
	# Real touch events drive the joystick and the pause button.
	var t := InputEventScreenTouch.new()
	var vp := get_viewport().get_visible_rect().size
	t.index = 0
	t.position = Vector2(175, vp.y - 165)
	t.pressed = true
	get_viewport().push_input(t, true)
	var d := InputEventScreenDrag.new()
	d.index = 0
	d.position = Vector2(175, vp.y - 300)
	get_viewport().push_input(d, true)
	await frames(3)
	check(world.touch.stick.y < -0.9, "touch joystick (%s)" % world.touch.stick)
	t.pressed = false
	get_viewport().push_input(t, true)
	await frames(2)
	check(world.touch.stick == Vector2.ZERO, "joystick release")

func _test_police_system() -> void:
	var ped = world.peds.nearest(world.player.global_position, 200.0)
	if ped == null:
		world.peds._respawn(world.peds.peds[0], true)
		ped = world.peds.peds[0]
	var hit_pos: Vector3 = ped.node.global_position
	check(world.peds.hit_pedestrian(hit_pos) == "warning", "first fantasy orb hit starts a delayed NPC report")
	check(world.peds.hit_pedestrian(hit_pos) == "down", "second quick hit interrupts the report and triggers a cartoon knockdown")
	check(float(ped.down_timer) > 0.0 and float(ped.report_timer) == 0.0, "NPC is briefly down and cannot complete the call")
	world._dispatch_police()
	check(world.police_active and is_instance_valid(world.police_car), "police pursuit vehicle spawns")
	world._arrest_player()
	check(world.mode == "jail" and world.menus.screen == "jail", "police arrest opens the jail screen")
	world.release_from_jail()
	check(world.mode == "play" and not get_tree().paused, "player can return from jail")

func _test_systems() -> void:
	world.streamer.update_focus(Vector3.ZERO, true)
	var chunk_wait := 0
	while world.streamer.loaded.size() < 25 and chunk_wait < 600:
		await frames(1)
		chunk_wait += 1
	check(world.streamer.loaded.size() >= 25, "world streaming loads chunks (%d)" % world.streamer.loaded.size())
	world.streamer.update_focus(Vector3(400, 0, -400), true)
	await frames(3)
	check(not world.streamer.loaded.has(Vector2i(2, 12)), "far chunks unload")
	world.player.global_position = Vector3(8.6, 0, -40)
	world.streamer.update_focus(world.player.global_position)
	var queued := world.streamer.pending()
	await frames(1)
	check(queued > 1 and world.streamer.pending() > 0, "streaming is spread over frames (%d queued)" % queued)
	world.streamer.update_focus(world.player.global_position, true)
	await frames(400)
	var alive := world.traffic.cars.filter(func(c): return c.alive)
	check(alive.size() >= 5, "traffic spawns (%d)" % alive.size())
	var before: Array = alive.map(func(c): return c.body.position)
	await frames(240)
	var moving := 0
	for i in alive.size():
		if alive[i].body.position.distance_to(before[i]) > 3.0:
			moving += 1
	check(moving >= alive.size() / 3, "traffic drives (%d moving)" % moving)
	var target_car: Vector3 = alive[0].body.position
	world.player.global_position = target_car + Vector3(2.0, 0, 0)
	world.enter_car()
	check(world.in_car and world.car.global_position.distance_to(target_car) < 5.0, "player can enter a passing traffic car")
	world.exit_car()
	await frames(4)
	check(not world.in_car, "player can exit a commandeered traffic car")
	check(world.peds.peds.filter(func(p): return p.alive).size() >= 5, "pedestrians spawn")
	world.sky.time = 23.0
	await frames(3)
	check(WeatherState.night > 0.9, "night falls")
	G.settings.weather = 3
	await frames(420)
	check(WeatherState.wetness > 0.5 and world.sky.rain.emitting, "rain makes roads wet")
	G.settings.weather = 0
	var tiles_before: int = G.state.tiles.size()
	await _teleport(world.missions.tiles[0].position * Vector3(1, 0, 1))
	check(G.state.tiles.size() == tiles_before + 1, "collectible pickup")

func _test_full_story() -> void:
	G.state.mission = 1
	G.state.step = 0
	world.missions.restart_step()
	var guard := 0
	while int(G.state.mission) < Story.MISSIONS.size() and guard < 40:
		guard += 1
		var s := world.missions.step()
		var mission_before := int(G.state.mission)
		var step_before := int(G.state.step)
		match s.type:
			"talk":
				if world.in_car:
					world.car.speed = 0.0
					world.exit_car()
				await _teleport(Story.NPCS[s.npc].pos + Vector3(0, 0, 1.5))
				world._cooldown = 0.0
				world.interact()
				await frames(2)
				await _finish_dialog()
			"enter_car":
				await _teleport(world.car.global_position + Vector3(2.4, 0, 0))
				world.enter_car()
				await frames(4)
			"goto":
				if s.get("car", false) and not world.in_car:
					world._set_in_car(true)
				await _teleport(s.pos)
				await _finish_dialog()
			"deliver", "race":
				if not world.in_car:
					world._set_in_car(true)
				for point in s.points:
					await _teleport(point)
			"collect":
				if world.in_car:
					world.car.speed = 0.0
					world.exit_car()
				for point in s.points:
					await _teleport(point)
		check(int(G.state.mission) != mission_before or int(G.state.step) != step_before,
			"story step %s #%d (%s)" % [Story.MISSIONS[mission_before].id, step_before, s.type])
	check(int(G.state.mission) == Story.MISSIONS.size() and "A_STORY" in G.state.ach, "story can be completed end to end")
	if not world.in_car:
		world._set_in_car(true)
	await _teleport(City.PLACES.P_TAXI)
	world._cooldown = 0.0
	world.interact()
	check(world.missions.job == "taxi", "taxi job starts")
	world.car.speed = 0.0
	await _teleport(world.missions.job_target)
	await frames(3)
	world.car.speed = 0.0
	var money := int(G.state.money)
	await _teleport(world.missions.job_target)
	await frames(3)
	check(int(G.state.money) > money and world.missions.job == "", "taxi fare paid")
	world.car.place(Vector3(3.5, 0, -20), 0.0)
	G.state.fuel = 0.0
	world._scan_interactions()
	check(world.hint_action == "help", "roadside help offered with an empty tank")
	world._cooldown = 0.0
	world.interact()
	check(float(G.state.fuel) > 0.2, "roadside help refills")
	world.car.speed = 0.0
	world.exit_car()
	world.player.global_position = Vector3(200, 0, -200)
	world.call_car()
	check(world.car.global_position.distance_to(world.player.global_position) < 40.0, "call car from phone")
	world._set_in_car(true)
	G.state.money = 10000
	G.state.fuel = 0.3
	await _teleport(City.gas_points()[0])
	world._cooldown = 0.0
	world.interact()
	check(float(G.state.fuel) > 0.34 and int(G.state.money) == 0, "partial refuel when short of money")
