extends Control

func _ready() -> void:
	var v := UI.page(self, "حالت‌های مبارزه", on_back)
	var h := UI.hbox(14)
	v.add_child(h)
	h.add_child(UI.label("سختی حریف:", 30))
	var group: Array = []
	for i in 4:
		var b := UI.button(AIController.NAMES[i], func():
			Game.setup.difficulty = i
			_mark(group), [UI.GREEN, UI.BLUE, UI.VIOLET, UI.PINK][i], 26, Vector2(170, 64))
		group.append(b)
		h.add_child(b)
	_mark(group)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	var body := UI.vbox(16)
	body.add_child(grid)
	v.add_child(UI.scroll(body))
	for m in [
		["ai", "مبارزه‌ی تک‌نفره", "یک به یک با هوش مصنوعی. دو دور از سه دور را ببر.", UI.PINK],
		["tournament", "جام حذفی", "سه حریف پیاپی که هر بار قوی‌تر می‌شوند. قهرمان جایزه‌ی ویژه دارد.", Color(0.85, 0.6, 0.15)],
		["survival", "چالش بقا", "موج‌های بی‌پایان. تا کجا دوام می‌آوری؟ از موج ششم پیروز حساب می‌شوی.", UI.GREEN],
		["boss", "نبرد غول", "یک پت غول‌پیکر با حمله‌های آسمانی. جاخالی را فراموش نکن.", Color(0.75, 0.3, 0.2)],
		["practice", "میدان تمرین", "حریف بی‌آزار، انرژی کامل و زمان نامحدود.", UI.BLUE],
	]:
		grid.add_child(_card(m[1], m[2], m[3], func():
			Game.setup.mode = m[0]
			Game.setup.challenge = ""
			Game.goto("arena" if m[0] != "tournament" else "setup")))
	body.add_child(UI.label("چالش‌های ویژه‌ی عنصری", 34, UI.GOLD))
	var cg := GridContainer.new()
	cg.columns = 3
	cg.add_theme_constant_override("h_separation", 16)
	cg.add_theme_constant_override("v_separation", 16)
	body.add_child(cg)
	for c in Game.CHALLENGES:
		cg.add_child(_card(c.name, c.desc, Elements.color(c.element).darkened(0.4), func():
			Game.setup.mode = "challenge"
			Game.setup.challenge = c.id
			Game.goto("setup")))

func _mark(group: Array) -> void:
	for i in group.size():
		group[i].modulate = Color.WHITE if i == int(Game.setup.difficulty) else Color(0.6, 0.6, 0.65, 0.7)

func _card(title: String, desc: String, color: Color, action: Callable) -> Control:
	var p := UI.panel(color.darkened(0.45))
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := UI.vbox(10)
	p.add_child(v)
	v.add_child(UI.label(title, 32))
	var d := UI.paragraph(desc, 22, Color(0.9, 0.9, 1.0))
	d.custom_minimum_size.y = 72
	v.add_child(d)
	v.add_child(UI.button("انتخاب", action, color, 26, Vector2(200, 66)))
	return p

func on_back() -> void:
	Game.goto("menu")
