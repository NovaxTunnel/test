class_name Hud
extends Control
## In-game overlay: mini-map, objective, money, speedometer, prompts and toasts.

var world: GameWorld
var map := Minimap.new()
var district: Label
var title: Label
var objective: Label
var distance: Label
var timer_label: Label
var money: Label
var tiles: Label
var fps: Label
var prompt: PanelContainer
var prompt_label: Label
var toast_box := VBoxContainer.new()
var speed: Label
var speed_box: VBoxContainer
var gear: Label
var fuel := ProgressBar.new()
var speech_panel: PanelContainer
var speech_label: Label
var _speech_time := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UI.theme()
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	map.world = world
	add_child(map)
	map.position = Vector2(22, 18)
	map.size = Vector2(230, 230)
	district = UI.label("", 22, UI.GOLD, "Bold")
	add_child(district)
	_anchor(district, 0.0, 0.0, Rect2(22, 250, 230, 34))
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UI.box(Color(0.02, 0.05, 0.1, 0.66), 18, Color(0.4, 0.9, 0.9, 0.25), 1, 14))
	_anchor(panel, 1.0, 0.0, Rect2(-440, 16, 420, 10))
	var v := VBoxContainer.new()
	v.layout_direction = Control.LAYOUT_DIRECTION_RTL
	panel.add_child(v)
	money = UI.label("", 26, UI.GOLD, "Black", HORIZONTAL_ALIGNMENT_LEFT)
	title = UI.label("", 24, UI.ACCENT, "Bold", HORIZONTAL_ALIGNMENT_LEFT)
	objective = UI.label("", 21, Color.WHITE, "Regular", HORIZONTAL_ALIGNMENT_LEFT)
	objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	objective.custom_minimum_size.x = 390
	distance = UI.label("", 18, Color(0.75, 0.85, 0.9), "Regular", HORIZONTAL_ALIGNMENT_LEFT)
	tiles = UI.label("", 18, Color(0.55, 0.95, 0.95), "Regular", HORIZONTAL_ALIGNMENT_LEFT)
	for l in [money, title, objective, distance, tiles]:
		l.text_direction = Control.TEXT_DIRECTION_RTL
		v.add_child(l)
	add_child(panel)
	timer_label = UI.label("", 38, Color(1.0, 0.85, 0.4), "Black")
	_anchor(timer_label, 0.5, 0.0, Rect2(-200, 96, 400, 60))
	add_child(timer_label)
	fps = UI.label("", 18, Color(0.6, 1.0, 0.6))
	_anchor(fps, 0.0, 0.0, Rect2(262, 20, 220, 30))
	add_child(fps)
	prompt = PanelContainer.new()
	prompt.add_theme_stylebox_override("panel", UI.box(Color(0.02, 0.05, 0.1, 0.8), 30, UI.GOLD, 2, 12))
	_anchor(prompt, 0.5, 1.0, Rect2(-260, -250, 520, 56))
	prompt_label = UI.label("", 24)
	prompt.add_child(prompt_label)
	add_child(prompt)
	toast_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	_anchor(toast_box, 0.5, 0.0, Rect2(-310, 160, 620, 300))
	add_child(toast_box)
	speed_box = VBoxContainer.new()
	speed_box.add_theme_constant_override("separation", -6)
	_anchor(speed_box, 0.5, 1.0, Rect2(-130, -180, 260, 170))
	speed = UI.label("", 72, Color.WHITE, "Black")
	gear = UI.label("", 20, Color(0.75, 0.9, 0.95))
	speed_box.add_child(speed)
	speed_box.add_child(UI.label(tr("SPEED_UNIT"), 18, UI.ACCENT))
	speed_box.add_child(gear)
	fuel.show_percentage = false
	fuel.max_value = 1.0
	fuel.step = 0.001
	fuel.custom_minimum_size = Vector2(260, 10)
	fuel.add_theme_stylebox_override("background", UI.box(Color(0, 0, 0, 0.5), 5, Color.TRANSPARENT, 0, 0))
	fuel.add_theme_stylebox_override("fill", UI.box(UI.GOLD, 5, Color.TRANSPARENT, 0, 0))
	speed_box.add_child(fuel)
	add_child(speed_box)
	speech_panel = PanelContainer.new()
	_anchor(speech_panel, 0.5, 1.0, Rect2(-340, -340, 680, 70))
	speech_label = UI.label("", 24)
	speech_panel.add_child(speech_label)
	speech_panel.visible = false
	add_child(speech_panel)
	G.notify.connect(toast)

func _anchor(c: Control, ax: float, ay: float, r: Rect2) -> void:
	c.anchor_left = ax
	c.anchor_right = ax
	c.anchor_top = ay
	c.anchor_bottom = ay
	c.offset_left = r.position.x
	c.offset_top = r.position.y
	c.offset_right = r.position.x + r.size.x
	c.offset_bottom = r.position.y + r.size.y
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE

func toast(text: String) -> void:
	if not visible:
		return
	while toast_box.get_child_count() >= 3:
		var old := toast_box.get_child(0)
		toast_box.remove_child(old)
		old.queue_free()
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.box(Color(0.02, 0.1, 0.14, 0.82), 16, Color(0.4, 0.9, 0.9, 0.4), 1, 10))
	var l := UI.label(text, 22)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 590
	p.add_child(l)
	toast_box.add_child(p)
	var tw := p.create_tween()
	tw.tween_interval(3.6)
	tw.tween_property(p, "modulate:a", 0.0, 0.5)
	tw.tween_callback(p.queue_free)

func clear_toasts() -> void:
	for t in toast_box.get_children():
		t.queue_free()

func speech(who: String, text: String) -> void:
	speech_label.text = "%s: «%s»" % [who, text]
	speech_panel.visible = true
	_speech_time = 3.5

func _process(delta: float) -> void:
	if not visible or world == null:
		return
	var p := world.focus_position()
	district.text = tr(City.district_name(p))
	var clock := "%02d:%02d" % [int(world.sky.time), int(fmod(world.sky.time, 1.0) * 60.0)]
	money.text = tr("MONEY") % G.money_text(int(G.state.money)) + "    " + G.fa(clock)
	title.text = world.missions.title_text()
	objective.text = world.missions.objective_text()
	var targets := world.missions.targets()
	if targets.is_empty():
		distance.text = ""
	else:
		var best := 1e9
		for t in targets:
			best = minf(best, p.distance_to(t))
		distance.text = tr("DISTANCE") % G.fa(int(best))
	tiles.text = tr("TILES") % [G.fa(G.state.tiles.size()), G.fa(world.missions.tiles.size())]
	var left := world.missions.time_left()
	timer_label.visible = left >= 0.0
	timer_label.text = tr("TIMER") % G.fa("%d:%02d" % [int(left) / 60, int(left) % 60])
	fps.visible = G.settings.fps
	fps.text = tr("FPS_LABEL") % G.fa(Engine.get_frames_per_second())
	prompt.visible = world.hint != "" and world.mode == "play"
	prompt_label.text = world.hint
	world.touch.interact_visible = world.hint_action != ""
	world.touch.enter_visible = world.can_enter()
	speed_box.visible = world.in_car
	if world.in_car:
		speed.text = G.fa(int(world.car.kmh()))
		gear.text = (tr("GEAR_R") if world.car.speed < -0.5 else tr("GEAR") % G.fa(world.car.gear())) + " • " + tr("FUEL")
		fuel.value = float(G.state.fuel)
	_speech_time -= delta
	if _speech_time <= 0.0:
		speech_panel.visible = false
