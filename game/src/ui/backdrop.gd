class_name Backdrop
extends Control
## Animated gradient with drifting motes behind menu screens.

var t := 0.0
var motes: Array = []

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if Game.is_tv_build():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 34:
		motes.append([rng.randf(), rng.randf(), rng.randf_range(3, 11), rng.randf_range(0.01, 0.05), Elements.color(Elements.ORDER[i % 12])])

func _process(delta: float) -> void:
	if Game.is_tv_build():
		return
	t += delta
	queue_redraw()

func _draw() -> void:
	var pts := PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)])
	draw_polygon(pts, PackedColorArray([UI.BG_TOP, UI.BG_TOP.lerp(Color(0.3, 0.1, 0.4), 0.5), UI.BG_BOTTOM, UI.BG_BOTTOM]))
	for m in motes:
		var p := Vector2(fposmod(m[0] + sin(t * 0.2 + m[1] * 9.0) * 0.03, 1.0), fposmod(m[1] - t * m[3], 1.0)) * size
		var c: Color = m[4]
		draw_circle(p, m[2] * 2.4, Color(c, 0.06))
		draw_circle(p, m[2] * 0.6, Color(c, 0.4))
