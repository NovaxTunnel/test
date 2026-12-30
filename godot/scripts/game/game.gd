class_name Game
extends Node2D
## هماهنگ‌کننده‌ی یک مرحله: فیزیک گام‌ثابت، توانایی‌ها، برخوردها، دوربین و نور.

const AMBIENT_LIGHT := [
	Color(0.9, 0.95, 0.95), Color(1.0, 0.93, 0.86), Color(0.88, 0.93, 1.0), Color(1.0, 0.86, 0.82), Color(0.82, 0.82, 0.93),
	Color(0.66, 0.64, 0.86), Color(0.82, 0.7, 0.84), Color(1.0, 0.98, 0.98), Color(0.9, 0.88, 0.82), Color(0.84, 0.8, 0.98),
]
const FOG := [
	Color(0.55, 0.85, 0.78, 0.34), Color(0.9, 0.7, 0.45, 0.2), Color(0.8, 0.9, 1.0, 0.28), Color(0.9, 0.3, 0.12, 0.22), Color(0.55, 0.55, 0.75, 0.3),
	Color(0.35, 0.25, 0.7, 0.34), Color(0.6, 0.15, 0.35, 0.26), Color(0.95, 0.95, 1.0, 0.24), Color(0.7, 0.68, 0.55, 0.26), Color(0.5, 0.35, 0.9, 0.24),
]
const FOG_SHADER := """
shader_type canvas_item;
uniform sampler2D noise : repeat_enable, filter_linear;
uniform vec4 tint : source_color;
uniform float scroll = 0.0;
void fragment() {
	float h = smoothstep(0.45, 1.0, UV.y);
	float n = texture(noise, UV * vec2(1.6, 1.0) + vec2(scroll, 0.0)).r + texture(noise, UV * vec2(1.0, 1.4) - vec2(scroll * 0.6, 0.0)).r;
	COLOR = vec4(tint.rgb, tint.a * h * clamp(n - 0.45, 0.0, 1.0) * 1.4);
}
"""

var level: LevelData
var motor: Motor
var state: MotorState
var foes: Foes
var boss: Boss
var controls: TouchControls
var hud: Hud
var camera: Camera2D
var rig: HeroRig
var actors: Actors
var terrain: Terrain
var fx: FxPool
var weather: Weather
var backdrop: Backdrop
var front: Backdrop
var fog: ColorRect
var player_light: PointLight2D
var lamps: Array[PointLight2D] = []
var modulate_node: CanvasModulate

var world := 0
var time := 0.0
var real_time := 0.0
var coins := 0
var coin_taken := PackedByteArray()
var coin_pos := PackedVector2Array()
var scroll_taken := false
var relic_taken := false
var checkpoint_i := -1
var spawn_point := Vector2.ZERO
var hearts := 3
var max_hearts := 3
var deaths := 0
var invuln := 0.0
var slash_cd := 0.0
var slash_active := 0.0
var shield_t := 0.0
var shield_cd := 0.0
var veil_t := 0.0
var veil_cd := 0.0
var finished := false
var time_limit := 0.0 # فقط در مراحل «چالش زمان»
var timed_out := false
var _prev_pos := Vector2.ZERO
var _cam := Vector2.ZERO
var _shake := 0.0
var _step_acc := 0.0
var _lamp_timer := 0.0
var _npc_said := false
## برای آزمایش خودکار: اگر مقدار داشته باشد جای ورودی لمسی را می‌گیرد.
var bot_input := -1

func _ready() -> void:
	var params: Dictionary = get_meta("params", {"id": "w01_l01"})
	level = LevelData.load_file("res://levels/%s.json" % params.id)
	world = int(level.info.world)
	motor = Motor.new(level, load("res://data/player_physics.tres"))
	motor.max_air_jumps = 1 + SaveData.upgrade("air")
	motor.dash_cooldown_scale = 1.0 - 0.15 * SaveData.upgrade("dash")
	if level.info.kind == "challenge":
		time_limit = float(level.info.par) * 1.15
	max_hearts = 3 + SaveData.upgrade("vitality")
	hearts = max_hearts
	state = motor.spawn(level.start)
	spawn_point = level.start
	_prev_pos = level.start
	foes = Foes.new(level, motor)
	if not level.boss.is_empty():
		var gy := level.exit_pos.y
		boss = Boss.new(level.boss, foes, gy)
	coin_taken.resize(level.coins.size())
	coin_pos = PackedVector2Array(level.coins)
	_build_scene()
	get_viewport().size_changed.connect(_resize)
	App.quality_changed.connect(_apply_quality)
	_apply_quality()
	_resize()
	_cam = level.start + Vector2(200, -100)
	Audio.music("boss" if boss else "w%02d" % (world + 1))
	Audio.ambient(Audio.AMBIENT[world])
	hud.say(level.info.name, 2.5)

func _build_scene() -> void:
	var size := Vector2(level.width, level.height) * 48.0
	var back_layer := CanvasLayer.new()
	back_layer.layer = -10
	add_child(back_layer)
	backdrop = Backdrop.new()
	backdrop.painting = load(App.world_bg_path(world))
	backdrop.level_size = size
	backdrop.layers = [
		[load("res://assets/gfx/sil%d_0.png" % world), 0.18, 0.93, 1.25, Color(1, 1, 1, 0.8)],
		[load("res://assets/gfx/sil%d_1.png" % world), 0.42, 1.08, 1.4, Color.WHITE],
	]
	back_layer.add_child(backdrop)
	modulate_node = CanvasModulate.new()
	modulate_node.color = AMBIENT_LIGHT[world]
	add_child(modulate_node)
	terrain = Terrain.new()
	add_child(terrain)
	terrain.build(level, world)
	actors = Actors.new()
	actors.game = self
	add_child(actors)
	rig = HeroRig.new()
	rig.scarf_color = Color(SaveData.SKINS[SaveData.data.skin].color)
	rig.position = level.start
	rig.reset_scarf(level.start)
	add_child(rig)
	fx = FxPool.new(420)
	add_child(fx)
	var tex := FxPool.soft_texture()
	tex.width = 256
	tex.height = 256
	player_light = PointLight2D.new()
	player_light.texture = tex
	player_light.texture_scale = 2.2
	player_light.color = Color(1.0, 0.86, 0.66)
	player_light.energy = 0.55 if world != 5 else 0.85
	player_light.shadow_filter = PointLight2D.SHADOW_FILTER_PCF5
	player_light.shadow_filter_smooth = 3.0
	player_light.shadow_color = Color(0, 0, 0, 0.45)
	add_child(player_light)
	for i in 4:
		var l := PointLight2D.new()
		l.texture = tex
		l.texture_scale = 1.5
		l.energy = 0.8
		l.color = Color(1.0, 0.72, 0.4)
		add_child(l)
		lamps.append(l)
	camera = Camera2D.new()
	add_child(camera)
	camera.make_current()
	var front_layer := CanvasLayer.new()
	front_layer.layer = 1
	add_child(front_layer)
	front = Backdrop.new()
	front.level_size = size
	front.layers = [[load("res://assets/gfx/fg%d.png" % world), 1.25, 1.14, 1.3, Color(1, 1, 1, 0.92)]]
	front_layer.add_child(front)
	fog = ColorRect.new()
	fog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = FOG_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	var nt := NoiseTexture2D.new()
	nt.width = 256
	nt.height = 256
	nt.seamless = true
	var fn := FastNoiseLite.new()
	fn.frequency = 0.012
	nt.noise = fn
	mat.set_shader_parameter("noise", nt)
	mat.set_shader_parameter("tint", FOG[world])
	fog.material = mat
	front_layer.add_child(fog)
	weather = Weather.new()
	front_layer.add_child(weather)
	weather.setup(world)
	var ui := CanvasLayer.new()
	ui.layer = 10
	add_child(ui)
	controls = TouchControls.new()
	controls.enabled = {"shield": SaveData.upgrade("shield") > 0, "time": SaveData.upgrade("time") > 0}
	ui.add_child(controls)
	hud = Hud.new()
	hud.game = self
	ui.add_child(hud)

func _resize() -> void:
	var v := get_viewport_rect().size
	fog.size = v

func _apply_quality() -> void:
	var t := App.tier
	fx.density = [0.4, 0.75, 1.0][t]
	weather.quality = [0.3, 0.65, 1.0][t]
	fog.visible = t >= 1
	front.visible = t >= 1
	player_light.enabled = t >= 1
	player_light.shadow_enabled = t >= 2
	for l in lamps:
		l.enabled = t >= 1
	modulate_node.color = AMBIENT_LIGHT[world] if t >= 1 else AMBIENT_LIGHT[world].lerp(Color.WHITE, 0.4)

func _input_bits() -> int:
	if bot_input >= 0:
		return bot_input
	var b := 0
	if controls.held("left"): b |= Motor.LEFT
	if controls.held("right"): b |= Motor.RIGHT
	if controls.held("jump"): b |= Motor.JUMP
	if controls.held("slide"): b |= Motor.DOWN
	if controls.just("jump"): b |= Motor.JUMP_PRESS | Motor.JUMP
	if controls.just("dash"): b |= Motor.DASH_PRESS
	if controls.just("slide"): b |= Motor.DOWN
	if controls.just("slash"): slash()
	if controls.just("shield"): use_shield()
	if controls.just("time"): use_veil()
	return b

func _physics_process(delta: float) -> void:
	if finished or hearts <= 0:
		return
	time += delta
	if time_limit > 0.0 and time >= time_limit:
		hearts = 0
		timed_out = true
		_fail()
		return
	invuln = maxf(0.0, invuln - delta)
	slash_cd = maxf(0.0, slash_cd - delta)
	shield_cd = maxf(0.0, shield_cd - delta)
	veil_cd = maxf(0.0, veil_cd - delta)
	shield_t = maxf(0.0, shield_t - delta)
	veil_t = maxf(0.0, veil_t - delta)
	motor.world_time_scale = 0.4 if veil_t > 0.0 else 1.0
	_prev_pos = Vector2(state.x, state.y)
	motor.step(state, _input_bits())
	_events()
	var wdt := delta * motor.world_time_scale
	foes.step(wdt, state)
	if boss:
		boss.step(wdt, Vector2(state.x, state.y - 30.0))
	if state.dead:
		_fall()
		return
	_combat(delta)
	_pickups(delta)

func _events() -> void:
	var e := state.events
	if e == 0:
		if state.on_ground and absf(state.vx) > 120.0 and not state.crouched:
			_step_acc += absf(state.vx) * Motor.STEP
			if _step_acc > 80.0:
				_step_acc = 0.0
				Audio.play("step", randf_range(0.9, 1.15), -9)
				fx.burst(Vector2(state.x, state.y), 2, Color(0.8, 0.75, 0.6, 0.35), 45.0, 0.3, 9.0, -40.0)
		return
	var feet := Vector2(state.x, state.y)
	if e & Motor.EV_JUMP:
		Audio.play("jump", randf_range(0.95, 1.08), -5)
		rig.squash = -0.35
		fx.burst(feet, 8, Color(0.85, 0.8, 0.65, 0.5), 110.0, 0.35, 12.0, 100.0)
	if e & Motor.EV_DOUBLE:
		Audio.play("double", 1.0, -5)
		for i in 16:
			var a := TAU * i / 16.0
			fx.emit(feet, Vector2(cos(a) * 190.0, sin(a) * 50.0), 0.35, 10.0, Color(0.5, 0.9, 1.0))
	if e & Motor.EV_WALLJUMP:
		Audio.play("walljump", 1.0, -5)
		fx.burst(feet + Vector2(state.wall * 16, -30), 10, Color(0.9, 0.85, 0.7, 0.6), 130.0, 0.35, 11.0)
	if e & Motor.EV_LAND:
		Audio.play("land", 1.0, -6)
		rig.squash = 0.4
		for i in 12:
			fx.emit(feet + Vector2(randf_range(-14, 14), 0), Vector2(randf_range(-150, 150), randf_range(-60, 0)), 0.4, 14.0, Color(0.8, 0.72, 0.55, 0.45), 120.0)
	if e & Motor.EV_DASH:
		Audio.play("dash", 1.0, -4)
		SaveData.stat("dashes")
	if e & Motor.EV_SLIDE:
		Audio.play("slide", 1.0, -6)
	if e & Motor.EV_BOUNCE:
		Audio.play("bounce")
		rig.squash = -0.5
		fx.burst(feet, 20, Color(0.4, 1.0, 0.7), 260.0, 0.5, 12.0)
	if e & Motor.EV_KEY:
		Audio.play("key")
		hud.say("کلید را برداشتی؛ در باز شد!")
		fx.burst(feet + Vector2(0, -30), 24, Color(1, 0.85, 0.3), 220.0, 0.7, 11.0, 200.0)
	if e & Motor.EV_LEVER:
		Audio.play("lever")
		Audio.play("door", 1.0, -4)
		hud.say("اهرم کشیده شد؛ دروازه گشوده است.")
		_shake = 5.0
	if e & Motor.EV_CRUMBLE:
		Audio.play("crumble", 1.1, -6)
		fx.burst(feet, 10, Color(0.6, 0.45, 0.3, 0.8), 90.0, 0.6, 9.0, 900.0)

func slash() -> void:
	if slash_cd > 0.0 or finished:
		return
	slash_cd = 0.3
	slash_active = 0.14
	rig.slash_t = 0.22
	Audio.play("slash", randf_range(0.95, 1.1), -4)

func use_shield() -> void:
	var lv := SaveData.upgrade("shield")
	if lv > 0 and shield_cd <= 0.0:
		shield_t = 2.5 + 1.5 * lv
		shield_cd = 14.0
		Audio.play("shield")

func use_veil() -> void:
	var lv := SaveData.upgrade("time")
	if lv > 0 and veil_cd <= 0.0:
		veil_t = 1.5 + lv
		veil_cd = 18.0
		Audio.play("time")

func _box() -> Rect2:
	var h := motor.height_of(state)
	return Rect2(state.x - 12.0, state.y - h, 24.0, h)

func _kill(f: Foes.Foe) -> void:
	f.alive = false
	SaveData.stat("enemies")
	Audio.play("enemy_fade", randf_range(0.9, 1.2), -4)
	var p := foes.center(f)
	fx.burst(p, 22, Color(0.8, 0.6, 1.0), 190.0, 0.7, 13.0, -150.0)
	fx.burst(p, 8, Color(1.0, 0.95, 0.7), 120.0, 0.5, 18.0, -100.0)

func _combat(delta: float) -> void:
	var box := _box()
	var reach := 52.0 + 14.0 * SaveData.upgrade("blade")
	var hit := Rect2(state.x - 8.0 if state.facing > 0 else state.x - reach - 4.0, state.y - 70.0, reach + 12.0, 76.0)
	var slashing := slash_active > 0.0
	slash_active = maxf(0.0, slash_active - delta)
	var dashing := state.dash_t > 0.0
	for f in foes.list:
		if not f.alive or absf(f.pos.x - state.x) > 200.0:
			continue
		var body := Rect2(f.pos.x - 22.0, f.pos.y - 52.0, 44.0, 50.0)
		var front_guard := f.kind == "guardian" and signf(state.x - f.pos.x) == float(f.dir)
		if slashing and hit.intersects(body):
			if front_guard:
				slash_active = 0.0
				slashing = false
				state.vx = signf(state.x - f.pos.x) * 320.0
				Audio.play("hit", 1.6, -4)
				fx.burst(foes.center(f), 10, Color(1, 0.9, 0.5), 200.0, 0.3, 8.0)
				hud.say("سپرش جلوی ضربه را گرفت؛ از پشت یا از بالا!", 1.6)
			else:
				_kill(f)
				continue
		if box.intersects(body):
			if state.vy > 120.0 and state.y < f.pos.y - 20.0:
				_kill(f)
				state.vy = -520.0
				state.air_jumps = motor.max_air_jumps
				state.air_dash = false
			elif dashing:
				if f.kind != "guardian" and f.kind != "totem":
					_kill(f)
			else:
				_hurt(f.pos.x)
	for b in foes.bullets:
		if not b.on:
			continue
		if slashing and hit.grow(10.0).has_point(b.pos):
			b.on = false
			fx.burst(b.pos, 8, Color(0.8, 0.6, 1.0), 120.0, 0.3, 9.0)
		elif not dashing and box.grow(8.0).has_point(b.pos):
			b.on = false
			_hurt(b.pos.x)
	if boss and not boss.defeated:
		var near := boss.pos.clamp(hit.position, hit.end).distance_to(boss.pos) < 62.0
		var touch := dashing and box.get_center().distance_to(boss.pos) < 72.0
		if (slashing and near) or touch:
			if boss.hit():
				slash_active = 0.0
				Audio.play("hit")
				_shake = 9.0
				fx.burst(boss.pos, 30, Color(1.0, 0.8, 0.4), 300.0, 0.6, 14.0)
				state.vx = signf(state.x - boss.pos.x) * 300.0
				state.vy = -360.0
				invuln = maxf(invuln, 0.7)
				if boss.defeated:
					Audio.play("boom")
					_shake = 18.0
					fx.burst(boss.pos, 140, Color(1.0, 0.85, 0.5), 420.0, 1.4, 20.0, 60.0)
					hud.say("نگهبان آرام گرفت؛ دروازه‌ی نور باز شد.", 4.0)
			elif slashing and not boss.vulnerable():
				slash_active = 0.0
				Audio.play("hit", 1.8, -8)
		if boss.hurts(box) and not dashing:
			_hurt(boss.pos.x)

func _hurt(from_x: float) -> void:
	if invuln > 0.0 or finished:
		return
	if shield_t > 0.0:
		shield_t = 0.0
		invuln = 1.0
		Audio.play("shield", 0.7)
		return
	hearts -= 1
	deaths += 1
	invuln = 1.3
	rig.blink = 1.3
	state.vx = (1.0 if state.x >= from_x else -1.0) * 330.0
	state.vy = -380.0
	state.lock_t = 0.16
	state.on_ground = false
	state.climbing = false
	_shake = 8.0
	Audio.play("hurt")
	if SaveData.setting("vibrate"):
		Input.vibrate_handheld(60)
	if hearts <= 0:
		_fail()

func _fall() -> void:
	hearts -= 1
	deaths += 1
	_shake = 10.0
	Audio.play("die")
	fx.burst(Vector2(state.x, state.y - 30), 36, Color(1.0, 0.5, 0.4), 240.0, 0.8, 13.0)
	if SaveData.setting("vibrate"):
		Input.vibrate_handheld(90)
	if hearts <= 0:
		_fail()
	else:
		_respawn()

func _respawn() -> void:
	var old := state
	state = motor.spawn(spawn_point)
	state.t = old.t
	state.keys = old.keys
	state.levers = old.levers
	_prev_pos = spawn_point
	invuln = 1.2
	rig.blink = 1.2
	rig.reset_scarf(spawn_point)
	for b in foes.bullets:
		b.on = false

func _fail() -> void:
	Audio.play("die", 0.8)
	hud.show_fail()

func revive() -> void:
	hearts = max_hearts
	_respawn()

func _pickups(delta: float) -> void:
	var c := Vector2(state.x, state.y - 30.0)
	var magnet: float = [0.0, 80.0, 125.0, 170.0][SaveData.upgrade("magnet")]
	for i in coin_pos.size():
		if coin_taken[i] or absf(coin_pos[i].x - c.x) > 200.0:
			continue
		var p := coin_pos[i]
		var d := p.distance_to(c)
		if d < magnet:
			p = p.move_toward(c, 520.0 * delta)
			coin_pos[i] = p
			d = p.distance_to(c)
		if d < 34.0:
			coin_taken[i] = 1
			coins += 1
			SaveData.stat("coins")
			Audio.play("coin", 1.0 + (coins % 8) * 0.03, -8)
			fx.burst(p, 6, Color(0.55, 0.95, 1.0), 90.0, 0.35, 8.0, 0.0)
	if not scroll_taken:
		for p: Vector2 in level.scrolls:
			if p.distance_to(c) < 40.0:
				scroll_taken = true
				Audio.play("key", 1.3)
				var lore: String = Story.SCROLL_LORE[(world + int(level.info.index)) % Story.SCROLL_LORE.size()]
				hud.say("طومار خاطره: " + lore, 6.0)
	if not relic_taken:
		for p: Vector2 in level.relics:
			if p.distance_to(c) < 40.0:
				relic_taken = true
				Audio.play("checkpoint", 1.4)
				hud.say("نشان راز! مرحله‌ی مخفی این دنیا با تمام کردن همین مرحله باز می‌شود.", 5.0)
	for i in range(checkpoint_i + 1, level.checkpoints.size()):
		var p: Vector2 = level.checkpoints[i]
		if absf(p.x - state.x) < 40.0 and absf(p.y - state.y) < 100.0:
			checkpoint_i = i
			spawn_point = p
			Audio.play("checkpoint")
			hud.say("نقطه‌ی ذخیره روشن شد", 1.6)
			fx.burst(p + Vector2(0, -60), 30, Color(1.0, 0.8, 0.4), 170.0, 0.9, 12.0, -60.0)
	if not _npc_said:
		for n: Dictionary in level.npcs:
			if absf(n.pos.x - state.x) < 110.0:
				_npc_said = true
				hud.say(Story.NPC_LINES[0][int(n.line)], 5.0)
	if Vector2(state.x, state.y).distance_to(level.exit_pos) < 46.0 and (boss == null or boss.defeated):
		finish()

func finish() -> void:
	if finished:
		return
	finished = true
	Audio.play("win")
	fx.burst(level.exit_pos + Vector2(0, -50), 80, Color(1.0, 0.9, 0.55), 260.0, 1.2, 14.0, -80.0)
	var scrolls: Array = [level.info.id] if scroll_taken else []
	var res := SaveData.complete_level(level.info.id, {"coins": coins, "deaths": deaths, "time": time, "scrolls": scrolls, "relic": relic_taken})
	await get_tree().create_timer(0.7).timeout
	if is_inside_tree():
		hud.show_complete(res)

func _process(delta: float) -> void:
	real_time += delta
	var alpha := Engine.get_physics_interpolation_fraction()
	var pos := _prev_pos.lerp(Vector2(state.x, state.y), alpha)
	rig.position = pos
	rig.shield_on = shield_t > 0.0
	rig.animate(delta, state)
	if state.dash_t > 0.0:
		for i in 3:
			fx.emit(pos + Vector2(randf_range(-8, 8), randf_range(-55, -6)), Vector2(-state.facing * randf_range(40, 120), 0), 0.28, 26.0, Color(rig.scarf_color, 0.55))
	elif state.wall != 0 and state.vy > 40.0 and not state.on_ground and randf() < 0.4:
		fx.emit(pos + Vector2(state.wall * 13, -10), Vector2(-state.wall * 30, -20), 0.3, 9.0, Color(0.85, 0.8, 0.65, 0.6), 200.0)

	var view := get_viewport_rect().size
	var lim := Vector2(level.width, level.height) * 48.0
	var goal := pos + Vector2(state.facing * 120.0 + state.vx * 0.12, -80.0)
	if boss and boss.state != "sleep" and not boss.defeated:
		goal = Vector2(lerpf(pos.x, boss.home.x, 0.45), pos.y - 130.0)
	_cam.x = lerpf(_cam.x, goal.x, 1.0 - exp(-delta * 5.0))
	_cam.y = lerpf(_cam.y, goal.y, 1.0 - exp(-delta * (3.0 if state.on_ground or state.vy < 300.0 else 9.0)))
	_cam.x = clampf(_cam.x, view.x * 0.5, maxf(view.x * 0.5, lim.x - view.x * 0.5))
	_cam.y = clampf(_cam.y, view.y * 0.5 - 100.0, lim.y - view.y * 0.5 - 40.0)
	_shake = move_toward(_shake, 0.0, delta * 30.0)
	var shake := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake if SaveData.setting("shake") else Vector2.ZERO
	camera.position = _cam + shake
	var rect := Rect2(_cam - view * 0.5, view)
	terrain.cull(rect)
	actors.view = rect
	actors.queue_redraw()
	backdrop.camera_pos = _cam
	front.camera_pos = _cam
	weather.camera_pos = _cam
	fog.material.set_shader_parameter("scroll", real_time * 0.012 + _cam.x * 0.00012)
	player_light.position = pos + Vector2(state.facing * 20, -60)
	_lamp_timer -= delta
	if _lamp_timer <= 0.0:
		_lamp_timer = 0.3
		_assign_lamps()
	controls.cooldowns = {"dash": state.dash_cd / motor.cfg.dash_cooldown, "shield": shield_cd / 14.0, "time": veil_cd / 18.0}
	controls.queue_redraw()

## چهار چراغ مشترک به نزدیک‌ترین فانوس‌ها داده می‌شود.
func _assign_lamps() -> void:
	var near: Array = []
	for d: Dictionary in level.decos:
		if d.kind == 2 and absf(d.pos.x - _cam.x) < 900.0:
			near.append(d.pos)
	near.sort_custom(func(a: Vector2, b: Vector2) -> bool: return absf(a.x - _cam.x) < absf(b.x - _cam.x))
	for i in lamps.size():
		lamps[i].visible = i < near.size()
		if i < near.size():
			lamps[i].position = near[i] + Vector2(0, -56)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if hud and not finished and hearts > 0:
			if hud.is_open() and what == NOTIFICATION_WM_GO_BACK_REQUEST:
				hud.resume()
			elif not hud.is_open():
				hud.show_pause()

func _unhandled_key_input(e: InputEvent) -> void:
	if e.pressed and not e.echo and e.keycode == KEY_ESCAPE:
		if hud.is_open():
			hud.resume()
		else:
			hud.show_pause()

func _exit_tree() -> void:
	Audio.ambient("")
	SaveData.save()
