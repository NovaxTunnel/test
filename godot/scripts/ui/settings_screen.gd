extends Screen

var _reset_armed := false

func _ready() -> void:
	setup("تنظیمات", 4, 0.6)
	var list := UIKit.vbox(10)
	body.add_child(UIKit.scroller(list))
	_slider(list, "صدای موسیقی", "music", 0.0, 1.0)
	_slider(list, "صدای افکت‌ها", "sfx", 0.0, 1.0)
	_slider(list, "شفافیت دکمه‌ها", "opacity", 0.2, 1.0)
	_choice(list, "کیفیت گرافیک", "quality", [["خودکار", "auto"], ["بالا", "high"], ["متوسط", "medium"], ["کم‌مصرف", "low"]])
	_choice(list, "سقف نرخ فریم", "fps", [["۶۰", 60], ["۹۰", 90], ["۱۲۰", 120]])
	_choice(list, "لرزش دوربین", "shake", [["روشن", true], ["خاموش", false]])
	_choice(list, "ویبره", "vibrate", [["روشن", true], ["خاموش", false]])
	_choice(list, "نمایش کارایی", "perf", [["روشن", true], ["خاموش", false]])
	var row := UIKit.hbox()
	row.add_child(UIKit.button("چیدمان دکمه‌ها", func() -> void: App.goto("controls"), Vector2(320, 68)))
	var reset := Button.new()
	reset.text = "پاک کردن پیشرفت"
	reset.custom_minimum_size = Vector2(320, 68)
	reset.pressed.connect(func() -> void:
		if not _reset_armed:
			_reset_armed = true
			reset.text = "مطمئنی؟ دوباره بزن"
			return
		var keep: Dictionary = SaveData.data.settings
		SaveData.data = SaveData.DEFAULTS.duplicate(true)
		SaveData.data.settings = keep
		SaveData.refresh_daily()
		SaveData.save()
		App.goto("menu"))
	row.add_child(reset)
	list.add_child(row)

func _row(list: Control, title: String) -> HBoxContainer:
	var h := UIKit.hbox(16)
	var l := UIKit.label(title, 25)
	l.custom_minimum_size.x = 280
	list.add_child(h)
	h.add_child(l)
	return h

func _slider(list: Control, title: String, key: String, lo: float, hi: float) -> void:
	var h := _row(list, title)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 0.05
	s.value = SaveData.setting(key)
	s.custom_minimum_size = Vector2(520, 48)
	s.value_changed.connect(func(v: float) -> void:
		SaveData.data.settings[key] = v
		Audio.apply_volumes()
		SaveData.save())
	h.add_child(s)

func _choice(list: Control, title: String, key: String, options: Array) -> void:
	var h := _row(list, title)
	var group := ButtonGroup.new()
	for o: Array in options:
		var b := UIKit.button(o[0], func() -> void:
			SaveData.data.settings[key] = o[1]
			SaveData.save()
			App.apply_settings(), Vector2(124, 54), 21)
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = str(SaveData.setting(key)) == str(o[1]) or (key == "fps" and int(SaveData.setting(key)) == int(o[1]))
		h.add_child(b)
