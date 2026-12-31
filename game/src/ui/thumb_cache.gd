extends Node
## Renders pet portraits one per frame and caches them. Autoload "Thumbs".

signal ready_thumb(id: int)

var cache := {}
var queue: Array[int] = []
var _vp: SubViewport
var _holder: Node3D
var _current := -1
var _wait := 0

func _ready() -> void:
	_vp = SubViewport.new()
	_vp.size = Vector2i(192, 192)
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = Viewport.MSAA_2X
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)
	_holder = PetPreview.studio(_vp, false)

func get_thumb(id: int) -> Texture2D:
	if cache.has(id):
		return cache[id]
	if not queue.has(id):
		queue.append(id)
	return null

func _process(_delta: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _current >= 0:
		_wait -= 1
		if _wait <= 0:
			var img := _vp.get_texture().get_image()
			if img and not img.is_empty():
				cache[_current] = ImageTexture.create_from_image(img)
				ready_thumb.emit(_current)
			for c in _holder.get_children():
				c.queue_free()
			_current = -1
		return
	if queue.is_empty():
		return
	_current = queue.pop_front()
	var m := PetModel.create(PetDB.get_pet(_current))
	m.animate(0.0, 0.0)
	_holder.add_child(m)
	_holder.rotation.y = 0.5
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_wait = 2
