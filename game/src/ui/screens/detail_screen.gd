extends Control
## Pet details: purchase, upgrade, evolve and cosmetics.

const SKINS := ["اصلی", "درخشان", "شبانه", "زرین"]
const HATS := {"none": "هیچ", "crown": "تاج", "cap": "کلاه", "flower": "گل", "halo": "هاله", "scarf": "شال", "glasses": "عینک"}

var id := 0
var preview: PetPreview

func _ready() -> void:
	id = Game.args.get("pet", 0)
	var p := PetDB.get_pet(id)
	var v := UI.page(self, "جزئیات و ارتقا", on_back)
	var row := UI.hbox(22)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(row)

	var left := UI.vbox(10)
	left.custom_minimum_size.x = 420
	var sl := UI.scroll(left)
	sl.size_flags_horizontal = Control.SIZE_FILL
	sl.custom_minimum_size.x = 440
	row.add_child(sl)
	left.add_child(PetInfo.header(p))
	left.add_child(UI.paragraph(p.description, 21))
	left.add_child(PetInfo.stats(p, Save.pet_level(id), Save.pet_stage(id)))
	left.add_child(UI.label("سطح %s از %s · مرحله‌ی تکامل %s از ۳" % [Fa.num(Save.pet_level(id)), Fa.num(Save.MAX_LEVEL), Fa.num(Save.pet_stage(id))], 23, UI.GOLD))
	if not Save.owns(id):
		left.add_child(UI.button("خرید · " + Fa.num(PetDB.PRICES[p.rarity]) + " سکه", func(): _try(Save.buy(id), "سکه‌ی کافی نداری."), UI.GREEN))
	else:
		var up := UI.button("ارتقا · " + Fa.num(Save.upgrade_cost(id)) + " سکه", func(): _try(Save.upgrade(id), "سکه‌ی کافی نداری."), UI.BLUE)
		up.disabled = Save.pet_level(id) >= Save.MAX_LEVEL
		left.add_child(up)
		if Save.pet_stage(id) < 3:
			var need: int = Save.EVOLVE_LEVELS[Save.pet_stage(id) + 1]
			var ev := UI.button("تکامل · " + Fa.num(Save.evolve_cost(id)) + " سکه" if Save.can_evolve(id) else "تکامل در سطح " + Fa.num(need), func(): _try(Save.evolve(id), "سکه‌ی کافی نداری."), Color(0.85, 0.55, 0.15))
			ev.disabled = not Save.can_evolve(id)
			left.add_child(ev)
		left.add_child(UI.button("انتخاب به عنوان همراه", func():
			Save.data.selected = id
			Save.save_game()
			UI.toast(self, p.display_name + " حالا همراه توست.", UI.GREEN), UI.PINK))

	var mid := UI.vbox(8)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(mid)
	preview = PetPreview.new()
	mid.add_child(preview)
	preview.show_pet(p, Save.pet_stage(id), Save.cosmetic(id))
	var stages := UI.hbox(8)
	stages.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.add_child(stages)
	for s in [1, 2, 3]:
		stages.add_child(UI.button("شکل " + Fa.num(s), func(): preview.show_pet(p, s, Save.cosmetic(id)), Color(0.3, 0.26, 0.55), 20, Vector2(100, 52)))
	stages.add_child(UI.button("صدا", func(): Audio.voice(p, 0.0), UI.VIOLET, 20, Vector2(90, 52)))
	if Save.owns(id):
		var cos := Save.cosmetic(id)
		var look := UI.hbox(10)
		look.alignment = BoxContainer.ALIGNMENT_CENTER
		mid.add_child(look)
		look.add_child(UI.button("رنگ: " + SKINS[cos.skin], func(): _cosmetic("skin", (cos.skin + 1) % SKINS.size()), UI.VIOLET, 22, Vector2(190, 60)))
		var keys := HATS.keys()
		look.add_child(UI.button("زیور: " + HATS[cos.hat], func(): _cosmetic("hat", keys[(keys.find(cos.hat) + 1) % keys.size()]), UI.VIOLET, 22, Vector2(190, 60)))
		look.add_child(UI.button("ویژه‌ی دوم" if cos.alt else "ویژه‌ی اول", func(): _cosmetic("alt", not cos.alt), UI.BLUE, 22, Vector2(190, 60)))

	var right := UI.scroll(PetInfo.abilities(p, Save.cosmetic(id).alt))
	right.size_flags_horizontal = Control.SIZE_FILL
	right.custom_minimum_size.x = 390
	row.add_child(right)

func _cosmetic(key: String, value: Variant) -> void:
	Save.set_cosmetic(id, key, value)
	Game.goto("detail", {"pet": id})

func _try(ok: bool, error: String) -> void:
	if ok:
		Audio.ui("reward")
		Game.goto("detail", {"pet": id})
	else:
		Audio.ui("error")
		UI.toast(self, error)

func on_back() -> void:
	Game.goto("collection", {"pet": id})
