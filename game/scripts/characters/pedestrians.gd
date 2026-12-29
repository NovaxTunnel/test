class_name Pedestrians
extends Node3D
## Pooled sidewalk walkers with distance-based simulation and evasion behaviour.

var peds: Array = []
var focus := Vector3.ZERO
var threat: Variant = null  # position of a fast moving car
var rng := RandomNumberGenerator.new()
var _frame := 0

func _ready() -> void:
	rng.seed = 77

func set_count(n: int) -> void:
	while peds.size() < n:
		var i := peds.size()
		var c := Character.create(Character.AVATARS[1 + i % (Character.AVATARS.size() - 1)])
		add_child(c)
		var p := {"node": c, "block": Vector2i.ZERO, "s": 0.0, "dir": 1, "speed": rng.randf_range(1.15, 1.6), "alive": false, "pause": 0.0, "dodge": Vector3.ZERO, "talk": 0.0, "arcade_hits": 0, "report_timer": 0.0, "down_timer": 0.0}
		peds.append(p)
	while peds.size() > n:
		var p: Dictionary = peds.pop_back()
		p.node.queue_free()

static func path_point(block: Vector2i, s: float) -> Array:
	## Rectangle loop on the sidewalk around a block: [position, tangent].
	var o := City.origin(block.x, block.y)
	var a := 8.6
	var side := City.CS - a * 2.0
	s = fposmod(s, side * 4.0)
	var k := int(s / side)
	var u := s - k * side
	match k:
		0: return [o + Vector3(a + u, 0, a), Vector3(1, 0, 0)]
		1: return [o + Vector3(a + side, 0, a + u), Vector3(0, 0, 1)]
		2: return [o + Vector3(a + side - u, 0, a + side), Vector3(-1, 0, 0)]
		_: return [o + Vector3(a, 0, a + side - u), Vector3(0, 0, -1)]

func _respawn(p: Dictionary, anywhere := false) -> void:
	var c := City.chunk_of(focus)
	for attempt in 10:
		var block := Vector2i(clampi(c.x + rng.randi_range(-1, 1), 0, City.N - 1), clampi(c.y + rng.randi_range(-1, 1), 0, City.N - 2))
		var s := rng.randf_range(0, 220.0)
		var pos: Vector3 = path_point(block, s)[0]
		var d := pos.distance_to(focus)
		if d > 90.0 or (d < 22.0 and not anywhere) or d < 4.0:
			continue
		p.block = block
		p.s = s
		p.dir = 1 if rng.randf() < 0.5 else -1
		p.alive = true
		p.arcade_hits = 0
		p.report_timer = 0.0
		p.down_timer = 0.0
		p.node.rotation.z = 0.0
		p.dodge = Vector3.ZERO
		p.node.position = pos
		p.node.play("walk")
		return

func nearest(pos: Vector3, range_: float) -> Variant:
	for p in peds:
		if p.alive and p.node.position.distance_to(pos) < range_:
			return p
	return null

func hit_pedestrian(pos: Vector3) -> String:
	var p = nearest(pos, 1.7)
	if p == null or float(p.down_timer) > 0.0:
		return "miss"
	p.arcade_hits = int(p.arcade_hits) + 1
	if int(p.arcade_hits) == 1:
		p.report_timer = 2.2
		return "warning"
	# A second quick arcade hit interrupts the call and triggers a brief,
	# non-graphic cartoon knockdown. The pedestrian recovers automatically.
	p.report_timer = 0.0
	p.down_timer = 4.5
	p.node.rotation.z = PI / 2.0
	p.node.play("idle")
	return "down"

var police_call_pending := false

func consume_police_call() -> bool:
	var pending := police_call_pending
	police_call_pending = false
	return pending

func chat(p: Dictionary, towards: Vector3) -> String:
	p.talk = 3.5
	var d: Vector3 = towards - p.node.position
	p.node.rotation.y = atan2(d.x, d.z)
	p.node.talking(true)
	return "NPC_%d" % rng.randi_range(1, 6)

func _process(delta: float) -> void:
	_frame += 1
	for i in peds.size():
		var p: Dictionary = peds[i]
		var node: Character = p.node
		var dist := node.position.distance_to(focus)
		if float(p.report_timer) > 0.0:
			p.report_timer = maxf(0.0, float(p.report_timer) - delta)
			if p.report_timer <= 0.0:
				police_call_pending = true
		if float(p.down_timer) > 0.0:
			p.down_timer = maxf(0.0, float(p.down_timer) - delta)
			if p.down_timer <= 0.0:
				node.rotation.z = 0.0
				p.arcade_hits = 0
				node.play("walk")
			else:
				node.visible = true
				continue
		if not p.alive or dist > 110.0:
			p.alive = false
			node.visible = false
			_respawn(p, _frame < 5)
			continue
		node.visible = dist < 90.0
		node.player.active = dist < 55.0
		# Far walkers tick every fourth frame.
		var step := delta
		if dist > 40.0:
			if (_frame + i) % 4 != 0:
				continue
			step = delta * 4.0
		if p.talk > 0.0:
			p.talk -= step
			if p.talk <= 0.0:
				node.talking(false)
				node.play("walk")
			continue
		if threat != null and node.position.distance_to(threat) < 7.0:
			var away: Vector3 = node.position - threat
			away.y = 0
			p.dodge = p.dodge.move_toward(away.normalized() * 3.0, step * 12.0)
		else:
			p.dodge = p.dodge.move_toward(Vector3.ZERO, step * 1.2)
		var blocked: bool = dist < 1.0
		if blocked:
			node.play("idle")
			continue
		p.s += p.dir * p.speed * step
		var pt := path_point(p.block, p.s)
		var goal: Vector3 = pt[0] + p.dodge
		goal.y = City.ground_height(goal)
		node.position = goal
		var t: Vector3 = pt[1] * p.dir
		var fleeing: bool = p.dodge.length() > 0.4
		if fleeing:
			t = p.dodge
		node.rotation.y = lerp_angle(node.rotation.y, atan2(t.x, t.z), minf(1.0, step * 8.0))
		if fleeing:
			node.play("run", 1.0)
		else:
			node.play("walk", p.speed / 1.35)
