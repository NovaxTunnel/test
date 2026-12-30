extends Screen

var _grid: GridContainer

func _ready() -> void:
	setup("ارتقای توانایی‌ها", 5, 0.55)
	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.add_theme_constant_override("h_separation", 16)
	_grid.add_theme_constant_override("v_separation", 14)
	body.add_child(UIKit.scroller(_grid))
	_fill()

func _fill() -> void:
	for c in _grid.get_children():
		c.queue_free()
	for k: String in SaveData.UPGRADES:
		var u: Dictionary = SaveData.UPGRADES[k]
		var lv := SaveData.upgrade(k)
		var panel := PanelContainer.new()
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var h := UIKit.hbox()
		var v := UIKit.vbox(2)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(UIKit.label("%s   %s" % [u.name, "●".repeat(lv) + "○".repeat(int(u.max) - lv)], 27, Color("ffe7b0")))
		var d := UIKit.label(u.desc, 18, Color("cfc6ec"))
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.custom_minimum_size.x = 340
		v.add_child(d)
		var maxed := lv >= int(u.max)
		var b := UIKit.button("کامل" if maxed else "◆ " + UIKit.fa(u.cost[lv]), func() -> void:
			var ok := SaveData.buy_upgrade(k)
			Audio.play("buy" if ok else "hit")
			if not ok:
				App.toast("بلور کافی نیست")
			refresh_coins()
			_fill(), Vector2(140, 64), 22)
		b.disabled = maxed
		h.add_child(b)
		h.add_child(v)
		panel.add_child(h)
		_grid.add_child(panel)
