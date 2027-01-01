extends Node
## Screen navigation and match orchestration. Autoload "Game".

const SCREENS := {
	"menu": "res://src/ui/screens/main_menu.gd",
	"modes": "res://src/ui/screens/modes_screen.gd",
	"collection": "res://src/ui/screens/collection_screen.gd",
	"detail": "res://src/ui/screens/detail_screen.gd",
	"setup": "res://src/ui/screens/setup_screen.gd",
	"arena": "res://src/ui/screens/arena_screen.gd",
	"multiplayer": "res://src/ui/screens/multiplayer_screen.gd",
	"lobby": "res://src/ui/screens/lobby_screen.gd",
	"battle": "res://src/core/battle_screen.gd",
	"results": "res://src/ui/screens/results_screen.gd",
	"achievements": "res://src/ui/screens/achievements_screen.gd",
	"settings": "res://src/ui/screens/settings_screen.gd",
	"tutorial": "res://src/ui/screens/tutorial_screen.gd",
}

const CHALLENGES := [
	{"id": "melt", "name": "ذوب یخبندان", "element": "fire", "foe": "ice", "arena": "frozen", "desc": "فقط با پت‌های آتش. حریفان یخی زره‌ی سنگین‌تری دارند."},
	{"id": "ground", "name": "سیم اتصال زمین", "element": "earth", "foe": "lightning", "arena": "desert", "desc": "با پت‌های خاک، تیزپاهای صاعقه را مهار کن."},
	{"id": "tide", "name": "خاموشی آتشفشان", "element": "water", "foe": "fire", "arena": "volcano", "desc": "با پت‌های آب، خشم گدازه را خاموش کن."},
	{"id": "dawn", "name": "سپیده‌دم", "element": "light", "foe": "shadow", "arena": "shadow", "desc": "با پت‌های نور وارد سرزمین سایه شو."},
	{"id": "prism", "name": "شکست بلورها", "element": "wind", "foe": "crystal", "arena": "crystal", "desc": "با پت‌های باد، بلورها را در هم بشکن."},
	{"id": "stars", "name": "راز ستارگان", "element": "cosmic", "foe": "mystic", "arena": "cosmic", "desc": "با پت‌های کیهان، استادان راز را شکست بده."},
]

var root: Node
var screen: Node
var screen_name := ""
var args := {}
var setup := {"mode": "ai", "difficulty": 1, "arena": "forest", "challenge": ""}
var tournament := {}
var last_config := {}
var _fade: ColorRect

func is_tv_build() -> bool:
	return OS.has_feature("android_tv")

func performance_quality() -> int:
	return 0 if is_tv_build() else clampi(int(Save.data.settings.quality), 0, 3)

func _ready() -> void:
	var hz := DisplayServer.screen_get_refresh_rate()
	Engine.max_fps = 30 if is_tv_build() else (int(hz) if hz > 30.0 else 60)
	Net.match_starting.connect(_on_net_match)
	Net.peer_left.connect(_on_peer_left)

func apply_fps() -> void:
	if is_tv_build():
		Engine.max_fps = 30
		return
	var cap: int = int(Save.data.settings.fps)
	var hz := DisplayServer.screen_get_refresh_rate()
	Engine.max_fps = cap if cap > 0 else (int(hz) if hz > 30.0 else 60)

func attach(main: Node) -> void:
	root = main
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	_fade = ColorRect.new()
	_fade.color = Color(0.05, 0.03, 0.12, 0.0)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_fade)
	apply_fps()

func goto(name: String, a := {}) -> void:
	if root == null:
		return
	args = a
	if screen:
		screen.queue_free()
		root.remove_child(screen)
	screen_name = name
	screen = load(SCREENS[name]).new()
	screen.name = "Screen"
	root.add_child(screen)
	_fade.color.a = 1.0
	create_tween().tween_property(_fade, "color:a", 0.0, 0.28)
	if name != "battle":
		Audio.music("menu", 11)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and screen and screen.has_method("on_back"):
		screen.on_back()

# --- match builders -------------------------------------------------------------------

func player_entry(pet_id: int) -> Dictionary:
	return {"pet": pet_id, "level": Save.pet_level(pet_id), "stage": Save.pet_stage(pet_id), "cos": Save.cosmetic(pet_id), "alt": Save.cosmetic(pet_id).alt}

func random_pet(element := "", exclude := -1) -> int:
	var pool := []
	for p in PetDB.all():
		if (element == "" or p.element == element) and p.id != exclude:
			pool.append(p.id)
	return pool.pick_random()

func foe_entry(pet_id: int, level: int, difficulty: int) -> Dictionary:
	var lvl := maxi(1, level + [-2, -1, 0, 1][difficulty])
	return {"pet": pet_id, "level": lvl, "stage": 1 + int(lvl >= 7) + int(lvl >= 14), "cos": {}, "alt": randf() < 0.3}

func start_battle(pet_id: int) -> void:
	var mode: String = setup.mode
	var me := player_entry(pet_id)
	var cfg := {"mode": mode, "arena": setup.arena, "difficulty": setup.difficulty, "player": me}
	match mode:
		"ai", "practice":
			cfg["foe"] = foe_entry(random_pet("", pet_id), me.level, setup.difficulty)
		"boss":
			cfg["foe"] = foe_entry(random_pet("", pet_id), me.level, setup.difficulty)
			cfg.foe.stage = 3
		"challenge":
			var c := challenge(setup.challenge)
			cfg.arena = c.arena
			cfg["foe"] = foe_entry(random_pet(c.foe), me.level + 1, setup.difficulty)
		"tournament":
			var bracket := []
			var taken := {pet_id: true}
			while bracket.size() < 3:
				var p := random_pet()
				if not taken.has(p):
					taken[p] = true
					bracket.append(p)
			tournament = {"round": 0, "foes": bracket, "pet": pet_id}
			_tournament_config(cfg)
	last_config = cfg
	goto("battle", cfg)

func _tournament_config(cfg: Dictionary) -> void:
	var r: int = tournament.round
	var diff := clampi(int(setup.difficulty) + r - 1, 0, 3)
	cfg["foe"] = foe_entry(tournament.foes[r], cfg.player.level + r, diff)
	cfg.difficulty = diff
	cfg.arena = ArenaDefs.LIST[(ArenaDefs.LIST.size() - 3 + r + tournament.foes[0]) % ArenaDefs.LIST.size()].id
	cfg["tround"] = r

func next_tournament_round() -> void:
	tournament.round += 1
	var cfg: Dictionary = last_config.duplicate(true)
	_tournament_config(cfg)
	last_config = cfg
	goto("battle", cfg)

func rematch() -> void:
	if last_config.get("mode") == "tournament":
		start_battle(tournament.pet)
	else:
		goto("battle", last_config)

func challenge(id: String) -> Dictionary:
	for c in CHALLENGES:
		if c.id == id:
			return c
	return CHALLENGES[0]

func _on_net_match(config: Dictionary) -> void:
	var cfg := {
		"mode": Net.role,
		"arena": str(config.get("arena", "forest")),
		"players": config.get("players", []).duplicate(true),
		"difficulty": int(config.get("difficulty", 1)),
		"ai_count": int(config.get("ai_count", 0)),
		"ai_pets": config.get("ai_pets", []).duplicate(true),
		"team_mode": bool(config.get("team_mode", false)),
		"team_colors": config.get("team_colors", [0, 1, 2, 3, 4, 5, 6, 7]).duplicate(true)
	}
	goto("battle", cfg)

func _on_peer_left() -> void:
	if screen_name == "battle" and screen.has_method("on_peer_left"):
		screen.on_peer_left()
	elif screen_name == "lobby" and Net.role != "host":
		goto("multiplayer")
	elif screen_name == "results" and Net.role != "host":
		args["offline"] = true
		if screen.has_method("on_peer_left"):
			screen.on_peer_left()
