extends Screen
## فروشگاه داخلی فقط با ارز بازی (بدون پرداخت واقعی).

var _list: VBoxContainer

func _ready() -> void:
	setup("فروشگاه", 1, 0.55)
	_list = UIKit.vbox(14)
	body.add_child(UIKit.scroller(_list))
	_fill()

func _fill() -> void:
	for c in _list.get_children():
		c.queue_free()
	_list.add_child(UIKit.button("طلسم احیا  ×%s   —   خرید ◆ ۸۰" % UIKit.fa(SaveData.data.charms), func() -> void:
		_after(SaveData.buy_charm()), Vector2(520, 72)))
	_list.add_child(UIKit.label("شال‌ها (رنگ شال و ردِ جهش)", 28, Color("ffe7b0")))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	for k: String in SaveData.SKINS:
		var s: Dictionary = SaveData.SKINS[k]
		var owned: bool = k in SaveData.data.skins
		var status := "پوشیده‌ای" if SaveData.data.skin == k else ("پوشیدن" if owned else "◆ " + UIKit.fa(s.cost))
		var b := UIKit.button("%s\n%s" % [s.name, status], func() -> void: _after(SaveData.buy_skin(k)), Vector2(270, 100))
		b.add_theme_color_override("font_color", Color(s.color).lightened(0.3))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(b)
	_list.add_child(grid)

func _after(ok: bool) -> void:
	Audio.play("buy" if ok else "hit", 1.0, 0.0 if ok else -10.0)
	if not ok:
		App.toast("بلور کافی نیست")
	refresh_coins()
	_fill()
