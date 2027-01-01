extends Node
## Host simulates all fighters; remote peers only send inputs and render snapshots.

var cfg: Dictionary
var sim: BattleSim
var view: BattleView
var hud: BattleHud
var ais := {}
var local_id := -1
var local_slot := 0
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
	local_slot = Net.local_slot if is_client else 0
	sim = BattleSim.new()
	sim.radius = ArenaDefs.RADIUS
	sim.obstacles = ArenaDefs.obstacles(cfg.arena)
	view = BattleView.new()
	add_child(view)
	view.setup(sim, cfg.arena, clampi(int(Save.data.settings.quality), 0, 3))
	if cfg.mode in ["host", "client"]:
		view.team_colors = cfg.get("team_colors", [0, 1, 2, 3, 4, 5, 6, 7])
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
	var roster: Array = cfg.get("players", [])
	var count := maxi(2, roster.size())
	var team_mode := bool(cfg.get("team_mode", false))
	var team_ids: Array[int] = []
	for slot_index in roster.size():
		var p: Variant = roster[slot_index]
		if p is Dictionary:
			var tid := int(p.get("team", 0)) if team_mode else slot_index
			if not team_ids.has(tid):
				team_ids.append(tid)
	team_ids.sort()
	for slot in count:
		var p: Variant = roster[slot]
		if p == null or not p is Dictionary:
			continue
		var team := int(p.get("team", slot)) if team_mode else slot
		var team_rank := team_ids.find(team)
		var member_index := 0
		var member_count := 0
		for j in count:
			var other: Variant = roster[j]
			if other is Dictionary:
				var other_team := int(other.get("team", j)) if team_mode else j
				if other_team == team:
					if j < slot:
						member_index += 1
					member_count += 1
		var angle := TAU * float(maxi(0, team_rank)) / float(maxi(1, team_ids.size())) - PI / 2.0
		var center := Vector2(cos(angle), sin(angle)) * 6.8
		var side := Vector2(-sin(angle), cos(angle))
		var spawn := center + side * (float(member_index) - float(member_count - 1) * 0.5) * 1.45
		var f := sim.add_fighter(PetDB.get_pet(int(p.pet)), team, spawn, int(p.get("level", Net.FAIR_LEVEL)), int(p.get("stage", Net.FAIR_STAGE)), bool(p.get("alt", false)))
		while sim.score.size() <= team:
			sim.score.append(0)
		f.set_meta("lobby_slot", slot)
		view.cosmetics[f.id] = p.get("cos", {})
		if slot == local_slot:
			local_id = f.id
		elif remote_id < 0:
			# First non-local human is the remote fighter reference.
			remote_id = f.id


func _physics_process(delta: float) -> void:
	if paused or _finished:
		return
	var me := sim.get_fighter(local_id)
	var mv := hud.move_vector()
	if me and me.team != 0:
		mv = -mv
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
		for slot in range(1, cfg.get("players", []).size()):
			var prof: Variant = cfg.players[slot]
			if prof == null:
				continue
			var f := _fighter_for_slot(slot)
			if f == null:
				continue
			var inp := Net.input_for_slot(slot)
			f.input = {"mv": inp.mv, "btn": int(inp.btn) | Net.take_presses(slot), "aim": Vector2.ZERO, "target": -1}
		if not Net.all_loaded() and sim.state == "countdown" and sim.round_no == 1:
			return
	sim.step(delta)
	_max_wave = maxi(_max_wave, sim.wave)
	var events := sim.take_events()
	_consume(events)
	if cfg.mode == "host":
		if not events.is_empty():
			Net.send_events(events, sim.snapshot() if sim.state == "over" else [])
		_send_t -= delta
		if _send_t <= 0.0:
			_send_t = 1.0 / 60.0
			Net.send_snapshot(sim.snapshot())
	_check_over(delta)

func _fighter_for_slot(slot: int) -> Fighter:
	var roster: Array = cfg.get("players", [])
	if slot >= roster.size() or roster[slot] == null:
		return null
	for f in sim.fighters:
		if not f.is_summon and f.pet.id == int(roster[slot].pet) and f.get_meta("lobby_slot", -1) == slot:
			return f
	return null

func _client_step(delta: float, me: Fighter, mv: Vector2, held: int, pressed: int) -> void:
	Net.send_input(mv, held, pressed)
	if Net.snapshot_serial != _serial and not Net.latest_snapshot.is_empty():
		_serial = Net.snapshot_serial
		sim.apply_snapshot(Net.latest_snapshot)
		view.snapshot_age = 0.0
	me = sim.get_fighter(local_id)
	if me:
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
		return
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
		# End the match only when no connected player remains on the opposing team.
		var opposing_peer_remains := false
		var roster: Array = cfg.get("players", [])
		for slot_value in Net.peer_slots.values():
			var slot := int(slot_value)
			if slot >= 0 and slot < roster.size() and roster[slot] != null:
				var p: Dictionary = roster[slot]
				var team := int(p.get("team", slot)) if bool(cfg.get("team_mode", false)) else slot
				if team != 0:
					opposing_peer_remains = true
					break
		if not opposing_peer_remains and sim.state != "over":
			sim.forfeit(1)
			hud.banner("حریف از بازی خارج شد؛ پیروزی شما ثبت شد", 2.0)
		else:
			hud.banner("یک بازیکن از بازی خارج شد", 2.0)
	elif sim.state != "over":
		_finished = true
		hud.disconnected(Net.last_status)

func _process(delta: float) -> void:
	if not paused:
		view.update(delta)
	hud.refresh(delta)
