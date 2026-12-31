extends Control

func _ready() -> void:
	var v := UI.page(self, "مجموعه‌ی پت‌ها", on_back)
	v.add_child(UI.label("%s از %s پت در مجموعه‌ی توست. برای دیدن جزئیات، روی هر پت بزن." % [Fa.num(Save.data.owned.size()), Fa.num(PetDB.count())], 24, UI.MUTED))
	var start: int = Game.args.get("pet", Save.data.selected)
	var browser := PetBrowser.new().setup(start, {"columns": 8})
	browser.picked.connect(func(id): Game.goto("detail", {"pet": id}))
	v.add_child(browser)

func on_back() -> void:
	Game.goto("menu")
