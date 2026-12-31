extends Screen
## مأموریت‌های روزانه‌ی آفلاین، دستاوردها و دفتر خاطرات (داستان‌ها و طومارها).

var _list: VBoxContainer
var _tab := 0

func _ready() -> void:
	_tab = get_meta("params", {}).get("tab", 0)
	setup(["مأموریت‌های امروز", "دستاوردها", "دفتر خاطرات"][_tab], [2, 7, 8][_tab], 0.6)
	_list = UIKit.vbox(10)
	body.add_child(UIKit.scroller(_list))
	SaveData.refresh_daily()
	_fill()

func _text(t: String, size := 22, color := Color("f2eefc")) -> void:
	var l := UIKit.label(t, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_list.add_child(l)

func _fill() -> void:
	for c in _list.get_children():
		c.queue_free()
	if _tab == 0:
		for i in SaveData.data.daily.missions.size():
			var m: Dictionary = SaveData.data.daily.missions[i]
			var status := "دریافت شد ✓" if m.claimed else "%s / %s   —   پاداش ◆ %s" % [UIKit.fa(int(m.progress)), UIKit.fa(int(m.goal)), UIKit.fa(int(m.reward))]
			var b := UIKit.button("%s %s\n%s" % [UIKit.fa(int(m.goal)), m.text, status], func() -> void:
				if SaveData.claim_mission(i):
					Audio.play("buy")
					refresh_coins()
					_fill(), Vector2(720, 108))
			b.disabled = m.claimed or int(m.progress) < int(m.goal)
			_list.add_child(b)
		_text("مأموریت‌ها هر روز بر اساس تاریخ دستگاه عوض می‌شوند؛ اینترنت لازم نیست.", 18, Color("b9aee0"))
	elif _tab == 1:
		for k: String in SaveData.ACHIEVEMENTS:
			var a: Array = SaveData.ACHIEVEMENTS[k]
			var v := mini(SaveData.achievement_value(a[1]), a[2])
			var done: bool = SaveData.data.ach.has(k)
			_text("%s %s    —    %s / %s" % ["★" if done else "☆", a[0], UIKit.fa(v), UIKit.fa(a[2])], 26, Color("ffe39a") if done else Color("a79ccc"))
	else:
		var flow := HFlowContainer.new()
		flow.alignment = FlowContainer.ALIGNMENT_CENTER
		flow.add_child(UIKit.button("پیش‌درآمد", func() -> void: _play(Story.PROLOGUE, 0), Vector2(200, 58), 20))
		for w in 10:
			if SaveData.world_unlocked(w):
				flow.add_child(UIKit.button("آغاز دنیای " + UIKit.fa(w + 1), func() -> void: _play(Story.WORLD_INTRO[w], w), Vector2(200, 58), 20))
			if SaveData.stars(SaveData.level_id(w, 19)) > 0:
				flow.add_child(UIKit.button("پایان دنیای " + UIKit.fa(w + 1), func() -> void: _play(Story.WORLD_OUTRO[w], w), Vector2(200, 58), 20))
		_list.add_child(flow)
		_text("طومارهای پیداشده: %s" % UIKit.fa(SaveData.data.scrolls.size()), 28, Color("ffe7b0"))
		var seen := {}
		for id: String in SaveData.data.scrolls:
			var l: Dictionary = SaveData.by_id[id]
			var k: int = (int(l.world) + int(l.index)) % Story.SCROLL_LORE.size()
			if not seen.has(k):
				seen[k] = true
				_text("• " + Story.SCROLL_LORE[k])
		_text("مأموریت‌های جانبی", 28, Color("ffe7b0"))
		for w in 10:
			if not SaveData.world_unlocked(w):
				continue
			for q in SaveData.SIDE_QUESTS.size():
				var info: Dictionary = SaveData.SIDE_QUESTS[q]
				var done: bool = SaveData.data.quests.has("%d_%s" % [w, info.key])
				var have := mini(SaveData.quest_progress(w, info.key), int(info.goal))
				var status := "دریافت شد ✓" if done else "%s / %s — پاداش ◆ %s" % [UIKit.fa(have), UIKit.fa(info.goal), UIKit.fa(info.reward)]
				var b := UIKit.button("%s: %s\n%s" % [SaveData.index.worlds[w], info.text, status], func() -> void:
					if SaveData.claim_quest(w, q):
						Audio.play("buy")
						refresh_coins()
						_fill(), Vector2(720, 90), 21)
				b.disabled = done or have < int(info.goal)
				_list.add_child(b)

func _play(lines: Array, w: int) -> void:
	App.goto("story", {"lines": lines, "world": w, "next": ["records", {"tab": 2}]})
