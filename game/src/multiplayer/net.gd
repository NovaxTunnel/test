extends Node
## Authoritative LAN/hotspot multiplayer for up to eight human players.
## Autoload "Net"; clients send compact input and host broadcasts snapshots.

signal lobby_changed
signal status_changed(text: String)
signal match_starting(config: Dictionary)
signal peer_left
signal rooms_changed

const PORT := 24517
const DISCOVERY_PORT := 24518
const VERSION := 4
const MAX_PLAYERS := 8
const ROOM_CODE_MIN := 100
const ROOM_CODE_MAX := 999
const FAIR_LEVEL := 10
const FAIR_STAGE := 2

var role := ""
var code := ""
var token := 0
var peer_id := 0
var local_slot := 0
var host_player_count := MAX_PLAYERS
var peer_slots: Dictionary = {}
var lobby: Dictionary = {"players": [], "arena": "forest", "ai_count": 0, "difficulty": 1, "team_mode": false, "team_colors": [0, 1, 2, 3, 4, 5, 6, 7]}
var in_match := false
var loaded_peers: Dictionary = {}
var remote_inputs: Dictionary = {}
var remote_presses: Dictionary = {}
var latest_snapshot: Array = []
var snapshot_serial := 0
var event_queue: Array = []
var rooms := {}
var last_status := ""

var _broadcast: PacketPeerUDP
var _listener: PacketPeerUDP
var _timer := 0.0
var _connect_timeout := 0.0
var _join_profile: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(func(): _fail("اتصال برقرار نشد. هر دو گوشی باید روی یک وای‌فای یا نقطه‌ی اتصال باشند."))
	multiplayer.server_disconnected.connect(func():
		leave()
		_status("ارتباط با میزبان قطع شد.")
		peer_left.emit())

func _status(text: String) -> void:
	last_status = text
	status_changed.emit(text)

static func make_room_code(avoid: Dictionary = {}) -> String:
	# Three-digit codes are salted with the local network address and a random
	# value. Discovery lets a host avoid codes already advertised on this LAN.
	var ip := local_ip()
	var seed_value := hash(ip + ":" + str(randi()) + ":" + str(Time.get_ticks_usec()))
	for attempt in 1000:
		var candidate := str(ROOM_CODE_MIN + posmod(seed_value + attempt * 137, ROOM_CODE_MAX - ROOM_CODE_MIN + 1))
		if not avoid.has(candidate):
			return candidate
	return str(randi_range(ROOM_CODE_MIN, ROOM_CODE_MAX))

static func decode_code(text: String) -> Dictionary:
	return {}

static func local_ip() -> String:
	var best := ""
	var best_score := -100
	for itf in IP.get_local_interfaces():
		var nm := (str(itf.get("name", "")) + " " + str(itf.get("friendly", ""))).to_lower()
		for a in itf.get("addresses", []):
			var ip: String = a
			if ip.count(".") != 3 or ip.begins_with("127.") or ip.begins_with("169.254."):
				continue
			var score := 0
			if ip.begins_with("192.168."):
				score += 30
			elif ip.begins_with("172.") and int(ip.split(".")[1]) >= 16 and int(ip.split(".")[1]) <= 31:
				score += 15
			elif ip.begins_with("10."):
				score += 10
			if nm.contains("wlan") or nm.contains("ap0") or nm.contains("swlan") or nm.contains("wi-fi"):
				score += 40
			if nm.contains("rmnet") or nm.contains("ccmni") or nm.contains("tun") or nm.contains("docker"):
				score -= 60
			if score > best_score:
				best_score = score
				best = ip
	return best if best != "" else "127.0.0.1"

static func profile(pet_id: int, cosmetic := {}, alt := false) -> Dictionary:
	return {"pet": pet_id, "cos": cosmetic, "alt": alt, "ready": false, "team": 0, "level": 1, "stage": 1}

func host(prof: Dictionary, max_players := MAX_PLAYERS, port := PORT) -> bool:
	leave()
	host_player_count = clampi(max_players, 2, MAX_PLAYERS)
	var peer := ENetMultiplayerPeer.new()
	if peer.create_server(port, host_player_count - 1) != OK:
		_status("ساخت اتاق ممکن نشد. بررسی کن اتاق دیگری باز نباشد.")
		return false
	multiplayer.multiplayer_peer = peer
	role = "host"
	local_slot = 0
	token = randi() % 256
	if _listener == null:
		start_discovery()
	code = make_room_code(rooms)
	var roster: Array = []
	roster.resize(host_player_count)
	roster.fill(null)
	roster[0] = _valid(prof)
	lobby = {"players": roster, "arena": "forest", "ai_count": 0, "difficulty": 1, "team_mode": false, "team_colors": [0, 1, 2, 3, 4, 5, 6, 7]}
	_broadcast = PacketPeerUDP.new()
	_broadcast.set_broadcast_enabled(true)
	_status("اتاق ساخته شد؛ کد را برای دوستان بفرست.")
	lobby_changed.emit()
	return true

func join(text: String, prof: Dictionary, port := PORT) -> bool:
	leave()
	var room_code := text.strip_edges()
	var target: Dictionary = rooms.get(room_code, {})
	if room_code.length() != 3 or not room_code.is_valid_int() or target.is_empty():
		_status("کد سه‌حرفی پیدا نشد؛ هر دو گوشی باید روی یک شبکه باشند.")
		return false
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(str(target.get("ip", "")), port) != OK:
		_status("اتصال ممکن نشد؛ وای‌فای یا هات‌اسپات را بررسی کن.")
		return false
	multiplayer.multiplayer_peer = peer
	role = "client"
	code = room_code
	token = int(target.get("token", -1))
	_join_profile = _valid(prof)
	_connect_timeout = 8.0
	_status("در حال اتصال به اتاق…")
	return true

func leave() -> void:
	if multiplayer.multiplayer_peer and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	role = ""
	code = ""
	peer_id = 0
	local_slot = 0
	peer_slots.clear()
	loaded_peers.clear()
	remote_inputs.clear()
	remote_presses.clear()
	in_match = false
	_connect_timeout = 0.0
	lobby = {"players": [], "arena": "forest", "ai_count": 0, "difficulty": 1, "team_mode": false, "team_colors": [0, 1, 2, 3, 4, 5, 6, 7]}
	if _broadcast:
		_broadcast.close()
		_broadcast = null

func _fail(text: String) -> void:
	leave()
	_status(text)
	peer_left.emit()

func _on_peer_connected(id: int) -> void:
	if role == "host":
		peer_id = id
		_status("بازیکن جدید در حال ورود است…")

func _on_connected() -> void:
	peer_id = 1
	_connect_timeout = 0.0
	_hello.rpc_id(1, token, VERSION, _join_profile)

func _on_peer_disconnected(id: int) -> void:
	if role != "host":
		return
	var slot := int(peer_slots.get(id, -1))
	peer_slots.erase(id)
	loaded_peers.erase(id)
	remote_inputs.erase(slot)
	remote_presses.erase(slot)
	if slot >= 1 and slot < lobby.players.size():
		lobby.players[slot] = null
	for p in lobby.players:
		if p != null:
			p.ready = false
	_sync_lobby()
	_status("بازیکن از اتاق خارج شد.")
	peer_left.emit()

func _valid(prof: Variant) -> Dictionary:
	if not prof is Dictionary:
		return profile(0)
	var id := clampi(int(prof.get("pet", 0)), 0, PetDB.count() - 1)
	var cos: Variant = prof.get("cos", {})
	var p := profile(id, cos if cos is Dictionary else {}, bool(prof.get("alt", false)))
	p.ready = bool(prof.get("ready", false))
	p.team = clampi(int(prof.get("team", 0)), 0, 7)
	p.level = clampi(int(prof.get("level", FAIR_LEVEL)), 1, 20)
	p.stage = clampi(int(prof.get("stage", FAIR_STAGE)), 1, 3)
	return p

@rpc("any_peer", "reliable")
func _hello(tok: int, version: int, prof: Dictionary) -> void:
	if role != "host":
		return
	var sender := multiplayer.get_remote_sender_id()
	if tok != token or version != VERSION:
		_rejected.rpc_id(sender, "کد اتاق یا نسخه‌ی بازی نادرست است.")
		return
	var slot := -1
	for i in range(1, lobby.players.size()):
		if lobby.players[i] == null:
			slot = i
			break
	if slot < 0:
		_rejected.rpc_id(sender, "ظرفیت اتاق تکمیل است.")
		return
	peer_id = sender
	peer_slots[sender] = slot
	lobby.players[slot] = _valid(prof)
	lobby.players[slot].team = slot % 2
	lobby.players[slot].ready = false
	_assigned.rpc_id(sender, slot)
	_status("بازیکن تازه پیوست.")
	_sync_lobby()

@rpc("authority", "reliable")
func _assigned(slot: int) -> void:
	local_slot = clampi(slot, 1, MAX_PLAYERS - 1)

@rpc("authority", "reliable")
func _rejected(reason: String) -> void:
	_fail(reason)

func _sync_lobby() -> void:
	if role == "host":
		for id in multiplayer.get_peers():
			_lobby.rpc_id(id, lobby)
	lobby_changed.emit()

@rpc("authority", "reliable")
func _lobby(state: Dictionary) -> void:
	lobby = state
	_status("به اتاق پیوستی.")
	lobby_changed.emit()

func my_index() -> int:
	return local_slot

func set_profile(prof: Dictionary) -> void:
	var p := _valid(prof)
	if role == "host":
		lobby.players[0] = p
		_sync_lobby()
	elif role == "client":
		if local_slot >= 1 and local_slot < lobby.players.size():
			lobby.players[local_slot] = p
		_profile.rpc_id(1, p)
		lobby_changed.emit()

@rpc("any_peer", "reliable")
func _profile(prof: Dictionary) -> void:
	if role != "host" or in_match:
		return
	var sender := multiplayer.get_remote_sender_id()
	var slot := int(peer_slots.get(sender, -1))
	if slot >= 1 and slot < lobby.players.size():
		var p := _valid(prof)
		lobby.players[slot] = p
		_sync_lobby()

func set_arena(id: String) -> void:
	if role == "host":
		lobby.arena = id
		_sync_lobby()

func set_lobby_option(key: String, value: Variant) -> void:
	if role != "host" or in_match:
		return
	if key in ["team_mode", "team_colors"]:
		lobby[key] = value
		for p in lobby.players:
			if p != null:
				p.ready = false
		_sync_lobby()

func assign_team(slot: int, team: int) -> void:
	if role != "host" or slot < 0 or slot >= lobby.players.size() or lobby.players[slot] == null:
		return
	lobby.players[slot].team = clampi(team, 0, 7)
	lobby.players[slot].ready = false
	_sync_lobby()

func can_start() -> bool:
	if role != "host" or lobby.players.is_empty() or lobby.players[0] == null:
		return false
	var humans := 0
	var teams := {}
	for p in lobby.players:
		if p != null:
			humans += 1
			if not p.ready:
				return false
			teams[int(p.get("team", 0))] = true
	if humans < 2:
		return false
	return teams.size() >= 2 if bool(lobby.team_mode) else true

func start_match() -> bool:
	if not can_start():
		return false
	var cfg := {"arena": lobby.arena, "players": lobby.players.duplicate(true), "ai_count": int(lobby.ai_count), "difficulty": int(lobby.difficulty), "team_mode": bool(lobby.team_mode), "team_colors": lobby.team_colors.duplicate(true), "ai_pets": lobby.get("ai_pets", []).duplicate(true)}
	_prepare_match()
	_start.rpc(cfg)
	match_starting.emit(cfg)
	return true

func _prepare_match() -> void:
	in_match = true
	loaded_peers.clear()
	remote_inputs.clear()
	remote_presses.clear()
	latest_snapshot = []
	event_queue = []

@rpc("authority", "reliable")
func _start(cfg: Dictionary) -> void:
	_prepare_match()
	match_starting.emit(cfg)

func end_match() -> void:
	in_match = false
	if role == "host":
		for p in lobby.players:
			if p != null:
				p.ready = false
		_sync_lobby()

func send_loaded() -> void:
	if role == "client":
		_loaded.rpc_id(1)

@rpc("any_peer", "reliable")
func _loaded() -> void:
	if role == "host":
		loaded_peers[multiplayer.get_remote_sender_id()] = true

func all_loaded() -> bool:
	if role != "host":
		return true
	for id in multiplayer.get_peers():
		if not loaded_peers.get(id, false):
			return false
	return true

func send_input(mv: Vector2, held: int, pressed: int = 0) -> void:
	if role == "client" and peer_id != 0:
		_input_state.rpc_id(1, local_slot, mv, held, pressed)

@rpc("any_peer", "unreliable_ordered", "call_remote", 1)
func _input_state(slot: int, mv: Vector2, held: int, pressed: int) -> void:
	if role == "host" and peer_slots.get(multiplayer.get_remote_sender_id(), -1) == slot:
		remote_inputs[slot] = {"mv": mv.limit_length(1.0), "btn": held & 1, "pressed": pressed & 62}
		remote_presses[slot] = int(remote_presses.get(slot, 0)) | (pressed & 62)

func input_for_slot(slot: int) -> Dictionary:
	return remote_inputs.get(slot, {"mv": Vector2.ZERO, "btn": 0})

func send_press(bits: int) -> void:
	if role == "client" and peer_id != 0:
		_press.rpc_id(1, local_slot, bits)

@rpc("any_peer", "unreliable", "call_remote", 1)
func _press(slot: int, bits: int) -> void:
	if role == "host" and peer_slots.get(multiplayer.get_remote_sender_id(), -1) == slot:
		remote_presses[slot] = int(remote_presses.get(slot, 0)) | (bits & 63)

func take_presses(slot: int) -> int:
	var bits := int(remote_presses.get(slot, 0))
	remote_presses[slot] = 0
	return bits

func send_snapshot(snap: Array) -> void:
	if role == "host":
		_snapshot.rpc(snap)

@rpc("authority", "unreliable_ordered", "call_remote", 2)
func _snapshot(snap: Array) -> void:
	latest_snapshot = snap
	snapshot_serial += 1

func send_events(list: Array, final_state: Array = []) -> void:
	if role == "host":
		_events.rpc(list, final_state)

@rpc("authority", "reliable", "call_remote", 3)
func _events(list: Array, final_state: Array) -> void:
	event_queue.append_array(list)
	if not final_state.is_empty():
		latest_snapshot = final_state
		snapshot_serial += 1

func start_discovery() -> void:
	stop_discovery()
	rooms = {}
	_listener = PacketPeerUDP.new()
	# Android needs the receive socket to accept broadcast datagrams as well.
	_listener.set_broadcast_enabled(true)
	var err := _listener.bind(DISCOVERY_PORT, "0.0.0.0")
	if err != OK:
		_listener.close()
		_listener = null
		_status("جست‌وجوی خودکار شبکه در دسترس نیست؛ با کد اتاق می‌توانی دستی وصل شوی.")

func stop_discovery() -> void:
	if _listener:
		_listener.close()
		_listener = null

func _process(delta: float) -> void:
	if _connect_timeout > 0.0:
		_connect_timeout -= delta
		if _connect_timeout <= 0.0:
			_fail("میزبان پاسخ نداد. کد و اتصال وای‌فای را بررسی کن.")
	_timer -= delta
	if _broadcast and role == "host" and peer_slots.size() < host_player_count - 1 and _timer <= 0.0:
		_timer = 1.0
		var msg := JSON.stringify({"game": "petarena", "v": VERSION, "code": code, "token": token}).to_utf8_buffer()
		var ip := local_ip()
		if ip != "127.0.0.1":
			var subnet := ip.substr(0, ip.rfind(".")) + ".255"
			for target in [subnet, "255.255.255.255"]:
				if _broadcast.set_dest_address(target, DISCOVERY_PORT) == OK:
					_broadcast.put_packet(msg)
	if _listener:
		var changed := false
		while _listener.get_available_packet_count() > 0:
			var packet := _listener.get_packet()
			var data: Variant = JSON.parse_string(packet.get_string_from_utf8())
			if data is Dictionary and data.get("game") == "petarena" and int(data.get("v", -1)) == VERSION:
				var room_code := str(data.get("code", "")).strip_edges().to_upper()
				if room_code.length() == 3 and room_code.is_valid_int() and int(data.get("token", -1)) >= 0:
					changed = changed or not rooms.has(room_code)
					rooms[room_code] = {"seen": Time.get_ticks_msec(), "ip": _listener.get_packet_ip(), "token": int(data.get("token", -1))}
		for k in rooms.keys():
			if Time.get_ticks_msec() - rooms[k].seen > 3500:
				rooms.erase(k)
				changed = true
		if changed:
			rooms_changed.emit()
