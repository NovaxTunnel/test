class_name GameWorld
extends Node3D
## Wires the systems together and owns the game flow (menu, play, dialog, pause).

var sky := DayNight.new()
var streamer := WorldStreamer.new()
var traffic := Traffic.new()
var peds := Pedestrians.new()
var player := Player.new()
var car := PlayerCar.new()
var missions := MissionSystem.new()
var camera := CameraRig.new()
var hud := Hud.new()
var touch := TouchControls.new()
var dialog := DialogBox.new()
var menus := Menus.new()
var mode := "menu"
var in_car := false
var hint := ""
var hint_action := ""
var _autosave := 90.0
var _cooldown := 0.0
var phone_handheld := false
var phone_prop: Node3D
var gadget_prop: Node3D
var gadget_cooldown := 0.0
var police_car: Node3D
var police_active := false
var police_speed := 8.5
var _adaptive_scale := 0.75
var _perf_bad_frames := 0
var _perf_good_frames := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n in [sky, streamer, traffic, peds, player, car, missions, camera]:
		n.process_mode = Node.PROCESS_MODE_PAUSABLE
	missions.world = self
	add_child(sky)
	add_child(streamer)
	add_child(traffic)
	add_child(peds)
	add_child(player)
	add_child(car)
	# The parked hero vehicle does not need a physics tick until the player enters it.
	car.set_physics_process(false)
	add_child(missions)
	add_child(camera)
	camera.current = true
	var ui := CanvasLayer.new()
	add_child(ui)
	hud.world = self
	menus.world = self
	ui.add_child(hud)
	ui.add_child(touch)
	ui.add_child(dialog)
	ui.add_child(menus)
	touch.pressed.connect(_on_button)
	touch.look.connect(camera.look)
	G.settings_changed.connect(apply_settings)
	apply_settings()
	_apply_safe_area()
	player.global_position = City.START_POS
	car.place(City.CAR_GARAGE_POS, PI)
	streamer.radius = G.preset().radius
	streamer.update_focus(Vector3(-30, 0, 40), true)
	show_main_menu()

func _apply_safe_area() -> void:
	# Keep HUD and touch buttons clear of notches and rounded corners.
	if not OS.has_feature("mobile"):
		return
	var screen := Vector2(DisplayServer.screen_get_size())
	var safe := Rect2(DisplayServer.get_display_safe_area())
	var view := get_viewport().get_visible_rect().size
	var left := safe.position.x / screen.x * view.x
	var right := maxf(0.0, screen.x - safe.end.x) / screen.x * view.x
	for c in [hud, touch]:
		c.offset_left = left
		c.offset_right = -right

func apply_settings() -> void:
	var p: Dictionary = G.preset()
	var vp := get_viewport()
	_adaptive_scale = float(G.settings.scale)
	vp.scaling_3d_scale = _adaptive_scale
	vp.msaa_3d = int(G.settings.msaa) as Viewport.MSAA
	camera.far = maxf(p.far, 1300.0) if int(G.settings.preset) >= 2 else maxf(p.far, 700.0)
	streamer.radius = p.radius
	traffic.set_count(p.traffic)
	peds.set_count(p.peds)
	sky.apply_quality()

# ------------------------------------------------------------------ flow
func show_main_menu() -> void:
	mode = "menu"
	get_tree().paused = false
	camera.cinematic = true
	sky.time = 17.4
	sky.running = false
	sky.auto_weather = 1
	sky.snap()
	Audio.silence_world()
	touch.set_enabled(false)
	hud.visible = false
	dialog.close()
	menus.open("main")

func new_game() -> void:
	G.reset_state()
	_start()
	G.say("N_NEW_MISSION", [tr("M1_NAME")])
	G.say("TUT_1")

func load_slot(slot: int) -> bool:
	if not G.load_game(slot):
		G.say("LOAD_ERROR")
		return false
	_start()
	return true

func _start() -> void:
	var s: Dictionary = G.state
	missions.cancel_job()
	missions.queue_free()
	missions = MissionSystem.new()
	missions.world = self
	missions.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(missions)
	var pos := City.START_POS if s.pos.size() < 3 else Vector3(s.pos[0], s.pos[1], s.pos[2])
	var car_pos := City.CAR_GARAGE_POS if s.car.size() < 3 else Vector3(s.car[0], s.car[1], s.car[2])
	car.place(car_pos, PI if s.car.size() < 3 else float(s.car_yaw))
	car.set_paint(int(s.paint))
	_set_in_car(false)
	player.global_position = pos
	_refresh_gadget_prop()
	player.yaw = PI / 2.0 if s.pos.size() < 3 else float(s.yaw)
	player.velocity = Vector3.ZERO
	if s.get("in_car", false):
		_set_in_car(true)
	sky.time = float(s.time)
	sky.running = true
	sky.snap()
	camera.cinematic = false
	camera.yaw = (car.yaw if in_car else (-PI / 2.0 + 0.25 if s.pos.size() < 3 else player.yaw)) + (PI if in_car or s.pos.size() >= 3 else 0.0)
	camera.pitch = -0.16
	streamer.update_focus(pos, true)
	camera.snap()
	mode = "play"
	menus.close()
	hud.visible = true
	touch.set_enabled(true)
	get_tree().paused = false

func collect_state() -> void:
	var p := focus_position()
	var s: Dictionary = G.state
	s.pos = [player.global_position.x, 0, player.global_position.z] if not in_car else [p.x, 0, p.z]
	s.yaw = player.yaw
	s.car = [car.global_position.x, 0, car.global_position.z]
	s.car_yaw = car.yaw
	s.in_car = in_car
	s.time = sky.time

func save_slot(slot: int) -> bool:
	collect_state()
	var ok := G.save_game(slot)
	G.say("SAVED_OK" if ok else "SAVE_ERROR")
	return ok

func autosave() -> void:
	collect_state()
	G.save_game(0)

func pause() -> void:
	if mode != "play":
		return
	mode = "paused"
	get_tree().paused = true
	touch.set_enabled(false)
	menus.open("pause")

func open_phone() -> void:
	if mode != "play":
		return
	phone_handheld = false
	_refresh_phone_prop()
	mode = "paused"
	get_tree().paused = true
	touch.set_enabled(false)
	menus.open("phone")

func resume() -> void:
	phone_handheld = false
	_refresh_phone_prop()
	_refresh_gadget_prop()
	menus.close()
	get_tree().paused = false
	mode = "play"
	touch.set_enabled(true)

func start_dialog(lines: Array, speaker: Character, done: Callable) -> void:
	mode = "dialog"
	hud.clear_toasts()
	touch.set_enabled(false)
	car.throttle = 0.0
	car.brake = 1.0 if in_car else 0.0
	player.input = Vector2.ZERO
	player.enabled = false
	dialog.play(lines, speaker, func():
		mode = "play"
		touch.set_enabled(true)
		player.enabled = not in_car
		car.brake = 0.0
		done.call())

func dialog_idle() -> bool:
	return mode == "play"

func focus_position() -> Vector3:
	return car.global_position if in_car else player.global_position

func toggle_phone_handheld() -> void:
	phone_handheld = not phone_handheld
	if phone_handheld and is_instance_valid(gadget_prop):
		gadget_prop.queue_free()
		gadget_prop = null
	_refresh_phone_prop()
	if not phone_handheld:
		_refresh_gadget_prop()

func _refresh_phone_prop() -> void:
	if is_instance_valid(phone_prop):
		phone_prop.queue_free()
		phone_prop = null
	if not phone_handheld:
		return
	var holder: Node3D = car.visual if in_car else player.model
	if holder == null:
		return
	phone_prop = Node3D.new()
	phone_prop.name = "HandheldPhone"
	var shell := MeshInstance3D.new()
	var body := BoxMesh.new()
	body.size = Vector3(0.16, 0.27, 0.025)
	var shell_mat := StandardMaterial3D.new()
	shell_mat.albedo_color = Color(0.012, 0.02, 0.03)
	shell_mat.metallic = 0.65
	shell_mat.roughness = 0.22
	body.material = shell_mat
	shell.mesh = body
	phone_prop.add_child(shell)
	var screen := MeshInstance3D.new()
	var glass := BoxMesh.new()
	glass.size = Vector3(0.14, 0.235, 0.004)
	var screen_mat := StandardMaterial3D.new()
	screen_mat.albedo_color = Color(0.025, 0.12, 0.18)
	screen_mat.emission_enabled = true
	screen_mat.emission = Color(0.02, 0.22, 0.28)
	screen_mat.emission_energy_multiplier = 0.65
	glass.material = screen_mat
	screen.mesh = glass
	screen.position.z = 0.015
	phone_prop.add_child(screen)
	# Tiny app tiles make the phone read as a real 3D smart device at gameplay distance.
	var app_colors := [Color(0.08, 0.72, 0.78), Color(0.36, 0.48, 0.96), Color(0.88, 0.42, 0.16), Color(0.28, 0.72, 0.42)]
	for i in app_colors.size():
		var tile := MeshInstance3D.new()
		var tile_mesh := BoxMesh.new()
		tile_mesh.size = Vector3(0.036, 0.036, 0.002)
		var tile_mat := StandardMaterial3D.new()
		tile_mat.albedo_color = app_colors[i]
		tile_mat.emission_enabled = true
		tile_mat.emission = app_colors[i] * 0.32
		tile_mesh.material = tile_mat
		tile.mesh = tile_mesh
		tile.position = Vector3(-0.035 + float(i % 2) * 0.07, 0.035 - float(i / 2) * 0.07, 0.018)
		phone_prop.add_child(tile)
	var speaker := MeshInstance3D.new()
	var speaker_mesh := BoxMesh.new()
	speaker_mesh.size = Vector3(0.035, 0.003, 0.002)
	speaker_mesh.material = shell_mat
	speaker.mesh = speaker_mesh
	speaker.position = Vector3(0, 0.125, 0.018)
	phone_prop.add_child(speaker)
	var camera_dot := MeshInstance3D.new()
	var lens := SphereMesh.new()
	lens.radius = 0.004
	lens.height = 0.008
	var lens_mat := StandardMaterial3D.new()
	lens_mat.albedo_color = Color(0.01, 0.02, 0.03)
	lens.material = lens_mat
	camera_dot.mesh = lens
	camera_dot.position = Vector3(0.04, 0.125, 0.018)
	phone_prop.add_child(camera_dot)
	var camera_bump := MeshInstance3D.new()
	var bump_mesh := BoxMesh.new()
	bump_mesh.size = Vector3(0.052, 0.052, 0.008)
	bump_mesh.material = shell_mat
	camera_bump.mesh = bump_mesh
	camera_bump.position = Vector3(-0.045, 0.105, -0.017)
	phone_prop.add_child(camera_bump)
	for i in 3:
		var rear_lens := MeshInstance3D.new()
		var rear_sphere := SphereMesh.new()
		rear_sphere.radius = 0.012
		rear_sphere.height = 0.024
		var rear_mat := StandardMaterial3D.new()
		rear_mat.albedo_color = Color(0.02, 0.04, 0.08)
		rear_mat.metallic = 0.8
		rear_sphere.material = rear_mat
		rear_lens.mesh = rear_sphere
		rear_lens.position = Vector3(-0.06 + float(i % 2) * 0.025, 0.12 - float(i / 2) * 0.025, -0.022)
		phone_prop.add_child(rear_lens)
	if not in_car and player.model.attach_to_right_hand(phone_prop):
		return
	phone_prop.position = Vector3(0.36, 1.08, 0.18) if not in_car else Vector3(0.38, 0.92, 0.25)
	phone_prop.rotation = Vector3(deg_to_rad(-12), deg_to_rad(8), deg_to_rad(-12))
	holder.add_child(phone_prop)


func _refresh_gadget_prop() -> void:
	if is_instance_valid(gadget_prop):
		gadget_prop.queue_free()
		gadget_prop = null
	if in_car or not player.visible or phone_handheld:
		return
	var owned: Array = G.state.get("gear", [])
	var selected := str(G.state.get("selected_gadget", "fire_orb"))
	if selected not in ["fire_orb", "water_blaster"] or selected not in owned:
		return
	var fire := selected == "fire_orb"
	var tint := Color(1.0, 0.19, 0.025) if fire else Color(0.02, 0.72, 1.0)
	gadget_prop = Node3D.new()
	gadget_prop.name = "FantasyElementalBlaster"
	var body := MeshInstance3D.new()
	var shell := BoxMesh.new()
	shell.size = Vector3(0.105, 0.105, 0.27)
	var shell_mat := StandardMaterial3D.new()
	shell_mat.albedo_color = Color(0.12, 0.15, 0.2) if fire else Color(0.055, 0.19, 0.25)
	shell_mat.metallic = 0.55
	shell_mat.roughness = 0.24
	shell.material = shell_mat
	body.mesh = shell
	gadget_prop.add_child(body)
	var core := MeshInstance3D.new()
	var crystal := SphereMesh.new()
	crystal.radius = 0.052
	crystal.height = 0.104
	var glow := StandardMaterial3D.new()
	glow.albedo_color = tint
	glow.emission_enabled = true
	glow.emission = tint
	glow.emission_energy_multiplier = 2.4
	crystal.material = glow
	core.mesh = crystal
	core.position = Vector3(0, 0.07, -0.035)
	gadget_prop.add_child(core)
	var muzzle := MeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.top_radius = 0.045
	tube.bottom_radius = 0.065
	tube.height = 0.16
	tube.material = glow
	muzzle.mesh = tube
	muzzle.rotation.x = PI / 2.0
	muzzle.position.z = -0.19
	gadget_prop.add_child(muzzle)
	var grip := MeshInstance3D.new()
	var grip_mesh := BoxMesh.new()
	grip_mesh.size = Vector3(0.07, 0.15, 0.075)
	grip_mesh.material = shell_mat
	grip.mesh = grip_mesh
	grip.position = Vector3(0, -0.105, 0.065)
	grip.rotation.x = deg_to_rad(-12)
	gadget_prop.add_child(grip)
	if player.model.attach_to_right_hand(gadget_prop):
		return
	gadget_prop.position = Vector3(0.32, 1.05, 0.15)
	player.model.add_child(gadget_prop)

func on_arcade_orb_hit(kind: String) -> void:
	if kind == "warning":
		hud.toast(tr("NPC_WARNING"))
	elif kind == "down":
		hud.toast(tr("NPC_DOWN"))

func _dispatch_police() -> void:
	if police_active or mode != "play":
		return
	police_active = true
	police_car = Node3D.new()
	police_car.name = "StylizedPoliceCar"
	var model := CarModels.build(0, Color(0.045, 0.07, 0.12), true, false)
	police_car.add_child(model)
	for i in 2:
		var lamp := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.28, 0.12, 0.22)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.1, 0.35, 1.0) if i == 0 else Color(1.0, 0.08, 0.06)
		mat.emission_enabled = true
		mat.emission = mat.albedo_color
		mat.emission_energy_multiplier = 2.5
		mesh.material = mat
		lamp.mesh = mesh
		lamp.position = Vector3(-0.2 + float(i) * 0.4, 1.45, 0.0)
		police_car.add_child(lamp)
	add_child(police_car)
	var target := focus_position()
	police_car.global_position = target + Vector3(18.0, 0.0, 18.0)
	hud.toast(tr("POLICE_DISPATCH"))

func _arrest_player() -> void:
	police_active = false
	if is_instance_valid(police_car):
		police_car.queue_free()
	police_car = null
	if in_car:
		car.speed = 0.0
		_set_in_car(false)
	player.velocity = Vector3.ZERO
	get_tree().paused = true
	mode = "jail"
	touch.set_enabled(false)
	menus.open("jail")

func release_from_jail() -> void:
	get_tree().paused = false
	mode = "play"
	player.global_position = City.START_POS
	player.velocity = Vector3.ZERO
	player.visible = true
	camera.target = player
	camera.car_mode = false
	camera.snap()
	menus.close()
	touch.set_enabled(true)
	hud.toast(tr("JAIL_RELEASE"))

func switch_gadget() -> void:
	var owned: Array = G.state.get("gear", [])
	var available: Array = ["fire_orb", "water_blaster"].filter(func(id): return id in owned)
	if available.is_empty():
		G.say("GADGET_NONE")
		return
	var current := str(G.state.get("selected_gadget", "fire_orb"))
	var index := available.find(current)
	G.state.selected_gadget = available[(index + 1) % available.size()]
	_refresh_gadget_prop()
	G.say("GADGET_SELECTED_FIRE" if G.state.selected_gadget == "fire_orb" else "GADGET_SELECTED_WATER")

func fire_gadget() -> void:
	if mode != "play" or in_car or gadget_cooldown > 0.0:
		return
	var selected := str(G.state.get("selected_gadget", "fire_orb"))
	if selected not in G.state.get("gear", []):
		G.say("GADGET_NONE")
		return
	var fire := selected == "fire_orb"
	var dir := -camera.global_transform.basis.z
	if dir.length() < 0.1:
		dir = -player.global_transform.basis.z
	var orb := ArcadeOrb.new()
	orb.game_world = self
	orb.setup(dir, 19.0 if fire else 34.0, Color(1.0, 0.19, 0.025) if fire else Color(0.02, 0.72, 1.0), 0.25 if fire else 0.13)
	add_child(orb)
	orb.global_position = player.global_position + Vector3(0, 1.28, 0) + dir * 0.58
	gadget_cooldown = 0.72 if fire else 0.28

# ------------------------------------------------------------------ vehicle
func can_enter() -> bool:
	if in_car:
		return false
	return player.global_position.distance_to(car.global_position) < 3.8 or not traffic.nearest_vehicle(player.global_position, 3.8).is_empty()

func _set_in_car(on: bool) -> void:
	in_car = on
	car.active = on
	car.set_physics_process(on)
	player.set_active(not on)
	camera.car_mode = on
	camera.target = car if on else player
	touch.car_mode = on
	if not on:
		car.throttle = 0.0
		car.steer = 0.0
		Audio.layer("engine", 0.0)

func enter_car() -> void:
	if not can_enter():
		return
	if player.global_position.distance_to(car.global_position) >= 3.8:
		var vehicle := traffic.take_vehicle(player.global_position, 3.8)
		if vehicle.is_empty():
			return
		traffic.set_count(int(G.preset().traffic))
		car.active = false
		var borrowed := PlayerCar.new()
		add_child(borrowed)
		borrowed.configure_vehicle(int(vehicle.type), vehicle.color)
		borrowed.place(vehicle.position, float(vehicle.yaw))
		car = borrowed
	if player.sitting:
		player.toggle_sit()
	_set_in_car(true)
	camera.yaw = car.yaw + PI
	Audio.play("door")
	G.unlock("A_FIRST_DRIVE")

func exit_car() -> void:
	if not in_car:
		return
	if absf(car.speed) > 3.0:
		G.say("N_EXIT_FAST")
		return
	car.speed = 0.0
	var side := Vector3(cos(car.yaw), 0, -sin(car.yaw))
	var spot := car.global_position + side * 1.9
	var space := get_world_3d().direct_space_state
	for candidate in [car.global_position + side * 1.9, car.global_position - side * 1.9, car.global_position - car.forward() * 3.4]:
		var q := PhysicsRayQueryParameters3D.create(car.global_position + Vector3(0, 0.8, 0), candidate + Vector3(0, 0.8, 0), 1 | 8)
		if not space.intersect_ray(q):
			spot = candidate
			break
	_set_in_car(false)
	if player.sitting:
		player.toggle_sit()
	player.global_position = spot
	player.yaw = car.yaw
	player.velocity = Vector3.ZERO
	Audio.play("door")

## Brings the hero car to the road nearest to the player (phone service).
func call_car() -> void:
	if in_car:
		return
	var p := player.global_position
	var lx := roundf((p.x + City.HALF) / City.CS) * City.CS - City.HALF
	var lz := minf(roundf((p.z + City.HALF) / City.CS) * City.CS - City.HALF, City.COAST_Z)
	if absf(p.x - lx) < absf(p.z - lz):
		car.place(Vector3(lx + 3.5, 0, p.z), 0.0)
	else:
		car.place(Vector3(p.x, 0, lz + 3.5), PI / 2.0)
	G.say("N_CAR_DELIVERED")

# ------------------------------------------------------------------ interaction
func _scan_interactions() -> void:
	hint = ""
	hint_action = ""
	var p := focus_position()
	var npc := missions.talk_target(p) if not in_car else ""
	if npc != "":
		hint = tr("HINT_TALK") % tr(Story.NPCS[npc].name)
		hint_action = "talk"
		return
	if in_car and float(G.state.fuel) <= 0.0 and not City.gas_points().any(func(g): return p.distance_to(g) < 11.0):
		hint = tr("HINT_HELP")
		hint_action = "help"
		return
	for g in City.gas_points():
		if p.distance_to(g) < 11.0:
			var cost := mini(int((1.0 - float(G.state.fuel)) * 200000.0), maxi(int(G.state.money), 0))
			hint = tr("HINT_REFUEL") % G.money_text(cost)
			hint_action = "fuel"
			return
	if in_car:
		if p.distance_to(City.PLACES.P_GARAGE) < 16.0 or p.distance_to(City.CAR_GARAGE_POS) < 9.0:
			hint = tr("HINT_GARAGE")
			hint_action = "paint"
		elif p.distance_to(City.PLACES.P_TAXI) < 10.0 and missions.job == "":
			hint = tr("HINT_TAXI")
			hint_action = "taxi"
		elif p.distance_to(City.PLACES.P_RACE) < 10.0 and missions.job == "" and int(G.state.mission) > 4:
			hint = tr("HINT_RACE")
			hint_action = "race"
		return
	if p.distance_to(City.PLACES.P_HOME) < 8.0:
		hint = tr("HINT_HOME")
		hint_action = "home"
	elif p.distance_to(Vector3(-33, 0, 91)) < 3.5:
		hint = tr("HINT_CAFE")
		hint_action = "cafe"
	elif p.distance_to(City.PLACES.P_SHOP) < 4.0 or p.distance_to(Vector3(-36 + 144, 0, 80)) < 4.0:
		hint = tr("HINT_SHOP")
		hint_action = "shop"
	elif can_enter():
		hint = tr("HINT_ENTER")
	else:
		var ped = peds.nearest(p, 2.2)
		if ped != null:
			hint = tr("HINT_TALK") % tr("NAME_CITIZEN")
			hint_action = "ped"

func interact() -> void:
	if mode != "play" or _cooldown > 0.0:
		return
	_cooldown = 0.5
	_scan_interactions()
	match hint_action:
		"talk":
			missions.talk()
		"fuel":
			if not in_car:
				G.say("N_NEED_CAR")
			else:
				# Buy as much as the wallet allows.
				var litres := 1.0 - float(G.state.fuel)
				var cost := int(litres * 200000.0)
				if int(G.state.money) <= 0:
					G.say("N_NO_MONEY")
				else:
					var paid := mini(cost, int(G.state.money))
					G.add_money(-paid)
					G.state.fuel = 1.0 if paid == cost else float(G.state.fuel) + paid / 200000.0
					G.say("N_REFUELED")
		"help":
			G.add_money(-mini(50000, int(G.state.money)))
			G.state.fuel = 0.25
			G.say("N_HELP")
		"paint":
			if G.spend(150000):
				G.state.paint = int(G.state.paint) + 1
				car.set_paint(int(G.state.paint))
				G.say("N_PAINTED")
		"taxi":
			missions.start_taxi()
		"race":
			missions.start_race()
		"home":
			sky.time = fposmod(sky.time + 8.0, 24.0)
			sky.snap()
			G.say("N_RESTED")
			autosave()
		"cafe":
			autosave()
			G.say("SAVED_OK")
		"shop":
			if G.spend(20000):
				G.say("N_ENERGY")
		"ped":
			var ped = peds.nearest(focus_position(), 2.4)
			if ped != null:
				hud.speech(tr("NAME_CITIZEN"), tr(peds.chat(ped, player.global_position)))

func _on_button(id: String) -> void:
	match id:
		"pause": pause()
		"phone": open_phone()
		"shoot": fire_gadget()
		"switch": switch_gadget()
		"camera":
			camera.yaw = (car.yaw if in_car else player.yaw) + PI
			camera.snap()
		"jump": player.jump()
		"sit": player.toggle_sit()
		"interact": interact()
		"enter": enter_car()
		"exit": exit_car()
		"horn": Audio.play("horn")
		"lights": car.lights_forced = not car.lights_forced

# ------------------------------------------------------------------ loop
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		interact()
	elif event.is_action_pressed("jump"):
		player.jump()
	elif event.is_action_pressed("sit"):
		player.toggle_sit()
	elif event.is_action_pressed("enter_vehicle"):
		if in_car:
			exit_car()
		else:
			enter_car()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F:
		fire_gadget()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_G:
		switch_gadget()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_V:
		camera.yaw = (car.yaw if in_car else player.yaw) + PI
		camera.snap()
	elif event.is_action_pressed("ui_cancel"):
		if mode == "play":
			pause()
		elif mode == "paused":
			resume()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if mode == "play":
			pause()
		elif mode == "paused":
			resume()
	elif what == NOTIFICATION_APPLICATION_PAUSED and mode != "menu":
		autosave()

func _process(delta: float) -> void:
	# Adaptive 3D resolution: preserve full configured quality when the device can
	# hold 60 FPS, then lower only internal render resolution during sustained load.
	if bool(G.settings.smooth) and mode == "play":
		if delta > 0.019:
			_perf_bad_frames += 1
			_perf_good_frames = 0
		elif delta < 0.0145:
			_perf_good_frames += 1
			_perf_bad_frames = 0
		else:
			_perf_bad_frames = maxi(0, _perf_bad_frames - 1)
			_perf_good_frames = 0
		if _perf_bad_frames >= 8:
			_adaptive_scale = maxf(maxf(0.65, float(G.settings.scale) - 0.12), _adaptive_scale - 0.025)
			get_viewport().scaling_3d_scale = _adaptive_scale
			_perf_bad_frames = 0
		elif _perf_good_frames >= 180 and _adaptive_scale < float(G.settings.scale):
			_adaptive_scale = minf(float(G.settings.scale), _adaptive_scale + 0.0125)
			get_viewport().scaling_3d_scale = _adaptive_scale
			_perf_good_frames = 0
	var focus := focus_position() if mode != "menu" else Vector3(-30, 0, 40)
	sky.follow = camera.global_position
	streamer.focus = focus
	traffic.focus = focus
	peds.focus = focus
	traffic.obstacles.clear()
	if mode == "menu":
		return
	traffic.obstacles.append(car.global_position)
	if not in_car:
		traffic.obstacles.append(player.global_position)
	peds.threat = car.global_position if in_car and absf(car.speed) > 4.0 else null
	if get_tree().paused:
		return
	if peds.consume_police_call():
		_dispatch_police()
	if police_active and is_instance_valid(police_car):
		var chase_target := focus_position()
		var chase_dir := chase_target - police_car.global_position
		chase_dir.y = 0.0
		var chase_distance := chase_dir.length()
		if chase_distance < 3.2:
			_arrest_player()
			return
		if chase_distance > 0.1:
			var desired_yaw := atan2(chase_dir.x, chase_dir.z)
			police_car.rotation.y = lerp_angle(police_car.rotation.y, desired_yaw, minf(1.0, delta * 3.2))
			police_car.global_position += chase_dir.normalized() * minf(police_speed * delta, chase_distance - 2.6)
	_cooldown = maxf(0.0, _cooldown - delta)
	gadget_cooldown = maxf(0.0, gadget_cooldown - delta)
	var move := touch.stick
	var key := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if key.length() > 0.1:
		move = key
	if mode == "play":
		if in_car:
			car.throttle = maxf(1.0 if touch.held("gas") else 0.0, maxf(0.0, -key.y))
			car.brake = maxf(1.0 if touch.held("brake") else 0.0, maxf(0.0, key.y))
			car.steer = move.x
			car.handbrake = touch.held("handbrake") or Input.is_action_pressed("handbrake")
		else:
			player.input = move
			player.sprint = Input.is_action_pressed("sprint") or touch.held("sprint")
			player.camera_yaw = camera.yaw
	missions.update(delta, focus_position(), in_car)
	_scan_interactions()
	var night := WeatherState.night
	Audio.layer("city", 0.22 if in_car else 0.35)
	Audio.layer("birds", 0.25 * (1.0 - night) * (1.0 - sky.rain_level))
	Audio.layer("rain", sky.rain_level * (0.3 if in_car else 0.6))
	Audio.layer("sea", clampf((focus.z - 250.0) / 200.0, 0.0, 0.6))
	Audio.layer("music", 0.25)
	_autosave -= delta
	if _autosave <= 0.0 and mode == "play":
		_autosave = 90.0
		autosave()
