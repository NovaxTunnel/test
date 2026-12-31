extends Screen

func _ready() -> void:
	var w: int = get_meta("params", {}).get("world", 0)
	back_target = "worlds"
	setup(SaveData.index.worlds[w], w, 0.5)
	Audio.music("menu")
	Audio.ambient("")
	var grid := GridContainer.new()
	grid.columns = 10
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 12)
	var wrap := CenterContainer.new()
	wrap.add_child(grid)
	body.add_child(wrap)
	for i in 20:
		grid.add_child(_cell(w, i, Vector2(104, 112), "★ نگهبان" if i == 19 else UIKit.fa(i + 1)))
	body.add_child(UIKit.label("مراحل ویژه", 28, Color("ffe7b0")))
	var row := UIKit.hbox(18)
	for pair: Array in [[20, "مرحله‌ی مخفی"], [21, "مرحله‌ی پاداش"], [22, "چالش زمان"]]:
		var box := UIKit.vbox(4)
		box.add_child(_cell(w, pair[0], Vector2(300, 104), pair[1]))
		if not SaveData.level_unlocked(w, pair[0]):
			box.add_child(UIKit.label(SaveData.lock_hint(pair[0]), 17, Color("b9aee0")))
		row.add_child(box)
	body.add_child(row)

func _cell(w: int, i: int, size: Vector2, title: String) -> Button:
	var id := SaveData.level_id(w, i)
	var open := SaveData.level_unlocked(w, i)
	var st := SaveData.stars(id)
	var text := title + "\n" + ("★".repeat(st) + "☆".repeat(3 - st) if open else "🔒")
	if not open:
		text = title + "\nقفل"
	if SaveData.data.rank.has(id):
		text += "  " + str(SaveData.data.rank[id])
	var b := UIKit.button(text, func() -> void: App.goto("game", {"id": id}), size, 24 if i != 19 else 19)
	b.disabled = not open
	return b
