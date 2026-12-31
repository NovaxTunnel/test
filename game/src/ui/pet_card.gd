class_name PetCard
extends Button
## Tile in the collection grid.

var pet: PetDef
var selected := false
var locked := false

func setup(p: PetDef, show_lock := true) -> PetCard:
	pet = p
	locked = show_lock and not Save.owns(p.id)
	custom_minimum_size = Vector2(176, 208)
	mouse_filter = Control.MOUSE_FILTER_PASS # lets the list scroll under the finger
	focus_mode = Control.FOCUS_NONE
	for s in ["normal", "hover", "pressed", "focus"]:
		add_theme_stylebox_override(s, StyleBoxEmpty.new())
	Thumbs.ready_thumb.connect(func(id): if id == pet.id: queue_redraw())
	return self

func _draw() -> void:
	var c := Elements.color(pet.element)
	draw_style_box(UI.box(c.darkened(0.55), 24, UI.GOLD if selected else PetDB.RARITY_COLORS[pet.rarity], 6 if selected else 3, 6), Rect2(Vector2.ZERO, size))
	draw_circle(Vector2(size.x / 2, 84), 70, Color(c, 0.45))
	var tex := Thumbs.get_thumb(pet.id)
	if tex:
		draw_texture_rect(tex, Rect2(Vector2(size.x / 2 - 88, -2), Vector2(176, 176)), false, Color(0.35, 0.33, 0.45) if locked else Color.WHITE)
	var font := get_theme_default_font()
	draw_string_outline(font, Vector2(4, 172), pet.display_name, HORIZONTAL_ALIGNMENT_CENTER, size.x - 8, 21, 7, Color(0.05, 0.02, 0.12), TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_RTL)
	draw_string(font, Vector2(4, 172), pet.display_name, HORIZONTAL_ALIGNMENT_CENTER, size.x - 8, 21, Color.WHITE, TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_RTL)
	var sub = ("%s سکه" % Fa.num(PetDB.PRICES[pet.rarity])) if locked else (PetDB.RARITY_NAMES[pet.rarity] + " · سطح " + Fa.num(Save.pet_level(pet.id)))
	draw_string(font, Vector2(4, 198), sub, HORIZONTAL_ALIGNMENT_CENTER, size.x - 8, 18, UI.GOLD if locked else PetDB.RARITY_COLORS[pet.rarity], TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_RTL)
