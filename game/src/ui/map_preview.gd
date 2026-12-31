class_name MapPreview
extends Control
## Small top-down visual of the selected arena, for the map picker.

var arena_id := "forest"

func _ready() -> void:
	custom_minimum_size = Vector2(220, 150)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	queue_redraw()

func _draw() -> void:
	var a := ArenaDefs.get_def(arena_id)
	var center := size * 0.5
	var radius := minf(size.x, size.y) * 0.43
	draw_circle(center, radius + 4.0, Color(0.05, 0.07, 0.12, 0.9))
	draw_circle(center, radius, a.a)
	draw_arc(center, radius, 0.0, TAU, 72, a.c, 3.0, true)
	for ob in ArenaDefs.obstacles(arena_id):
		var pos: Vector2 = center + Vector2(ob[0].x, ob[0].y) * (radius / ArenaDefs.RADIUS)
		var r: float = maxf(4.0, float(ob[1]) * radius / ArenaDefs.RADIUS)
		draw_circle(pos, r + 2.0, Color(0.05, 0.06, 0.1, 0.75))
		draw_circle(pos, r, a.c)
	draw_circle(center + Vector2(0, radius * 0.55), 6.0, Color(0.25, 0.8, 1.0))
	draw_circle(center - Vector2(0, radius * 0.55), 6.0, Color(1.0, 0.35, 0.4))
