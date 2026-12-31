class_name PetBrowser
extends VBoxContainer
## Element filter plus scrollable card grid. Cards are paged per element so only
## a handful of portraits are rendered at a time.

signal picked(id: int)

var element := "fire"
var locked_element := ""
var owned_only := false
var show_lock := true
var selected := 0
var grid: GridContainer
var tabs: Array = []
var columns := 4

func setup(initial: int, opts := {}) -> PetBrowser:
	selected = initial
	for k in opts:
		set(k, opts[k])
	element = locked_element if locked_element != "" else PetDB.get_pet(initial).element
	add_theme_constant_override("separation", 10)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	if locked_element == "" and not owned_only:
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 8)
		flow.add_theme_constant_override("v_separation", 8)
		add_child(flow)
		for e in Elements.ORDER:
			var b := UI.button(Elements.title(e), func(): _set_element(e), Elements.color(e).darkened(0.35), 22, Vector2(104, 52))
			flow.add_child(b)
			tabs.append([e, b])
	grid = GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	add_child(UI.scroll(grid))
	_fill()
	return self

func _set_element(e: String) -> void:
	element = e
	_fill()

func _fill() -> void:
	for t in tabs:
		t[1].modulate = Color.WHITE if t[0] == element else Color(0.7, 0.7, 0.75, 0.75)
	for c in grid.get_children():
		grid.remove_child(c)
		c.queue_free()
	Thumbs.queue.clear()
	for p in PetDB.all():
		var by_element := not owned_only or locked_element != ""
		if (by_element and p.element != element) or (owned_only and not Save.owns(p.id)):
			continue
		var card := PetCard.new().setup(p, show_lock)
		card.selected = p.id == selected
		card.pressed.connect(func():
			Audio.voice(p)
			selected = p.id
			for c in grid.get_children():
				c.selected = c.pet.id == selected
				c.queue_redraw()
			picked.emit(p.id))
		grid.add_child(card)
	if grid.get_child_count() == 0:
		grid.add_child(UI.label("هنوز پتی از این تیره نداری.", 26, UI.MUTED))
