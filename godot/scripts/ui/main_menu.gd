extends Screen

func _ready() -> void:
	setup("", 0, 0.25)
	Audio.music("menu")
	Audio.ambient("")
	var title := UIKit.label("فانوس‌بان", 96, Color("ffe39a"))
	title.add_theme_constant_override("outline_size", 22)
	body.add_child(title)
	body.add_child(UIKit.label("سایه‌ی سپیده", 34, Color("bfe9ff")))
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(spacer)
	var row := UIKit.hbox(18)
	row.add_child(UIKit.button("ادامه‌ی ماجرا", _continue, Vector2(380, 88), 34))
	row.add_child(UIKit.button("نقشه‌ی جهان", func() -> void: App.goto("worlds"), Vector2(280, 88), 30))
	body.add_child(row)
	var row2 := UIKit.hbox(12)
	for item: Array in [["ارتقا", "upgrades", {}], ["فروشگاه", "shop", {}], ["مأموریت‌ها", "records", {"tab": 0}],
			["دستاوردها", "records", {"tab": 1}], ["دفتر خاطرات", "records", {"tab": 2}], ["تنظیمات", "settings", {}]]:
		row2.add_child(UIKit.button(item[0], func() -> void: App.goto(item[1], item[2]), Vector2(176, 62), 22))
	body.add_child(row2)
	body.add_child(UIKit.label("◆ %s     ★ %s     ۲۳۰ مرحله در ۱۰ دنیا" % [UIKit.fa(SaveData.data.coins), UIKit.fa(SaveData.total_stars())], 22, Color("d9ccff")))

func _continue() -> void:
	var id: String = SaveData.data.last
	if SaveData.stars(id) > 0:
		var n := SaveData.next_level(id)
		if n != "":
			id = n
	var l: Dictionary = SaveData.by_id[id]
	if not SaveData.level_unlocked(int(l.world), int(l.index)):
		id = SaveData.data.last
	if not SaveData.data.seen.has("prologue"):
		SaveData.data.seen["prologue"] = true
		SaveData.data.seen["w0"] = true
		SaveData.save()
		App.goto("story", {"lines": Story.PROLOGUE + Story.WORLD_INTRO[0], "world": 0, "next": ["game", {"id": "w01_l01"}]})
	else:
		App.goto("game", {"id": id})

func go_back() -> void:
	SaveData.flush()
	get_tree().quit()
