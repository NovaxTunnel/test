extends Node
## مسیریاب صفحات با انتقال محو، اطلس گرافیکی، بارگذاری غیرهمزمان و کیفیت تطبیقی.

signal quality_changed

const SCREENS := {
	"menu": "res://scenes/main_menu.tscn", "worlds": "res://scenes/world_map.tscn", "levels": "res://scenes/level_select.tscn",
	"settings": "res://scenes/settings.tscn", "shop": "res://scenes/shop.tscn", "upgrades": "res://scenes/upgrades.tscn",
	"records": "res://scenes/records.tscn", "story": "res://scenes/cutscene.tscn", "game": "res://scenes/game.tscn",
	"controls": "res://scenes/control_editor.tscn",
}

var atlas: Texture2D
var regions := {}
var current: Node
var current_name := ""
var tier := 2 # 0 کم، 1 متوسط، 2 بالا
var _fade: ColorRect
var _busy := false
var _toast: Label
var _frame_acc := 0.0
var _frames := 0
var _slow_windows := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	atlas = load("res://assets/gfx/atlas.png")
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/gfx/atlas.json"))
	for k: String in raw:
		var a: Array = raw[k]
		regions[k] = Rect2(a[0], a[1], a[2], a[3])
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	_fade = ColorRect.new()
	_fade.color = Color(0.02, 0.01, 0.05, 1)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_fade)
	_toast = Label.new()
	_toast.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_toast.position.y = 96
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_theme_font_override("font", load("res://assets/fonts/Vazirmatn-ExtraBold.ttf"))
	_toast.add_theme_font_size_override("font_size", 30)
	_toast.add_theme_color_override("font_color", Color("ffe39a"))
	_toast.add_theme_constant_override("outline_size", 10)
	_toast.add_theme_color_override("font_outline_color", Color("1a1030"))
	_toast.modulate.a = 0
	layer.add_child(_toast)
	SaveData.achievement_unlocked.connect(func(t: String) -> void: toast("★ دستاورد تازه: " + t + "  (+۵۰ بلور)"))
	apply_settings()

func toast(text: String) -> void:
	_toast.text = text
	var tw := create_tween()
	tw.tween_property(_toast, "modulate:a", 1.0, 0.25)
	tw.tween_interval(2.2)
	tw.tween_property(_toast, "modulate:a", 0.0, 0.4)

func apply_settings() -> void:
	Engine.max_fps = int(SaveData.setting("fps"))
	var q: String = SaveData.setting("quality")
	tier = {"low": 0, "medium": 1, "high": 2, "auto": 2}[q]
	Audio.apply_volumes()
	quality_changed.emit()

func region(name: String) -> Rect2:
	return regions.get(name, regions["glow"])

func icon(name: String) -> AtlasTexture:
	var t := AtlasTexture.new()
	t.atlas = atlas
	t.region = region(name)
	return t

func world_bg_path(world: int) -> String:
	return "res://assets/bg/w%02d.jpg" % (world + 1)

## تغییر صفحه؛ منابع سنگین در پس‌زمینه بارگذاری می‌شوند.
func goto(name: String, params := {}) -> void:
	if _busy:
		return
	_busy = true
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.18)
	await tw.finished
	get_tree().paused = false
	var preload_paths: Array[String] = [SCREENS[name]]
	if name == "game":
		var info: Dictionary = SaveData.by_id[params.id]
		var w := int(info.world)
		preload_paths.append_array([world_bg_path(w), "res://assets/gfx/sil%d_0.png" % w, "res://assets/gfx/sil%d_1.png" % w, "res://assets/gfx/fg%d.png" % w])
	for p in preload_paths:
		ResourceLoader.load_threaded_request(p)
	var loaded := {}
	for p in preload_paths:
		while ResourceLoader.load_threaded_get_status(p) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await get_tree().process_frame
		loaded[p] = ResourceLoader.load_threaded_get(p)
	if current:
		current.queue_free()
		await get_tree().process_frame
	current = (loaded[SCREENS[name]] as PackedScene).instantiate()
	current_name = name
	current.set_meta("params", params)
	get_tree().root.add_child(current)
	await get_tree().process_frame
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	create_tween().tween_property(_fade, "color:a", 0.0, 0.25)
	_busy = false

## کیفیت «خودکار»: اگر چند پنجره‌ی پشت‌سرهم کند بود، یک پله کم می‌کند (بافت‌ها دست‌نخورده می‌مانند).
func _process(delta: float) -> void:
	if current_name != "game" or SaveData.setting("quality") != "auto" or get_tree().paused:
		return
	_frame_acc += delta
	_frames += 1
	if _frame_acc >= 3.0:
		var avg := _frame_acc / _frames
		_slow_windows = _slow_windows + 1 if avg > 1.0 / 52.0 else 0
		if _slow_windows >= 2 and tier > 0:
			tier -= 1
			_slow_windows = 0
			quality_changed.emit()
		_frame_acc = 0.0
		_frames = 0
