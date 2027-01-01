extends Control

const QUALITY := ["خیلی کم", "کم", "متوسط", "زیاد"]
const FPS := [0, 60, 90, 120]
var confirm_reset := false

func _ready() -> void:
	var v := UI.page(self, "تنظیمات", on_back)
	var content := UI.vbox(14)
	var scroll := UI.scroll(content)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(scroll)
	var p := UI.panel()
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	content.add_child(p)
	var box := UI.vbox(14)
	box.custom_minimum_size.x = 760
	p.add_child(box)
	var s: Dictionary = Save.data.settings
	_slider(box, "صدای موسیقی", "music")
	_slider(box, "صدای جلوه‌ها", "sfx")
	_option(box, "کیفیت گرافیک", QUALITY[clampi(int(s.quality), 0, QUALITY.size() - 1)], func(): s.quality = (int(s.quality) + 1) % QUALITY.size())
	_option(box, "نرخ فریم", "هماهنگ با نمایشگر" if int(s.fps) == 0 else Fa.num(int(s.fps)), func():
		s.fps = FPS[(FPS.find(int(s.fps)) + 1) % FPS.size()]
		Game.apply_fps())
	_option(box, "لرزش دوربین", "روشن" if s.shake else "خاموش", func(): s.shake = not s.shake)
	_option(box, "نمایش عدد آسیب", "روشن" if s.numbers else "خاموش", func(): s.numbers = not s.numbers)
	_option(box, "جوی‌استیک ثابت", "روشن" if s.get("stick_fixed", false) else "خاموش", func(): s.stick_fixed = not s.get("stick_fixed", false))
	box.add_child(UI.button("پاک کردن همه‌ی پیشرفت" if not confirm_reset else "برای تأیید دوباره بزن", func():
		if confirm_reset:
			Save.data = Save.defaults()
			Save.save_game()
			Game.goto("menu")
		else:
			confirm_reset = true
			UI.toast(self, "برای پاک کردن، دکمه را دوباره بزن.")
		, UI.PINK, 24))

func _slider(box: VBoxContainer, title: String, key: String) -> void:
	var h := UI.hbox(20)
	box.add_child(h)
	var l := UI.label(title, 28)
	l.custom_minimum_size.x = 260
	h.add_child(l)
	var s := HSlider.new()
	s.max_value = 1.0
	s.step = 0.1
	s.value = Save.data.settings[key]
	s.custom_minimum_size = Vector2(420, 60)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.value_changed.connect(func(value):
		Save.data.settings[key] = value
		Save.save_game()
		Audio.apply_volume()
		if key == "music":
			Audio.music("menu", 11)
		else:
			Audio.ui("click"))
	h.add_child(s)

func _option(box: VBoxContainer, title: String, value: String, action: Callable) -> void:
	var h := UI.hbox(20)
	box.add_child(h)
	var l := UI.label(title, 28)
	l.custom_minimum_size.x = 260
	h.add_child(l)
	h.add_child(UI.button(value, func():
		action.call()
		Save.save_game()
		Game.goto("settings"), UI.VIOLET, 26, Vector2(340, 66)))

func on_back() -> void:
	Game.goto("menu")
