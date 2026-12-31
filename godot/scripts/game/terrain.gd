class_name Terrain
extends Node2D
## زمین تکه‌تکه (Chunk): هر تکه فقط یک بار رسم می‌شود (دستورها در GPU کش می‌شوند)
## و تکه‌های بیرون از دید پنهان‌اند. همه از یک اطلس → Draw Call بسیار کم.

const T := 48.0
const CHUNK := 12

class Chunk extends Node2D:
	var level: LevelData
	var x0 := 0
	var x1 := 0
	var world := 0

	func _r(name: String, rect: Rect2, mod := Color.WHITE) -> void:
		draw_texture_rect_region(App.atlas, rect, App.region(name), mod)

	func _box(rect: Rect2, color: Color) -> void:
		draw_texture_rect_region(App.atlas, rect, App.region("white").grow(-2.0), color)

	func _is_ground(x: int, y: int) -> bool:
		var c := level.tile(x, y)
		return c == LevelData.SOLID or c == LevelData.FAKE or c == LevelData.BOUNCE or c == LevelData.ICE

	func _draw() -> void:
		var ts := Vector2(T, T)
		for x in range(x0, x1):
			var depth := 0
			for y in level.height:
				var c := level.tile(x, y)
				var p := Vector2(x, y) * T
				var h := (x * 73 + y * 151) % 97
				if _is_ground(x, y):
					depth += 1
					var shade := clampf(1.12 - depth * 0.085, 0.55, 1.0)
					var mod := Color(shade, shade, shade)
					if c == LevelData.FAKE:
						mod = Color(shade * 1.3, shade * 1.25, shade * 1.4)
					if c == LevelData.ICE:
						_r("ice", Rect2(p, ts))
						continue
					_r("fill%d_%d" % [world, h % 3], Rect2(p, ts), mod)
					var rim := Color(0, 0, 0, 0.55)
					if x > 0 and not _is_ground(x - 1, y):
						_box(Rect2(p, Vector2(4, T)), rim)
					if x < level.width - 1 and not _is_ground(x + 1, y):
						_box(Rect2(p + Vector2(T - 4, 0), Vector2(4, T)), rim)
					if y < level.height - 1 and not _is_ground(x, y + 1):
						_box(Rect2(p + Vector2(0, T - 5), Vector2(T, 5)), rim)
					if c == LevelData.BOUNCE:
						_r("bounce", Rect2(p + Vector2(0, -7), Vector2(48, 24)))
					elif y > 0 and not _is_ground(x, y - 1):
						_r("top%d_%d" % [world, h % 3], Rect2(p + Vector2(0, -7), Vector2(48, 20)))
				else:
					depth = 0
					match c:
						LevelData.ONEWAY:
							_r("plat%d" % world, Rect2(p + Vector2(0, -2), Vector2(48, 18)))
						LevelData.SPIKE:
							_r("spike", Rect2(p, ts))
						LevelData.SPIKE_DOWN:
							draw_set_transform(p + Vector2(0, T), 0.0, Vector2(1, -1))
							_r("spike", Rect2(Vector2.ZERO, ts))
							draw_set_transform(Vector2.ZERO)
						LevelData.VINE:
							_r("vine", Rect2(p, ts))

var chunks: Array[Chunk] = []
var occluders: Array[LightOccluder2D] = []

func build(level: LevelData, world: int) -> void:
	for x0 in range(0, level.width, CHUNK):
		var c := Chunk.new()
		c.level = level
		c.world = world
		c.x0 = x0
		c.x1 = mini(x0 + CHUNK, level.width)
		add_child(c)
		chunks.append(c)
	# تزئینات: داخل تکه‌ی خودشان تا با آن پنهان شوند.
	for d: Dictionary in level.decos:
		var i := clampi(int(d.pos.x / T / CHUNK), 0, chunks.size() - 1)
		var s := Sprite2D.new()
		s.texture = App.icon("deco%d_%d" % [world, d.kind])
		s.centered = false
		var sc := 0.55 + 0.25 * fposmod(d.pos.x * 0.013, 1.0)
		s.scale = Vector2(sc, sc)
		s.position = d.pos - Vector2(56, 124) * sc + Vector2(0, 2)
		chunks[i].add_child(s)
	_build_occluders(level)

## سایه‌افکن‌های ساده برای کیفیت «بالا»: نوارهای افقی سطح زمین.
func _build_occluders(level: LevelData) -> void:
	for y in range(1, level.height):
		var run := -1
		for x in level.width + 1:
			var surf := x < level.width and level.tile(x, y) == LevelData.SOLID and level.tile(x, y - 1) != LevelData.SOLID
			if surf and run < 0:
				run = x
			elif (not surf or x - run >= CHUNK) and run >= 0:
				var poly := OccluderPolygon2D.new()
				var a := Vector2(run * T, y * T + 14)
				var b := Vector2(x * T, y * T + 40)
				poly.polygon = PackedVector2Array([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)])
				var o := LightOccluder2D.new()
				o.occluder = poly
				add_child(o)
				occluders.append(o)
				run = x if surf else -1

func cull(view: Rect2) -> void:
	for c in chunks:
		var a := c.x0 * T
		var vis := a < view.end.x + 64 and c.x1 * T > view.position.x - 64
		if vis != c.visible:
			c.visible = vis
	for o in occluders:
		var x: float = o.occluder.polygon[0].x
		var vis := x < view.end.x + 200 and x > view.position.x - 800
		if vis != o.visible:
			o.visible = vis
