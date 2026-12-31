extends SceneTree
func _init() -> void:
	for w in 10:
		var img := Image.load_from_file("res://assets/bg/w%02d.jpg" % (w + 1))
		img.resize(360, int(360.0 * img.get_height() / img.get_width()), Image.INTERPOLATE_LANCZOS)
		img.save_jpg("res://assets/bg/thumb%02d.jpg" % (w + 1), 0.85)
	quit()
