extends Node
## Captures real frames of the running game.
## Run: godot --rendering-method mobile tests/shots.tscn -- <out_dir> <shot names...>

var world: GameWorld
var out := "user://shots"

func wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func snap(shot: String) -> void:
	if world:
		world.hud.clear_toasts()
	await wait(3)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, shot])
	print("shot ", shot, " draws=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		" tris=", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), " t=", Time.get_ticks_msec() / 1000)

func view(pos: Vector3, yaw: float, pitch: float, time: float, weather := 1) -> void:
	world.sky.time = time
	G.settings.weather = weather
	world.sky.snap()
	world.sky.running = false
	world.player.global_position = pos
	world.player.yaw = yaw + PI
	world.camera.yaw = yaw
	world.camera.pitch = pitch
	world.streamer.update_focus(pos, true)
	await wait(2)
	world.camera.snap()

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	var wanted := args.slice(1)
	G.settings.preset = 2
	G.settings.shadows = 2
	G.settings.scale = 1.0
	G.settings.music = 0.0
	for i in 4:
		DirAccess.remove_absolute(G.slot_path(i))
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(1)
	if "loading" in wanted:
		await snap("loading")
	while main.world == null:
		await wait(1)
	world = main.world
	if "menu" in wanted:
		await wait(3)
		await snap("menu")
	if "settings" in wanted:
		world.menus.open("settings")
		await snap("settings")
	world.new_game()
	G.state.messages = ["M1_DESC"]
	if "street" in wanted:
		await view(City.START_POS, -PI / 2.0 + 0.45, -0.1, 10.0)
		await wait(6)
		await snap("street")
	if "cafe" in wanted:
		await view(Vector3(-36, 0, 84.5), PI + 0.12, -0.12, 17.0)
		await wait(3)
		await snap("cafe")
	if "dialog" in wanted:
		await view(Vector3(-37, 0, 87), PI, -0.1, 11.0)
		world.missions.talk()
		await wait(8)
		await snap("dialog")
		world.dialog.skip()
	if "downtown" in wanted:
		await view(Vector3(-63.5, 0, -40), 0.12, 0.2, 16.5)
		await wait(3)
		await snap("downtown")
	if "shops" in wanted:
		await view(Vector3(-93, 0, 74.5), PI - 0.62, -0.02, 10.5)
		await wait(3)
		await snap("shops")
	if "park" in wanted:
		await view(Vector3(0, 0, 256), PI + 0.35, -0.08, 9.0)
		await wait(3)
		await snap("park")
	if "beach" in wanted:
		await view(Vector3(8, 0, 441), PI - 0.5, -0.08, 18.0)
		await wait(3)
		await snap("beach")
	if "industrial" in wanted:
		await view(Vector3(216 - 8, 0, -400), -0.7, 0.05, 14.0, 2)
		await wait(3)
		await snap("industrial")
	if "gas" in wanted:
		var g: Vector3 = City.gas_points()[1]
		await view(g + Vector3(-6, 0, -18), PI + 0.25, -0.1, 20.5)
		await wait(3)
		await snap("gas")
	if "drive" in wanted or "night" in wanted or "rain" in wanted:
		world._set_in_car(true)
	for s in [["drive", 11.0, 1], ["rain", 17.5, 3], ["night", 21.5, 1]]:
		if not s[0] in wanted:
			continue
		var p := Vector3(3.5, 0, -30)
		await view(p, 0.0, -0.16, s[1], s[2])
		world.car.place(p, PI)
		world.car.active = true
		world.camera.yaw = 0.28
		world.camera.snap()
		await wait(8)
		await snap(s[0])
	if "run" in wanted:
		await view(Vector3(3, 0, 250), PI / 2.0, -0.1, 10.0)
		Input.action_press("move_forward")
		Input.action_press("move_left")
		await wait(9)
		await snap("run")
		Input.action_release("move_forward")
		Input.action_release("move_left")
	if "ui" in wanted:
		world.pause()
		await wait(2)
		await snap("pause")
		for n in ["help", "credits", "save"]:
			world.menus.open(n)
			await snap(n)
		world.resume()
		G.state.ach = ["A_FIRST_DRIVE"]
		world.open_phone()
		for tab in ["PHONE_MISSIONS", "PHONE_CARS", "PHONE_ACH"]:
			world.menus._phone(tab)
			await wait(2)
			await snap(tab.to_lower())
		world.resume()
	if "phone" in wanted:
		world.open_phone()
		await wait(4)
		await snap("phone")
		world.resume()
	get_tree().quit()
