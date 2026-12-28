extends Node
## Boot scene: Persian loading screen with threaded asset loading, then the world.

const ASSETS := [
	"res://assets/vehicles/concept/CarConcept.glb",
	"res://assets/characters/m1/m1.fbx", "res://assets/characters/f1/f1.fbx", "res://assets/characters/m2/m2.fbx",
	"res://assets/characters/f2/f2.fbx", "res://assets/characters/m3/m3.fbx", "res://assets/characters/f3/f3.fbx",
	"res://assets/characters/anims.res",
	"res://assets/props/painted_wooden_bench/painted_wooden_bench.gltf", "res://assets/props/metal_trash_can/metal_trash_can.gltf",
	"res://assets/props/fire_hydrant/fire_hydrant.gltf", "res://assets/props/concrete_road_barrier_02/concrete_road_barrier_02.gltf",
]

var world: GameWorld
var _layer := CanvasLayer.new()
var _bar := ProgressBar.new()
var _cache: Array = []
var _building := false

func _ready() -> void:
	for path in ASSETS:
		ResourceLoader.load_threaded_request(path)
	_layer.layer = 10
	add_child(_layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.theme = UI.theme()
	_layer.add_child(root)
	var bg := TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, Color(0.02, 0.05, 0.12))
	grad.set_color(1, Color(0.05, 0.3, 0.36))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_to = Vector2(0, 1)
	bg.texture = tex
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	root.add_child(bg)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(cc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 22)
	cc.add_child(v)
	v.add_child(UI.label(tr("GAME_TITLE"), 88, UI.GOLD, "Black"))
	v.add_child(UI.label(tr("LOADING"), 28))
	_bar.custom_minimum_size = Vector2(620, 12)
	_bar.show_percentage = false
	_bar.add_theme_stylebox_override("background", UI.box(Color(1, 1, 1, 0.12), 6, Color.TRANSPARENT, 0, 0))
	_bar.add_theme_stylebox_override("fill", UI.box(UI.ACCENT, 6, Color.TRANSPARENT, 0, 0))
	v.add_child(_bar)
	v.add_child(UI.label(tr("TIP_%d" % randi_range(1, 4)), 22, Color(0.7, 0.85, 0.9)))

func _process(_delta: float) -> void:
	if world or _building:
		return
	var total := 0.0
	var finished := true
	for path in ASSETS:
		var progress := []
		var status := ResourceLoader.load_threaded_get_status(path, progress)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			finished = false
			total += progress[0]
		else:
			total += 1.0
	_bar.value = total / ASSETS.size() * 90.0
	if finished:
		_building = true
		for path in ASSETS:
			_cache.append(ResourceLoader.load_threaded_get(path))
		_bar.value = 95.0
		await get_tree().process_frame
		await get_tree().process_frame
		world = GameWorld.new()
		add_child(world)
		_layer.queue_free()
