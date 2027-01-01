extends Node
## Two-process multiplayer test over real ENet sockets.
## godot --headless --path game res://tests/net_test.tscn -- host /tmp/code
## godot --headless --path game res://tests/net_test.tscn -- client /tmp/code

var failures := 0
var who := ""
var code_file := ""

func check(ok: bool, what: String) -> void:
	print("[%s] %s %s" % [who, "ok  " if ok else "FAIL", what])
	if not ok:
		failures += 1

func wait_for(cond: Callable, seconds := 15.0) -> bool:
	var start := Time.get_ticks_msec()
	while not cond.call():
		if Time.get_ticks_msec() - start > seconds * 1000:
			return false
		await get_tree().process_frame
	return true

func sleep(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	who = a[0]
	code_file = a[1]
	Save.path = "user://net_test_%s.json" % who
	Engine.max_fps = 60
	Game.attach(self)
	if who == "host":
		await run_host()
	else:
		await run_client()
	print("[%s] network failures: %d" % [who, failures])
	Net.leave()
	get_tree().quit(1 if failures > 0 else 0)

func run_host() -> void:
	DirAccess.remove_absolute(code_file)
	check(Net.host(Net.profile(5)), "create room")
	var f := FileAccess.open(code_file + ".tmp", FileAccess.WRITE)
	f.store_string(JSON.stringify({"code": Net.code, "ip": Net.local_ip(), "token": Net.token}))
	f.close()
	DirAccess.rename_absolute(code_file + ".tmp", code_file)
	check(await wait_for(func(): return Net.lobby.players[1] != null), "guest joined")
	check(not Net.can_start(), "cannot start before anyone is ready")
	var me: Dictionary = Net.lobby.players[0].duplicate()
	me.ready = true
	Net.set_profile(me)
	check(await wait_for(func(): return Net.lobby.players[1].ready), "guest ready received")
	check(Net.lobby.players[1].pet == 40, "guest pet synchronised")
	check(Net.can_start() and Net.start_match(), "host starts match")
	check(await wait_for(func(): return Game.screen_name == "battle"), "host battle scene")
	var battle := Game.screen
	check(await wait_for(func(): return battle.sim.state == "fight"), "countdown finishes")
	var guest: Fighter = battle.sim.get_fighter(battle.remote_id)
	var x0 := guest.pos.x
	check(await wait_for(func(): return absf(guest.pos.x - x0) > 1.5), "guest input moves guest fighter on host")
	check(await wait_for(func(): return guest.cds[5] > 0.0 or guest.cds[1] > 0.0, 8.0), "guest ability press executed by host")
	await sleep(1.0)
	check(await wait_for(func(): return Game.screen_name != "battle" or battle.sim.state == "over", 20.0), "guest disconnect ends match")
	check(battle.sim.winner == 0 if is_instance_valid(battle) else true, "host wins by forfeit")
	check(await wait_for(func(): return Game.screen_name == "results"), "host reaches results")

func run_client() -> void:
	check(await wait_for(func(): return FileAccess.file_exists(code_file)), "code received")
	var room: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(code_file))
	var code: String = str(room.get("code", ""))
	Net.rooms[code] = {"ip": str(room.get("ip", "127.0.0.1")), "token": int(room.get("token", -1)), "seen": Time.get_ticks_msec()}
	check(Net.join(code, Net.profile(40)), "join room")
	check(await wait_for(func(): return Net.lobby.players.size() > 0 and Net.lobby.players[0] != null), "lobby received")
	check(Net.lobby.players[0].pet == 5, "host pet visible")
	await sleep(0.3)
	var me := Net.profile(40)
	me.ready = true
	Net.set_profile(me)
	check(await wait_for(func(): return Game.screen_name == "battle"), "client battle scene")
	var battle := Game.screen
	check(await wait_for(func(): return battle.sim.state == "fight"), "client receives fight state")
	var f: Fighter = battle.sim.get_fighter(battle.local_id)
	check(f != null and f.pet.id == 40, "client controls own pet")
	var start := f.pos
	# The guest camera is rotated, so the stick is mirrored for them.
	battle.hud.stick_value = Vector2.RIGHT
	battle.hud.presses = 32
	check(await wait_for(func(): return f.pos.distance_to(start) > 1.5), "authoritative position returns to client")
	await sleep(0.4)
	battle.hud.presses = 2
	await sleep(1.0)
	check(battle.view.predicted.distance_to(f.pos) < 2.0, "prediction stays close to server")
	check(battle.sim.fighters.size() >= 2 and Net.snapshot_serial > 30, "snapshot stream")
	# Leave mid-match so the host must handle a disconnect.
