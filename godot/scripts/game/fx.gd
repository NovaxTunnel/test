class_name FxPool
extends MultiMeshInstance2D
## استخر ثابت ذرات: یک MultiMesh، یک Draw Call، بدون ساخت یا حذف Node در حین بازی.

var capacity := 400
var pos := PackedVector2Array()
var vel := PackedVector2Array()
var life := PackedFloat32Array()
var max_life := PackedFloat32Array()
var siz := PackedFloat32Array()
var grav := PackedFloat32Array()
var col := PackedColorArray()
var _head := 0
var _alive := 0
var density := 1.0

static func soft_texture() -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	t.width = 32
	t.height = 32
	return t

func _init(p_capacity := 400) -> void:
	capacity = p_capacity
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_colors = true
	mm.mesh = q
	mm.instance_count = capacity
	mm.visible_instance_count = 0
	multimesh = mm
	texture = soft_texture()
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = m
	pos.resize(capacity); vel.resize(capacity); life.resize(capacity); max_life.resize(capacity)
	siz.resize(capacity); grav.resize(capacity); col.resize(capacity)

func emit(p: Vector2, v: Vector2, t: float, s: float, c: Color, g := 0.0) -> void:
	var i := _head
	_head = (_head + 1) % capacity
	pos[i] = p; vel[i] = v; life[i] = t; max_life[i] = t; siz[i] = s; col[i] = c; grav[i] = g

func burst(p: Vector2, n: int, c: Color, speed: float, t: float, s: float, g := 500.0) -> void:
	for i in int(n * density):
		var a := randf() * TAU
		emit(p, Vector2(cos(a), sin(a)) * speed * randf_range(0.3, 1.0), t * randf_range(0.6, 1.2), s * randf_range(0.6, 1.4), c, g)

func _process(delta: float) -> void:
	var n := 0
	var mm := multimesh
	for i in capacity:
		var l := life[i]
		if l <= 0.0:
			continue
		l -= delta
		life[i] = l
		if l <= 0.0:
			continue
		var v := vel[i]
		v.y += grav[i] * delta
		vel[i] = v
		var p := pos[i] + v * delta
		pos[i] = p
		var k := l / max_life[i]
		var s := siz[i] * (0.35 + 0.65 * k)
		mm.set_instance_transform_2d(n, Transform2D(Vector2(s, 0), Vector2(0, s), p))
		var c := col[i]
		c.a *= minf(1.0, k * 2.0)
		mm.set_instance_color(n, c)
		n += 1
	mm.visible_instance_count = n
