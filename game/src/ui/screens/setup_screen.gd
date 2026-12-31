extends Control
## Pet selection before an offline match.

var chosen := 0
var preview: PetPreview
var info: VBoxContainer
var go: Button
var element := ""

func _ready() -> void:
	if Game.setup.mode == "challenge":
		element = Game.challenge(Game.setup.challenge).element
	chosen = Save.data.selected
	if element != "" and PetDB.get_pet(chosen).element != element:
		for id in Save.data.owned:
			if PetDB.get_pet(id).element == element:
				chosen = id
				break
	var v := UI.page(self, "پت خود را انتخاب کن", on_back)
	var row := UI.hbox(20)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(row)

	var browser := PetBrowser.new().setup(chosen, {"owned_only": true, "locked_element": element, "columns": 4})
	browser.picked.connect(_pick)
	row.add_child(browser)

	var mid := UI.vbox(10)
	mid.custom_minimum_size.x = 330
	row.add_child(mid)
	preview = PetPreview.new()
	mid.add_child(preview)
	go = UI.button("شروع مبارزه", func():
		Save.data.selected = chosen
		Save.save_game()
		Game.start_battle(chosen), UI.PINK, 34, Vector2(300, 84))
	mid.add_child(go)

	info = UI.vbox(10)
	var sc := UI.scroll(info)
	sc.custom_minimum_size.x = 390
	sc.size_flags_horizontal = Control.SIZE_FILL
	row.add_child(sc)
	_pick(chosen)

func _pick(id: int) -> void:
	chosen = id
	var p := PetDB.get_pet(id)
	go.disabled = not Save.owns(id) or (element != "" and p.element != element)
	preview.show_pet(p, Save.pet_stage(id), Save.cosmetic(id))
	for c in info.get_children():
		c.queue_free()
	info.add_child(PetInfo.header(p))
	info.add_child(PetInfo.stats(p, Save.pet_level(id), Save.pet_stage(id)))
	info.add_child(PetInfo.abilities(p, Save.cosmetic(id).alt))

func on_back() -> void:
	Game.goto("arena" if Game.setup.mode in ["ai", "survival", "boss", "practice"] else "modes")
