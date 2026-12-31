class_name Backdrop
extends Node2D
## لایه‌های Parallax: نقاشی دوردست + دو لایه‌ی سایه‌نما (یا لایه‌ی پیش‌زمینه).

var layers: Array = [] # [texture, factor, base_y_ratio, scale, tint]
var painting: Texture2D
var camera_pos := Vector2.ZERO
var level_size := Vector2(4000, 1152)

func _process(_d: float) -> void:
	queue_redraw()

func _draw() -> void:
	var view := get_viewport_rect().size
	if painting:
		var s := maxf(view.x / painting.get_width(), view.y / painting.get_height()) * 1.14
		var sz := painting.get_size() * s
		var px := clampf(camera_pos.x / maxf(1.0, level_size.x), 0.0, 1.0)
		var py := clampf(camera_pos.y / level_size.y, 0.0, 1.0)
		draw_texture_rect(painting, Rect2(Vector2(-(sz.x - view.x) * px, -(sz.y - view.y) * py), sz), false)
	for l: Array in layers:
		var tex: Texture2D = l[0]
		var sc: float = l[3]
		var w := tex.get_width() * sc
		var h := tex.get_height() * sc
		var y: float = view.y * l[2] - h - (camera_pos.y - level_size.y * 0.66) * l[1] * 0.45
		var x := fposmod(-camera_pos.x * l[1], w) - w
		while x < view.x:
			draw_texture_rect(tex, Rect2(x, y, w + 1.0, h), false, l[4])
			x += w
