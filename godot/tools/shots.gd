extends Node
## اسکرین‌شات خودکار با رندر واقعی: xvfb-run godot --path godot --rendering-driver opengl3 res://tools/shots.tscn -- <out_dir>

var out := "/tmp/shots"

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0]
	DirAccess.make_dir_recursive_absolute(out)
	var backup := SaveData.data.duplicate(true)
	SaveData.data.settings.quality = "high"
	SaveData.data.settings.fps = 120
	App.apply_settings()
	await shot_screen("menu", {}, "menu")
	await shot_screen("worlds", {}, "worlds")
	await shot_screen("levels", {"world": 0}, "levels")
	await shot_screen("story", {"lines": Story.PROLOGUE, "world": 4}, "story")
	for spec: Array in [["w01_l05", 0.3, "game_w1"], ["w02_l08", 0.45, "game_w2"], ["w03_l07", 0.4, "game_w3"], ["w04_l10", 0.5, "game_w4"], ["w06_l09", 0.35, "game_w6"], ["w08_l04", 0.55, "game_w8"], ["w07_l20", -1.0, "boss_w7"]]:
		await shot_game(spec[0], spec[1], spec[2])
	await shot_screen("upgrades", {}, "upgrades")
	await shot_screen("shop", {}, "shop")
	await shot_screen("settings", {}, "settings")
	await shot_screen("records", {"tab": 2}, "journal")
	await shot_screen("controls", {}, "controls")
	await shot_overlay("complete")
	await shot_overlay("pause")
	SaveData.data = backup
	get_tree().quit()

func save(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_jpg("%s/%s.jpg" % [out, name], 0.86)
	print(name, " draw_calls=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " objects=", Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), " vram_mb=%.1f" % (Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0))

func shot_screen(screen: String, params: Dictionary, name: String) -> void:
	var n: Node = (load(App.SCREENS[screen]) as PackedScene).instantiate()
	n.set_meta("params", params)
	get_tree().root.add_child.call_deferred(n)
	App._fade.color.a = 0.0
	for i in 45:
		await get_tree().process_frame
	await save(name)
	n.queue_free()
	await get_tree().process_frame

func shot_game(id: String, where: float, name: String) -> void:
	var g := (load(App.SCREENS.game) as PackedScene).instantiate() as Game
	g.set_meta("params", {"id": id})
	get_tree().root.add_child.call_deferred(g)
	App._fade.color.a = 0.0
	await get_tree().process_frame
	await get_tree().process_frame
	var at: Vector2
	if where < 0.0:
		at = g.level.checkpoints[-1] + Vector2(520, 0)
	else:
		var best: Vector2 = g.level.waypoints[int(g.level.waypoints.size() * where)]
		at = best + Vector2(-20, 0)
	g.state = g.motor.spawn(at)
	g.spawn_point = at
	g._prev_pos = at
	g.rig.reset_scarf(at)
	g._cam = at + Vector2(100, -100)
	for i in 75:
		g.bot_input = Motor.RIGHT if i > 68 else 0
		g.invuln = 1.0
		g.rig.blink = 0.0
		await get_tree().physics_frame
	await save(name)
	g.queue_free()
	get_tree().paused = false
	await get_tree().process_frame

func shot_overlay(kind: String) -> void:
	var g := (load(App.SCREENS.game) as PackedScene).instantiate() as Game
	g.set_meta("params", {"id": "w01_l02"})
	get_tree().root.add_child.call_deferred(g)
	for i in 40:
		await get_tree().process_frame
	# دشمنان کنار بازیکن برای بررسی ظاهر
	var n := 0
	for k: String in ["crawler", "wisp", "totem", "hopper", "bat", "guardian"]:
		g.foes.summon(k, g.level.start + Vector2(90 + n * 90, -10 if k != "wisp" and k != "bat" else -100))
		n += 1
	g.invuln = 99.0
	g.slash()
	for i in 6:
		await get_tree().physics_frame
	await save("enemies_" + kind)
	if kind == "complete":
		g.coins = 20
		g.finish()
		await get_tree().create_timer(2.2, true).timeout
	else:
		g.hud.show_pause()
		await get_tree().create_timer(0.3, true).timeout
	await save(kind)
	get_tree().paused = false
	g.queue_free()
	await get_tree().process_frame
