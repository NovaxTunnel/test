class_name Hud
extends Control
## نوار وضعیت، گفت‌وگوی درون مرحله و صفحه‌های توقف/پایان/شکست.

var game: Game
var _top: Label
var _coins: Label
var _perf: Label
var _bubble: Label
var _bubble_t := 0.0
var _overlay: Control
var _cache := ""
var _safe_left := 0.0

func _ready() -> void:
	theme = UIKit.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_coins = UIKit.label("", 28, Color("9ff4ff"), false)
	_coins.position = Vector2(36, 68)
	add_child(_coins)
	_top = UIKit.label("", 22, Color("ffe7b0"))
	_top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_top.position.y = 14
	add_child(_top)
	_perf = UIKit.label("", 16, Color("9dffb0"), false)
	_perf.position = Vector2(36, 110)
	_perf.visible = SaveData.setting("perf")
	add_child(_perf)
	_bubble = UIKit.label("", 26, Color("fff3d6"))
	_bubble.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_bubble.position.y = 130
	add_child(_bubble)
	var pause := Button.new()
	pause.icon = App.icon("i_pause")
	pause.expand_icon = true
	pause.custom_minimum_size = Vector2(64, 64)
	pause.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	pause.position = Vector2(-100, 16)
	pause.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	pause.pressed.connect(show_pause)
	add_child(pause)
	if OS.has_feature("mobile"):
		var win := Vector2(DisplayServer.window_get_size())
		var safe := DisplayServer.get_display_safe_area()
		var k := get_viewport_rect().size.x / maxf(1.0, win.x)
		_safe_left = safe.position.x * k
		pause.position.x -= maxf(0.0, (win.x - safe.end.x) * k)
		_coins.position.x += _safe_left
		_perf.position.x += _safe_left

func say(text: String, time := 3.5) -> void:
	_bubble.text = text
	_bubble_t = time

func _process(delta: float) -> void:
	if game == null or game.level == null:
		return
	_bubble_t -= delta
	_bubble.visible = _bubble_t > 0.0
	var key := "%d|%d|%d" % [game.coins, int(game.time), game.hearts]
	if key != _cache:
		_cache = key
		_coins.text = "◆ %s / %s" % [UIKit.fa(game.coins), UIKit.fa(game.level.coins.size())]
		_top.text = "%s  •  %s" % [game.level.info.name, UIKit.clock(game.time)]
		if game.time_limit > 0.0:
			_top.text = "%s  •  زمان باقی‌مانده %s" % [game.level.info.name, UIKit.clock(maxf(0.0, game.time_limit - game.time))]
		queue_redraw()
	if game.boss and not game.boss.defeated and game.boss.state != "sleep":
		queue_redraw()
	if _perf.visible and Engine.get_process_frames() % 20 == 0:
		_perf.text = "FPS %d  |  frame %.2f ms  |  physics %.2f ms\ndraw calls %d  |  mem %.0f MB  |  tier %d" % [
			Engine.get_frames_per_second(), Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
			Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, App.tier]

func _draw() -> void:
	if game == null:
		return
	for i in game.max_hearts:
		draw_texture_rect_region(App.atlas, Rect2(_safe_left + 34 + i * 42, 18, 40, 40), App.region("i_heart"),
			Color.WHITE if i < game.hearts else Color(0.2, 0.18, 0.25, 0.8))
	var b := game.boss
	if b and not b.defeated and b.state != "sleep":
		var w := 420.0
		var x := (size.x - w) * 0.5
		draw_rect(Rect2(x - 3, 57, w + 6, 20), Color(0.05, 0.02, 0.1, 0.85))
		draw_rect(Rect2(x, 60, w * b.hp / Boss.MAX_HP, 14), Color("ff5c8a") if not b.vulnerable() else Color("ffe27a"))
		for k in [1, 2]:
			draw_rect(Rect2(x + w * k / 3.0 - 1, 60, 3, 14), Color.BLACK)

func _modal(title: String) -> VBoxContainer:
	close()
	game.controls.release_all()
	game.controls.visible = false
	_overlay = ColorRect.new()
	_overlay.color = Color(0.03, 0.01, 0.08, 0.68)
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_overlay)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(520, 0)
	center.add_child(panel)
	var v := UIKit.vbox(12)
	panel.add_child(v)
	v.add_child(UIKit.label(title, 38, Color("ffe7b0")))
	get_tree().paused = true
	return v

func close() -> void:
	if _overlay:
		_overlay.queue_free()
		_overlay = null

func is_open() -> bool:
	return _overlay != null

func resume() -> void:
	close()
	game.controls.visible = true
	get_tree().paused = false

func _map() -> void:
	App.goto("levels", {"world": int(game.level.info.world)})

func _restart() -> void:
	App.goto("game", {"id": game.level.info.id})

func show_pause() -> void:
	if is_open():
		return
	var v := _modal("توقف")
	v.add_child(UIKit.button("ادامه", resume))
	v.add_child(UIKit.button("شروع دوباره", _restart))
	for pair: Array in [["موسیقی", "music"], ["افکت‌ها", "sfx"]]:
		var h := UIKit.hbox()
		var s := HSlider.new()
		s.min_value = 0.0
		s.max_value = 1.0
		s.step = 0.05
		s.value = SaveData.setting(pair[1])
		s.custom_minimum_size = Vector2(300, 40)
		s.value_changed.connect(func(x: float) -> void:
			SaveData.data.settings[pair[1]] = x
			Audio.apply_volumes()
			SaveData.save())
		h.add_child(s)
		h.add_child(UIKit.label(pair[0], 22))
		v.add_child(h)
	v.add_child(UIKit.button("نقشه‌ی مراحل", _map))

func show_complete(res: Dictionary) -> void:
	var v := _modal("مرحله تمام شد!")
	var stars := UIKit.hbox(18)
	for i in 3:
		var t := TextureRect.new()
		t.texture = App.icon("i_star")
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.custom_minimum_size = Vector2(84, 84)
		t.pivot_offset = Vector2(42, 42)
		t.modulate = Color("ffd34d") if i < res.stars else Color(0.25, 0.22, 0.35)
		t.scale = Vector2.ZERO
		stars.add_child(t)
		var tw := t.create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_interval(0.2 + i * 0.22)
		tw.tween_property(t, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	v.add_child(stars)
	v.add_child(UIKit.label("رتبه %s   •   زمان %s (هدف %s)" % [res.rank, UIKit.clock(game.time), UIKit.clock(float(game.level.info.par))], 26))
	v.add_child(UIKit.label("◆ %s بلور به دست آمد" % UIKit.fa(res.reward), 26, Color("9ff4ff")))
	var id: String = game.level.info.id
	var w := int(game.level.info.world)
	var next := SaveData.next_level(id)
	if game.level.info.kind == "boss":
		v.add_child(UIKit.button("ادامه‌ی داستان", func() -> void:
			var after: Array = ["levels", {"world": mini(w + 1, 9)}] if w < 9 else ["menu", {}]
			App.goto("story", {"lines": Story.WORLD_OUTRO[w], "world": w, "next": after})))
	elif next != "" and SaveData.level_unlocked(int(SaveData.by_id[next].world), int(SaveData.by_id[next].index)):
		v.add_child(UIKit.button("مرحله‌ی بعد", func() -> void: App.goto("game", {"id": next})))
	var h := UIKit.hbox()
	h.add_child(UIKit.button("تکرار", _restart, Vector2(200, 60)))
	h.add_child(UIKit.button("نقشه", _map, Vector2(200, 60)))
	v.add_child(h)

func show_fail() -> void:
	var v := _modal("زمان تمام شد" if game.timed_out else "فانوس خاموش شد")
	v.add_child(UIKit.label("دوباره برخیز؛ نور هنوز منتظر است.", 22))
	var b := UIKit.button("احیا با طلسم نور (%s)" % UIKit.fa(SaveData.data.charms), func() -> void:
		if SaveData.data.charms > 0:
			SaveData.data.charms -= 1
			SaveData.save()
			resume()
			game.revive())
	b.disabled = SaveData.data.charms <= 0
	b.visible = not game.timed_out
	v.add_child(b)
	v.add_child(UIKit.button("شروع دوباره", _restart))
	v.add_child(UIKit.button("نقشه‌ی مراحل", _map))
