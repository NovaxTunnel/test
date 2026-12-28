class_name Traffic
extends Node3D
## Pooled lane-following traffic that obeys signals and yields to obstacles.

var cars: Array = []
var focus := Vector3.ZERO
var obstacles: Array[Vector3] = []
var rng := RandomNumberGenerator.new()
var clock := 0.0

func _ready() -> void:
	rng.seed = 42

func set_count(n: int) -> void:
	while cars.size() < n:
		cars.append(_make(cars.size()))
	while cars.size() > n:
		var c: Dictionary = cars.pop_back()
		c.body.queue_free()

func nearest_vehicle(pos: Vector3, radius := 4.0) -> Dictionary:
	var best: Dictionary = {}
	var best_distance := radius
	for c in cars:
		if not c.alive:
			continue
		var d: float = c.body.position.distance_to(pos)
		if d < best_distance:
			best_distance = d
			best = c
	return best

func take_vehicle(pos: Vector3, radius := 4.0) -> Dictionary:
	var c := nearest_vehicle(pos, radius)
	if c.is_empty():
		return {}
	var result := {"position": c.body.position, "yaw": c.body.rotation.y, "type": c.type, "color": c.color}
	cars.erase(c)
	c.body.queue_free()
	return result

func _make(i: int) -> Dictionary:
	var body := AnimatableBody3D.new()
	body.collision_layer = 8
	body.collision_mask = 0
	body.sync_to_physics = false
	var taxi := i % 5 == 0
	var type: int = 0 if taxi else [0, 1, 2, 3, 0, 1][i % 6]
	var color: Color = Color(0.95, 0.68, 0.02) if taxi else CarModels.PAINTS[(i * 3 + 1) % CarModels.PAINTS.size()]
	var model := CarModels.build(type, color, true, taxi)
	body.add_child(model)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.9, 1.3, model.get_meta("length"))
	cs.shape = shape
	cs.position.y = 0.8
	body.add_child(cs)
	add_child(body)
	var c := {"body": body, "model": model, "type": type, "color": color, "from": Vector2i.ZERO, "to": Vector2i(1, 0), "s": 0.0, "speed": 8.0, "turn": [], "tt": 0.0, "alive": false, "wait": 0.0, "spin": 0.0}
	return c

static func node_pos(n: Vector2i) -> Vector3:
	return City.line_pos(n.x, n.y)

static func valid(n: Vector2i) -> bool:
	return n.x >= 0 and n.x <= City.N and n.y >= 0 and n.y <= City.COAST_K

static func dir_of(a: Vector2i, b: Vector2i) -> Vector3:
	return Vector3(b.x - a.x, 0, b.y - a.y)

static func lane_offset(d: Vector3) -> Vector3:
	return d.cross(Vector3.UP) * 3.5

func green(node: Vector2i, along_x: bool) -> bool:
	var phase := fposmod(clock + (node.x * 3 + node.y * 5) * 1.7, 18.0)
	return (phase < 8.0) if along_x else (phase >= 9.0 and phase < 17.0)

func _respawn(c: Dictionary) -> void:
	for attempt in 12:
		var n := Vector2i(int(round((focus.x + City.HALF) / City.CS)) + rng.randi_range(-2, 2), int(round((focus.z + City.HALF) / City.CS)) + rng.randi_range(-2, 2))
		if not valid(n):
			continue
		var nb: Vector2i = n + [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)][rng.randi_range(0, 3)]
		if not valid(nb):
			continue
		var d := dir_of(n, nb)
		var s := rng.randf_range(12.0, City.CS - 14.0)
		var p := node_pos(n) + d * s + lane_offset(d)
		var dist := p.distance_to(focus)
		if dist < 28.0 or dist > 170.0:
			continue
		if cars.any(func(o): return o.alive and o.body.position.distance_to(p) < 10.0):
			continue
		c.from = n
		c.to = nb
		c.s = s
		c.turn = []
		c.alive = true
		c.speed = 6.0
		c.body.position = p
		c.body.rotation.y = atan2(d.x, d.z)
		c.body.visible = true
		return

func _blocked(c: Dictionary, p: Vector3, fwd: Vector3) -> bool:
	for q in obstacles:
		var rel := q - p
		var ahead := rel.dot(fwd)
		if ahead > 0.5 and ahead < 5.0 + c.speed * 0.9 and absf(rel.cross(fwd).y) < 1.9:
			return true
	for o in cars:
		if o == c or not o.alive:
			continue
		var rel: Vector3 = o.body.position - p
		var ahead := rel.dot(fwd)
		if ahead > 0.5 and ahead < 7.0 + c.speed * 0.6 and absf(rel.cross(fwd).y) < 1.8:
			return true
	return false

func _choose_next(c: Dictionary) -> void:
	var options: Array = []
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var n: Vector2i = c.to + d
		if valid(n) and n != c.from:
			options.append(n)
			if d == c.to - c.from:
				options.append(n)
				options.append(n)
	var next: Vector2i = options[rng.randi_range(0, options.size() - 1)]
	var d0 := dir_of(c.from, c.to)
	var d1 := dir_of(c.to, next)
	var p0: Vector3 = c.body.position
	var p2 := node_pos(c.to) + d1 * 10.0 + lane_offset(d1)
	var p1 := (p0 + p2) * 0.5
	if d0 != d1:
		# Corner control point where the two lane lines meet.
		p1 = p0 + d0 * (p2 - p0).dot(d0)
	c.turn = [p0, p1, p2, next]
	c.tt = 0.0

func _physics_process(delta: float) -> void:
	clock += delta
	for c in cars:
		var body: AnimatableBody3D = c.body
		if not c.alive or body.position.distance_to(focus) > 190.0:
			c.alive = false
			body.visible = false
			body.position = Vector3(0, -50, 0)
			_respawn(c)
			continue
		var fwd := Vector3(sin(body.rotation.y), 0, cos(body.rotation.y))
		var cruise := 16.0 if City.is_highway(c.from.y if c.from.y == c.to.y else c.from.x) else 9.5
		var target := cruise
		if c.turn.is_empty():
			var stop_at := City.CS - 12.6
			if c.s < stop_at + 0.5 and c.s > stop_at - 16.0 and not green(c.to, c.from.y == c.to.y):
				target = clampf((stop_at - c.s) * 0.9, 0.0, cruise)
		else:
			target = minf(cruise, 6.5)
		if _blocked(c, body.position, fwd):
			c.wait += delta
			# Unstick after a long deadlock at a junction.
			target = 0.0 if c.wait < 9.0 else 2.0
		else:
			c.wait = 0.0
		var braking: bool = target < c.speed - 0.5 or target < 0.1
		c.speed = move_toward(c.speed, target, (14.0 if braking else 4.0) * delta)
		var move: float = c.speed * delta
		if c.turn.is_empty():
			var d := dir_of(c.from, c.to)
			c.s += move
			body.position = node_pos(c.from) + d * c.s + lane_offset(d)
			body.rotation.y = atan2(d.x, d.z)
			if c.s >= City.CS - 10.0:
				_choose_next(c)
		else:
			var t: Array = c.turn
			var length: float = (t[0] as Vector3).distance_to(t[1]) + (t[1] as Vector3).distance_to(t[2])
			c.tt = minf(1.0, c.tt + move / maxf(length * 0.92, 1.0))
			var u: float = c.tt
			body.position = (t[0] as Vector3).bezier_interpolate(t[0].lerp(t[1], 0.67), t[2].lerp(t[1], 0.67), t[2], u)
			var tangent: Vector3 = (t[1] - t[0]) * (1.0 - u) + (t[2] - t[1]) * u
			if tangent.length() > 0.01:
				body.rotation.y = atan2(tangent.x, tangent.z)
			if u >= 1.0:
				c.from = c.to
				c.to = t[3]
				c.s = 10.0
				c.turn = []
		c.spin = fposmod(c.spin + move / float(c.model.get_meta("radius")), TAU)
		if body.position.distance_to(focus) < 80.0:
			for w in c.model.get_meta("wheels"):
				w.rotation.x = c.spin
		var tail: StandardMaterial3D = c.model.get_meta("tail")
		tail.emission_energy_multiplier = 3.0 if braking else 0.25 + WeatherState.night
