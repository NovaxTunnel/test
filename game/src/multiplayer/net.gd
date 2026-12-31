extends Node
## Local Wi-Fi / hotspot 1v1 over ENet. The host is authoritative: clients
## only send inputs and receive snapshots. Autoload "Net".

signal lobby_changed
signal status_changed(text: String)
signal match_starting(config: Dictionary)
signal peer_left
signal rooms_changed

const PORT := 24517
const DISCOVERY_PORT := 24518
const VERSION := 2\nconst MAX_PLAYERS := 8
const ALPHABET := "23456789ABCDEFGHJKLMNPQRSTUVWXYZ"
const FAIR_LEVEL := 10
const FAIR_STAGE := 2

var role := "" # "", "host", "client"
var code := ""
var token := 0
var peer_id := 0 # the opponent
var lobby := {"players": [null, null], "arena": "forest"}
var in_match := false
var remote_loaded := false
var remote_input := {"mv": Vector2.ZERO, "btn": 0}
var remote_presses := 0
var latest_snapshot: Array = []
var snapshot_serial := 0
var event_queue: Array = []
var rooms := {} # code -> {name, ip, seen}
var last_status := ""

var _broadcast: PacketPeerUDP
var _listener: PacketPeerUDP
var _timer := 0.0
var _connect_timeout := 0.0\nvar _join_profile := {}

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

# --- addressing --------------------------------------------------------------------

static func encode_code(ip: String, tok: int) -> String:
	var parts := ip.split(".")
	if parts.size() != 4:
		return ""
	var v := 0
	for p in parts:
		v = (v << 8) | int(p)
	v = (v << 8) | (tok & 255)
	var out := ""
	for i in 8:
		out = ALPHABET[v & 31] + out
		v >>= 5
	return out

## Returns {ip, token} or {} when the code is malformed.
static func decode_code(text: String) -> Dictionary:
	text = text.strip_edges().to_upper()
	if text.length() != 8:
		return {}
	var v := 0
	for c in text:
		var i := ALPHABET.find(c)
		if i < 0:
			return {}
		v = (v << 5) | i
	return {"ip": "%d.%d.%d.%d" % [(v >> 32) & 255, (v >> 24) & 255, (v >> 16) & 255, (v >> 8) & 255], "token": v & 255}

## Picks the Wi-Fi or hotspot address, skipping mobile-data and loopback links.
static func local_ip() -> String:
	var best := ""
	var best_score := -100
	for itf in IP.get_local_interfaces():
		var nm: String = (str(itf.get("name", "")) + " " + str(itf.get("friendly", ""))).to_lower()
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

# --- hosting and joining --------------------------------------------------------------

static func profile(pet_id: int, cosmetic := {}, alt := false) -> Dictionary:
	return {"pet": pet_id, "cos": cosmetic, "alt": alt, "ready": false}

func host(prof: Dictionary, port := PORT) -> bool:
	leave()
	var peer := ENetMultiplayerPeer.new()
	if peer.create_server(port, 1) != OK:
		_status("ساخت اتاق ممکن نشد. شاید اتاق دیگری روی این دستگاه باز است.")
		return false
	multiplayer.multiplayer_peer = peer
	role = "host"
	token = randi() % 256
	code = encode_code(local_ip(), token)
	lobby = {"players": [prof, null], "arena": "forest"}
	_broadcast = PacketPeerUDP.new()
	_broadcast.set_broadcast_enabled(true)
	_status("اتاق ساخته شد. منتظر بازیکن دوم…")
	lobby_changed.emit()
	return true

var _join_profile := {}

func join(text: String, prof: Dictionary, port := PORT) -> bool:
	leave()
	var target := decode_code(text)
	if target.is_empty():
		_status("کد اتاق نادرست است. کد هشت نویسه دارد.")
		return false
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(target.ip, port) != OK:
		_status("اتصال ممکن نشد. وای‌فای را بررسی کنید.")
		return false
	multiplayer.multiplayer_peer = peer
	role = "client"
	code = text.strip_edges().to_upper()
	token = target.token
	_join_profile = prof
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
	in_match = false
	_connect_timeout = 0.0
	lobby = {"players": [null, null], "arena": "forest"}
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
		_status("بازیکن دوم در حال ورود است…")

func _on_connected() -> void:
	peer_id = 1
	_connect_timeout = 0.0
	_hello.rpc_id(1, token, VERSION, _join_profile)

func _on_peer_disconnected(_id: int) -> void:
	if role != "host":
		return
	peer_id = 0
	lobby.players[1] = null
	if lobby.players[0]:
		lobby.players[0].ready = false
	_status("بازیکن دوم اتاق را ترک کرد.")
	lobby_changed.emit()
	peer_left.emit()

func _valid(prof: Variant) -> Dictionary:
	if not prof is Dictionary:
		return profile(0)
	var id := clampi(int(prof.get("pet", 0)), 0, PetDB.count() - 1)
	var cos: Variant = prof.get("cos", {})
	var p := profile(id, cos if cos is Dictionary else {}, bool(prof.get("alt", false)))
	p.ready = bool(prof.get("ready", false))
	return p

@rpc("any_peer", "reliable")
func _hello(tok: int, version: int, prof: Dictionary) -> void:
	if role != "host":
		return
	var id := multiplayer.get_remote_sender_id()
	if tok != token or version != VERSION:
		_rejected.rpc_id(id, "کد اتاق درست نیست." if tok != token else "نسخه‌ی بازی دو گوشی یکسان نیست.")
		return
	peer_id = id
	lobby.players[1] = _valid(prof)
	lobby.players[1].ready = false
	_status("بازیکن دوم پیوست.")
	_sync_lobby()

@rpc("authority", "reliable")
func _rejected(reason: String) -> void:
	_fail(reason)

func _sync_lobby() -> void:
	if role == "host" and peer_id != 0:
		_lobby.rpc_id(peer_id, lobby)
	lobby_changed.emit()

@rpc("authority", "reliable")
func _lobby(state: Dictionary) -> void:
	lobby = state
	_status("به اتاق پیوستی.")
	lobby_changed.emit()

func my_index() -> int:
	return 0 if role == "host" else 1

## Update own selection / readiness from either side.
func set_profile(prof: Dictionary) -> void:
	if role == "host":
		lobby.players[0] = _valid(prof)
		_sync_lobby()
	elif role == "client":
		if lobby.players[1] != null:
			lobby.players[1] = prof
		_profile.rpc_id(1, prof)
		lobby_changed.emit()

@rpc("any_peer", "reliable")
func _profile(prof: Dictionary) -> void:
	if role == "host" and multiplayer.get_remote_sender_id() == peer_id and not in_match and lobby.players[1] != null:
		lobby.players[1] = _valid(prof)
		_sync_lobby()

func set_arena(id: String) -> void:
	if role == "host":
		lobby.arena = id
		_sync_lobby()

func can_start() -> bool:
	var p: Array = lobby.players
	return role == "host" and peer_id != 0 and p[0] != null and p[1] != null and p[0].ready and p[1].ready

func start_match() -> bool:
	if not can_start():
		return false
	var cfg := {"arena": lobby.arena, "players": lobby.players.duplicate(true)}
	_prepare_match()
	_start.rpc_id(peer_id, cfg)
	match_starting.emit(cfg)
	return true

func _prepare_match() -> void:
	in_match = true
	remote_loaded = false
	remote_input = {"mv": Vector2.ZERO, "btn": 0}
	remote_presses = 0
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
			if p:
				p.ready = false
		_sync_lobby()

# --- in-match traffic ------------------------------------------------------------------

func send_loaded() -> void:
	if role == "client":
		_loaded.rpc_id(1)

@rpc("any_peer", "reliable")
func _loaded() -> void:
	if multiplayer.get_remote_sender_id() == peer_id:
		remote_loaded = true

func send_input(mv: Vector2, held: int) -> void:
	if role == "client" and peer_id != 0:
		_input_state.rpc_id(1, mv, held)

@rpc("any_peer", "unreliable_ordered", "call_remote", 1)
func _input_state(mv: Vector2, held: int) -> void:
	if role == "host" and multiplayer.get_remote_sender_id() == peer_id:
		remote_input = {"mv": mv.limit_length(1.0), "btn": held & 1}

func send_press(bits: int) -> void:
	if role == "client" and peer_id != 0:
		_press.rpc_id(1, bits)

@rpc("any_peer", "reliable")
func _press(bits: int) -> void:
	if role == "host" and multiplayer.get_remote_sender_id() == peer_id:
		remote_presses |= bits & 63

func send_snapshot(snap: Array) -> void:
	if role == "host" and peer_id != 0:
		_snapshot.rpc_id(peer_id, snap)

@rpc("authority", "unreliable_ordered", "call_remote", 2)
func _snapshot(snap: Array) -> void:
	latest_snapshot = snap
	snapshot_serial += 1

func send_events(list: Array, final_state: Array = []) -> void:
	if role == "host" and peer_id != 0:
		_events.rpc_id(peer_id, list, final_state)

@rpc("authority", "reliable")
func _events(list: Array, final_state: Array) -> void:
	event_queue.append_array(list)
	if not final_state.is_empty():
		latest_snapshot = final_state
		snapshot_serial += 1

# --- discovery -----------------------------------------------------------------------

func start_discovery() -> void:
	stop_discovery()
	rooms = {}
	_listener = PacketPeerUDP.new()
	if _listener.bind(DISCOVERY_PORT) != OK:
		_listener = null

func stop_discovery() -> void:
	if _listener:
		_listener.close()
		_listener = null

func _process(delta: float) -> void:
	if _connect_timeout > 0.0:
		_connect_timeout -= delta
		if _connect_timeout <= 0.0:
			_fail("میزبان پاسخ نداد. کد و اتصال وای‌فای را بررسی کنید.")
	_timer -= delta
	if _broadcast and role == "host" and peer_id == 0 and _timer <= 0.0:
		_timer = 1.0
		var msg := JSON.stringify({"game": "petarena", "v": VERSION, "code": code}).to_utf8_buffer()
		var ip := local_ip()
		var subnet := ip.substr(0, ip.rfind(".")) + ".255"
		for target in ["255.255.255.255", subnet]:
			if _broadcast.set_dest_address(target, DISCOVERY_PORT) == OK:
				_broadcast.put_packet(msg)
	if _listener:
		var changed := false
		while _listener.get_available_packet_count() > 0:
			var data: Variant = JSON.parse_string(_listener.get_packet().get_string_from_utf8())
			if data is Dictionary and data.get("game") == "petarena" and not decode_code(str(data.get("code", ""))).is_empty():
				changed = changed or not rooms.has(data.code)
				rooms[data.code] = {"seen": Time.get_ticks_msec()}
		for k in rooms.keys():
			if Time.get_ticks_msec() - rooms[k].seen > 3500:
				rooms.erase(k)
				changed = true
		if changed:
			rooms_changed.emit()
