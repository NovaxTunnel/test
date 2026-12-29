class_name WorldStreamer
extends Node3D
## Streams detailed chunks around the focus point; distant chunks use a low-detail skyline proxy.

var loaded := {}
var proxies := {}
var queue: Array[Vector2i] = []
var focus := Vector3.ZERO
var radius := 2
var _timer := 0.0
var _builder: ChunkBuilder
var _jobs: Array[Callable] = []
var _building_key := Vector2i(-1, -1)

const BUDGET_USEC := 1600

func _ready() -> void:
	_build_proxies()
	_build_edges()

func _build_proxies() -> void:
	var far_mat := Mats.flat("proxy", Color.WHITE, 0.7, 0.15)
	var lit := Mats.lamp("proxy_windows", Color(1.0, 0.75, 0.4), 1.6)
	var ground := Mats.flat("proxy_ground", Color(0.32, 0.33, 0.33), 0.95)
	for j in City.N:
		for i in City.N:
			var mb := MeshBuilder.new()
			var o := City.origin(i, j)
			var gc := Color.WHITE
			if City.district(i, j) == "B":
				gc = Color(2.2, 1.9, 1.3)
			elif City.district(i, j) == "P":
				gc = Color(0.7, 1.2, 0.6)
			mb.floor_rect(ground, o.x - City.ROAD, o.z - City.ROAD, o.x + City.CS - City.ROAD, o.z + City.CS - City.ROAD, -0.2, gc)
			var rng := RandomNumberGenerator.new()
			rng.seed = i * 31 + j
			for bd in City.plan(i, j):
				var r: Rect2 = bd.rect
				var h: float = bd.floors * (3.6 if bd.kind == "tower" else 3.3) + (6.0 if bd.kind == "tower" else 1.0)
				var col := Color(0.34, 0.45, 0.55) if bd.kind == "tower" else Color(0.66, 0.56, 0.48).lightened(rng.randf() * 0.25)
				var c := Vector3(r.get_center().x, h * 0.5, r.get_center().y)
				mb.box(far_mat, c, Vector3(r.size.x, h, r.size.y), col, 0.7)
				var floor_y := 4.0
				while floor_y < h - 1.0:
					if rng.randf() < 0.35:
						var w := rng.randf_range(0.2, 0.6) * r.size.x
						var u := rng.randf_range(r.position.x, r.end.x - w)
						for z in [r.position.y - 0.05, r.end.y + 0.05]:
							mb.box(lit, Vector3(u + w * 0.5, floor_y, z), Vector3(w, 0.9, 0.02), Color.WHITE)
					floor_y += 3.4
			var mi := mb.instance(self, false)
			proxies[Vector2i(i, j)] = mi

func _build_edges() -> void:
	# Sea, outer ground and mountain ridge framing the city.
	var mb := MeshBuilder.new()
	var water := ShaderMaterial.new()
	water.shader = load("res://shaders/water.gdshader")
	water.set_shader_parameter("shore_z", City.HALF + 4.0)
	mb.floor_rect(water, -2600, City.HALF + 4.0, 2600, 2600, -0.9)
	var land := Mats.ground("outer", "grass", 0.06, Color(0.75, 0.75, 0.5), 0.0)
	mb.floor_rect(land, -2600, -2600, -City.HALF - City.ROAD, City.HALF, -0.15)
	mb.floor_rect(land, City.HALF + City.ROAD, -2600, 2600, City.HALF, -0.15)
	mb.floor_rect(land, -City.HALF - City.ROAD, -2600, City.HALF + City.ROAD, -City.HALF - City.ROAD, -0.15)
	mb.instance(self, false)
	var ridge := MeshBuilder.new()
	var rock := Mats.flat("mountain", Color(0.33, 0.34, 0.4), 1.0)
	var noise := FastNoiseLite.new()
	noise.seed = 9
	noise.frequency = 0.045
	var steps := 110
	var prev: Array = []
	for s in steps + 1:
		var a := PI * 0.86 + PI * 1.28 * s / steps
		var dir := Vector3(cos(a), 0, sin(a))
		var height := 90.0 + 130.0 * absf(noise.get_noise_1d(s * 3.0)) + 40.0 * noise.get_noise_1d(s * 11.0)
		var cur := [dir * 930.0, dir * 1080.0 + Vector3(0, height * 0.55, 0), dir * 1220.0 + Vector3(0, height, 0)]
		if s > 0:
			ridge.quad(rock, prev[0], cur[0], cur[1], prev[1], Color(0.85, 0.9, 0.75))
			ridge.quad(rock, prev[1], cur[1], cur[2], prev[2], Color(1.3, 1.3, 1.4) if height > 150 else Color.WHITE)
		prev = cur
	ridge.instance(self, false)
	# World boundary walls.
	var body := StaticBody3D.new()
	var limit := City.HALF + City.ROAD
	for e in [[Vector3(-limit - 1, 5, 0), Vector3(2, 10, 1100)], [Vector3(limit + 1, 5, 0), Vector3(2, 10, 1100)],
			[Vector3(0, 5, -limit - 1), Vector3(1100, 10, 2)], [Vector3(0, 5, City.HALF + 1), Vector3(1100, 10, 2)]]:
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = e[1]
		cs.shape = b
		cs.position = e[0]
		body.add_child(cs)
	add_child(body)

func update_focus(p: Vector3, immediate := false) -> void:
	focus = p
	var c := City.chunk_of(p)
	var wanted: Array[Vector2i] = []
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			var k := Vector2i(c.x + dx, c.y + dy)
			if k.x >= 0 and k.y >= 0 and k.x < City.N and k.y < City.N:
				wanted.append(k)
	wanted.sort_custom(func(a, b): return (a - c).length_squared() < (b - c).length_squared())
	queue.clear()
	for k in wanted:
		if not loaded.has(k) and k != _building_key:
			queue.append(k)
	for k in loaded.keys():
		if maxi(absi(k.x - c.x), absi(k.y - c.y)) > radius + 1:
			loaded[k].queue_free()
			loaded.erase(k)
			proxies[k].visible = true
	# "immediate" is kept for compatibility with callers, but chunk generation
	# is always budgeted by _process. Synchronous generation here caused long
	# startup/teleport frame stalls on mobile devices.

## Runs queued build steps until the time budget is spent (always at least one).
func _step(budget: int) -> void:
	var start := Time.get_ticks_usec()
	while true:
		if _jobs.is_empty():
			if queue.is_empty():
				return
			_building_key = queue.pop_front()
			if loaded.has(_building_key):
				continue
			_builder = ChunkBuilder.new()
			_jobs = _builder.jobs(_building_key.x, _building_key.y)
		(_jobs.pop_front() as Callable).call()
		if _jobs.is_empty():
			add_child(_builder.node)
			loaded[_building_key] = _builder.node
			proxies[_building_key].visible = false
			_builder = null
			_building_key = Vector2i(-1, -1)
		if Time.get_ticks_usec() - start >= budget:
			return

func pending() -> int:
	return queue.size() + (0 if _jobs.is_empty() else 1)

func _process(delta: float) -> void:
	_timer += delta
	if _timer > 0.5:
		_timer = 0.0
		update_focus(focus)
	# Keep procedural chunk work from monopolizing a 60 Hz frame.
	var frame_budget := 700 if delta > 0.019 else BUDGET_USEC
	_step(frame_budget)

func _exit_tree() -> void:
	if _builder:
		_builder.node.free()
