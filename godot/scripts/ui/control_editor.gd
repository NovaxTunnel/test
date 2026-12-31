extends Screen
## جابه‌جایی و تغییر اندازه‌ی دکمه‌های لمسی.

var controls: TouchControls

func _ready() -> void:
	back_target = "settings"
	setup("چیدمان دکمه‌ها", 0, 0.65)
	body.add_child(UIKit.label("هر دکمه را بکش و جابه‌جا کن. دکمه‌ی انتخاب‌شده را می‌توانی بزرگ یا کوچک کنی.", 22))
	var row := UIKit.hbox()
	row.add_child(UIKit.button("کوچک‌تر", _scale.bind(-0.08), Vector2(180, 60)))
	row.add_child(UIKit.button("بزرگ‌تر", _scale.bind(0.08), Vector2(180, 60)))
	row.add_child(UIKit.button("پیش‌فرض", func() -> void:
		SaveData.data.settings.controls = {}
		SaveData.save()
		controls.queue_redraw(), Vector2(180, 60)))
	body.add_child(row)
	controls = TouchControls.new()
	controls.edit_mode = true
	add_child(controls)

func _scale(d: float) -> void:
	if controls.selected == "":
		return
	var l := controls.layout(controls.selected).duplicate()
	l[2] = clampf(l[2] + d, 0.6, 1.8)
	SaveData.data.settings.controls[controls.selected] = l
	SaveData.save()
	controls.queue_redraw()
