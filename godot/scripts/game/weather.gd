class_name Weather
extends Node2D
## آب‌وهوای هر دنیا در فضای صفحه (باران، برف، برگ، اخگر، کرم شب‌تاب...) با MultiMesh از اطلس.

# [ناحیه اطلس، تعداد، رنگ، سرعت x، سرعت y، اندازه، نوسان]
const KINDS := [
	["leaf", 36, "9fdc7a", -40, 55, 14, 30], ["dot", 60, "e8c98a", 45, 8, 6, 14], ["dot", 140, "ffffff", -30, 80, 7, 26],
	["dot", 70, "ff9a3c", 14, -70, 7, 22], ["rain", 160, "b8d4ff", -160, 920, 24, 0], ["glow", 36, "9dffcf", 0, -6, 18, 40],
	["glow", 40, "c0486a", 30, -10, 26, 20], ["leaf", 40, "ffd8ec", -90, 30, 12, 40], ["dot", 90, "cfc8b4", -20, 28, 6, 20],
	["dot", 90, "ffe7a0", 0, -36, 6, 30],
]
var _mm: MultiMesh
var _p := PackedVector2Array()
var _z := PackedFloat32Array()
var _k: Array
var _t := 0.0
var _last_cam := Vector2.ZERO
var camera_pos := Vector2.ZERO
var quality := 1.0

func setup(world: int) -> void:
	_k = KINDS[world]
	var r: Rect2 = App.region(_k[0])
	var ts := App.atlas.get_size()
	var mesh := ArrayMesh.new()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	var hs := Vector2(r.size.x / r.size.y, 1.0) * 0.5
	arr[Mesh.ARRAY_VERTEX] = PackedVector2Array([-hs, Vector2(hs.x, -hs.y), hs, Vector2(-hs.x, hs.y)])
	var a := r.position / ts
	var b := r.end / ts
	arr[Mesh.ARRAY_TEX_UV] = PackedVector2Array([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)])
	arr[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_2D
	_mm.mesh = mesh
	_mm.instance_count = _k[1]
	var inst := MultiMeshInstance2D.new()
	inst.multimesh = _mm
	inst.texture = App.atlas
	inst.modulate = Color(_k[2])
	add_child(inst)
	var view := get_viewport_rect().size
	for i in _k[1]:
		_p.append(Vector2(randf() * view.x, randf() * view.y))
		_z.append(randf_range(0.35, 1.0))

func _process(delta: float) -> void:
	if _mm == null:
		return
	_t += delta
	var view := get_viewport_rect().size
	var drift := camera_pos - _last_cam
	_last_cam = camera_pos
	if drift.length() > 200.0:
		drift = Vector2.ZERO
	var n := int(_mm.instance_count * quality)
	_mm.visible_instance_count = n
	var rot := 0.17 if _k[0] == "rain" else 0.0
	for i in n:
		var z := _z[i]
		var sway := sin(_t * 1.7 + i) * float(_k[6])
		var p := _p[i] + (Vector2(_k[3] + sway, _k[4]) * delta - drift * 0.6) * z
		p.x = fposmod(p.x + 40.0, view.x + 80.0) - 40.0
		p.y = fposmod(p.y + 40.0, view.y + 80.0) - 40.0
		_p[i] = p
		var s: float = _k[5] * z
		if _k[0] == "glow":
			s *= 0.6 + 0.4 * sin(_t * 3.0 + i * 2.0)
		var ang := rot if _k[0] != "leaf" else _t * (1.0 + z) + i
		_mm.set_instance_transform_2d(i, Transform2D(ang, Vector2(s, s), 0.0, p))
