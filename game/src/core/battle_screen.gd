extends Node
## Runs one match: simulation (offline / host) or mirroring (client).

var cfg: Dictionary
var sim: BattleSim
var view: BattleView
var hud: BattleHud
var ais := {} # fighter id -> AIController
var local_id := -1
var remote_id := -1
var is_client := false
var paused := false
var _send_t := 0.0
var _serial := 0
var _pred_vel := Vector2.ZERO
var _done_t := -1.0
var _max_wave := 0
var _finished := false

func _ready() -> void:
	cfg = Game.args
	is_client = cfg.mode == "client"
	sim = BattleSim.new()
	sim.radius = ArenaDefs.RADIUS
	sim.obstacles = ArenaDefs.obstacles(cfg.arena)
	view = BattleView.new()
	add_child(view)
	view.setup(sim, cfg.arena, int(Save.data.settings.quality))
	if cfg.mode in ["host", "client"]:
		_setup_network()
	else:
		_setup_offline()
	view.local_id = local_id
	var me := sim.get_fighter(local_id)
	if me:
		view.predicted = me.pos
		view.focus = view.world(me.pos)
	view.use_prediction = is_client
	hud = BattleHud.new()
	add_child(hud)
	hud.setup(self)
	var arena_index := 0
	for i in ArenaDefs.LIST.size():
		if ArenaDefs.LIST[i].id == cfg.arena:
			arena_index = i
	Audio.music("arena_" + cfg.arena, 20 + arena_index * 5, true)
	if is_client:
		Net.send_loaded()

func _setup_offline() -> void:
	var p: Dictionary = cfg.player
	var me := sim.add_fighter(PetDB.get_pet(p.pet), 0, Vector2(0, 7), p.level, p.stage, p.alt)
	local_id = me.id
	view.cosmetics[me.id] = p.cos
	match cfg.mode:
		"survival":
			sim.mode = "survival"
			sim.wave_wait = 0.5
			sim.survival_pool = range(PetDB.count())
		_:
			var e: Dictionary = cfg.foe
			var foe := sim.add_fighter(PetDB.get_pet(e.pet), 1, Vector2(0, -7), e.level, e.stage, e.alt)
			var diff: int = cfg.difficulty
			# Practice mode is a passive dummy: never attach an AI controller.
			if cfg.mode != "practice":
				ais[foe.id] = AIController.new(diff)
			if diff == 0:
				foe.max_hp *= 0.8
				foe.hp = foe.max_hp
				foe.atk *= 0.75
			if cfg.mode == "boss":
				sim.mode = "boss"
				sim.make_boss(foe)
				sim.rounds_to_win = 1
			elif cfg.mode == "practice":
				sim.mode = "practice"
				foe.is_dummy = true
				ais.erase(foe.id)
			elif cfg.mode == "challenge":
				foe.dfn *= 1.12
				foe.max_hp *= 1.1
				foe.hp = foe.max_hp
				sim.rounds_to_win = 2

func _setup_network() -> void:
	var spawns := [Vector2(0, 7), Vector2(0, -7)]
	for i in 2:
		var p: Dictionary = cfg.players[i]
		var f := sim.add_fighter(PetDB.get_pet(p.pet), i, spawns[i], Net.FAIR_LEVEL, Net.FAIR_STAGE, p.alt)
		view.cosmetics[f.id] = p.cos
		if (i == 0) == (cfg.mode == "host"):
			local_id = f.id
		else:
			remote_id = f.id

func _physics_process(delta: float) -> void:
	if paused or _finished:
		return
	var me := sim.get_fighter(local_id)
	# Survival waves spawn new fighters dynamically; register an AI for every new enemy.
	for f in sim.fighters:
		if f.team == 1 and not f.is_summon and not ais.has(f.id):
			ais[f.id] = AIController.new(int(cfg.get("difficulty", 1)))
	var mv := hud.move_vector()
	if me and me.team == 1:
		mv = -mv # that player's camera is rotated by 180 degrees
	var pressed := hud.take_presses()
	var held := hud.held_bits()
	if is_client:
		_client_step(delta, me, mv, held, pressed)
		return
	if me:
		me.input = {"mv": mv, "btn": held | pressed, "aim": Vector2.ZERO, "target": hud.target_id}
	for id in ais:
		var f := sim.get_fighter(id)
		if f:
			ais[id].update(sim, f, delta)
	if cfg.mode == "host":
		var r := sim.get_fighter(remote_id)
		if r:
			r.input = {"mv": Net.remote_input.mv, "btn": int(Net.remote_input.btn) | Net.remote_presses, "aim": Vector2.ZERO, "target": -1}
			Net.remote_presses = 0
		if not Net.remote_loaded and sim.state == "countdown" and sim.round_no == 1:
			return # wait until the guest has loaded the arena
	sim.step(delta)
	_max_wave = maxi(_max_wave, sim.wave)
	var events := sim.take_events()
	_consume(events)
	if cfg.mode == "host":
		if not events.is_empty():
			Net.send_events(events, sim.snapshot() if sim.state == "over" else [])
		_send_t -= delta
		if _send_t <= 0.0:
			_send_t = 1.0 / 30.0
			Net.send_snapshot(sim.snapshot())
	_check_over(delta)

func _client_step(delta: float, me: Fighter, mv: Vector2, held: int, pressed: int) -> void:
	if pressed != 0:
		Net.send_press(pressed)
	_send_t -= delta
	if _send_t <= 0.0:
		_send_t = 1.0 / 30.0
		Net.send_input(mv, held)
	if Net.snapshot_serial != _serial and not Net.latest_snapshot.is_empty():
		_serial = Net.snapshot_serial
		sim.apply_snapshot(Net.latest_snapshot)
		view.snapshot_age = 0.0
	me = sim.get_fighter(local_id)
	if me:
		# Predict own movement, then ease toward the authoritative position.
		if sim.state == "fight" and me.alive:
			var speed := me.move_speed()
			_pred_vel = _pred_vel.move_toward(mv.limit_length(1.0) * speed, me.accel() * delta)
			view.predicted = BattleSim.resolve_position(view.predicted + _pred_vel * delta, me.radius, sim.obstacles, sim.walls, sim.radius)
		var error := view.predicted.distance_to(me.pos)
		if error > 2.5 or me.dash_t > 0.0 or sim.state != "fight" or not me.alive:
			view.predicted = view.predicted.lerp(me.pos, 0.5 if me.dash_t > 0.0 else 1.0)
		else:
			view.predicted = view.predicted.lerp(me.pos + me.vel * 0.05, 1.0 - exp(-5.0 * delta))
		if mv.length() > 0.15:
			me.facing = mv.normalized()
	var events := Net.event_queue
	Net.event_queue = []
	_consume(events)
	_check_over(delta)

func _consume(events: Array) -> void:
	for ev in events:
		view.handle_event(ev)
		hud.handle_event(ev)

func _check_over(delta: float) -> void:
	if sim.state != "over":
		return
	if _done_t < 0.0:
		_done_t = 2.2
		var me := sim.get_fighter(local_id)
		var won := sim.winner == (me.team if me else 0)
		if cfg.mode == "survival":
			won = _max_wave > 5
		for id in view.models:
			var f := sim.get_fighter(id)
			if f and f.alive and f.team == sim.winner:
				view.models[id].node.victory = true
		Audio.ui("win" if won else "lose")
		hud.banner("پیروزی!" if won else "شکست", 2.2)
	_done_t -= delta
	if _done_t <= 0.0:
		_finish()

func _finish() -> void:
	if _finished:
		return
	_finished = true
	var me := sim.get_fighter(local_id)
	var team := me.team if me else 0
	var won := sim.winner == team
	var foe := -1
	for f in sim.fighters:
		if f.team != team and not f.is_summon:
			foe = f.pet.id
	var pet_id: int = me.pet.id if me else 0
	if cfg.mode == "survival":
		won = _max_wave > 5
	var champion: bool = cfg.mode == "tournament" and won and int(cfg.get("tround", 0)) >= 2
	var result := {"mode": cfg.mode, "won": won, "pet": pet_id, "foe": foe, "element": PetDB.get_pet(pet_id).element,
		"damage": int(me.damage_done) if me else 0, "ultimates": me.ults_used if me else 0, "wave": _max_wave,
		"difficulty": cfg.difficulty, "champion": champion, "score": sim.score.duplicate(), "team": team}
	if cfg.mode != "practice":
		result.merge(Save.record_match(result))
	if cfg.mode in ["host", "client"]:
		Net.end_match()
	result["tround"] = int(cfg.get("tround", 0))
	Game.goto("results", result)

func toggle_pause() -> void:
	if cfg.mode in ["host", "client"]:
		return # a networked match cannot be frozen
	paused = not paused
	view.process_mode = Node.PROCESS_MODE_DISABLED if paused else Node.PROCESS_MODE_INHERIT
func quit_match() -> void:
	if cfg.mode in ["host", "client"]:
		Net.leave()
		Game.goto("multiplayer")
	else:
		Game.goto("menu")

func on_back() -> void:
	hud.show_pause()

func on_peer_left() -> void:
	if cfg.mode == "host":
		if sim.state != "over":
			sim.forfeit(1)
			hud.banner("حریف از بازی خارج شد", 2.0)
	elif sim.state != "over":
		_finished = true
		hud.disconnected(Net.last_status)

func _process(delta: float) -> void:
	if not paused:
		view.update(delta)
	hud.refresh(delta)
