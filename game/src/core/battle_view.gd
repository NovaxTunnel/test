class_name BattleView
extends Node3D
## Renders a BattleSim: creatures, projectiles, zones, particles and camera.
## Purely presentational; it never changes the simulation.

var sim: BattleSim
var quality := 1
var team_colors: Array = [0, 2, 3, 4, 5, 6, 7, 1]
const TEAM_PALETTE := [Color(0.25, 0.8, 1.0, 0.9), Color(1.0, 0.3, 0.3, 0.9), Color(0.72, 0.38, 1.0, 0.9), Color(1.0, 0.82, 0.2, 0.9), Color(0.3, 1.0, 0.45, 0.9), Color(1.0, 0.55, 0.2, 0.9), Color(1.0, 0.4, 0.75, 0.9), Color(0.25, 1.0, 0.85, 0.9)]
var local_id := -1
var arena: ArenaBuilder
var camera: Camera3D
var pool: NodePool
var models := {}    # fighter id -> {node, ring, shield, last_cast}
var shots := {}     # projectile id -> node
var zone_nodes := {} # zone id -> node
var wall_nodes: Array[Node3D] = []
var timed: Array = [] # {n, t, dur, kind}
var cosmetics := {} # fighter id -> dictionary
var time := 0.0
var snapshot_age := 0.0
var predicted := Vector2.ZERO
var use_prediction := false
var shake := 0.0
var cine := 0.0
var cine_focus := Vector3.ZERO
var intro := 1.6
var spread := 0.0
var wide := 0.0
var focus := Vector3.ZERO
var _mats := {}
var _meshes := {}

func setup(s: BattleSim, arena_id: String, quality: int) -> void:
	sim = s
	self.quality = 0 if Game.is_tv_build() else quality
	if Game.is_tv_build():
		intro = 0.0
	arena = ArenaBuilder.create(arena_id, self.quality)
	add_child(arena)
	camera = Camera3D.new()
	camera.fov = 40.0
	camera.far = 140.0
	add_child(camera)
	camera.current = true
	pool = NodePool.new(self)

# --- cached resources ---------------------------------------------------------

func mat(color: Color, additive := false, key := "") -> StandardMaterial3D:
	var k := "%s%s%s" % [color.to_html(), additive, key]
	if not _mats.has(k):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = color
		if color.a < 1.0 or additive:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		if additive:
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_mats[k] = m
	return _mats[k]

func _mesh(key: String, factory: Callable) -> Mesh:
	if not _meshes.has(key):
		_meshes[key] = factory.call()
	return _meshes[key]

func _mi(mesh: Mesh, m: Material) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n

func _sphere(r: float) -> Mesh:
	return _mesh("sphere%.2f" % r, func():
		var s := SphereMesh.new()
		s.radius = r
		s.height = r * 2.0
		s.radial_segments = 16
		s.rings = 8
		return s)

func _torus(inner: float, outer: float) -> Mesh:
	return _mesh("torus%.2f_%.2f" % [inner, outer], func():
		var t := TorusMesh.new()
		t.inner_radius = inner
		t.outer_radius = outer
		t.rings = 40
		t.ring_segments = 4
		return t)

func _disc() -> Mesh:
	return _mesh("disc", func():
		var c := CylinderMesh.new()
		c.top_radius = 1.0
		c.bottom_radius = 1.0
		c.height = 0.02
		c.radial_segments = 40
		c.rings = 0
		return c)

func _shot_mesh(el: String, kind: String) -> Mesh:
	return _mesh("shot_" + el + kind, func():
		var k := MeshKit.new()
		var c := Color(Elements.color(el), 0.2)
		var c2 := Color(Elements.color2(el), 0.0)
		match kind:
			"lance":
				k.crystal(Vector3(0, 0, -0.7), Vector3(0, 0, 0.8), 0.2, c, 5)
				k.ellipsoid(Vector3(0, 0, 0.1), Vector3(0.09, 0.09, 0.45), c2, Basis.IDENTITY, 5, 8)
			"boomerang":
				for i in 3:
					var a := TAU * i / 3
					k.cone(Vector3.ZERO, Vector3(cos(a), 0, sin(a)) * 0.85, 0.2, c, 6, c2)
				k.ellipsoid(Vector3.ZERO, Vector3.ONE * 0.22, c2, Basis.IDENTITY, 6, 10)
			_:
				k.ellipsoid(Vector3.ZERO, Vector3.ONE * 0.24, c2, Basis.IDENTITY, 7, 12)
				match el:
					"ice", "crystal", "earth":
						for d in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD]:
							k.crystal(d * 0.05, d * 0.46, 0.13, c, 4)
					"nature":
						for i in 5:
							var a := TAU * i / 5
							k.ellipsoid(Vector3(cos(a), sin(a), -0.3) * 0.26, Vector3(0.18, 0.09, 0.22), c, Basis(Vector3.BACK, a), 5, 8)
					_:
						for i in 6:
							var a := i * 2.4
							k.ellipsoid(Vector3(cos(a) * 0.2, sin(a) * 0.2, -0.12 - i * 0.1), Vector3.ONE * (0.19 - i * 0.022), c, Basis.IDENTITY, 5, 8)
		var mesh := k.build()
		return mesh)

func _glow_material() -> Material:
	if not _mats.has("vglow"):
		var sm := ShaderMaterial.new()
		sm.shader = preload("res://shaders/foliage.gdshader")
		_mats["vglow"] = sm
	return _mats["vglow"]

# --- per frame -------------------------------------------------------------------

func world(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x, y, p.y)

func screen_pos(f: Fighter) -> Vector2:
	var m: Dictionary = models.get(f.id, {})
	if m.is_empty():
		return Vector2(-1000, -1000)
	var h = 2.0 * m.node.scale.y + (0.35 if f.pet.move_style == "fly" else 0.0)
	return camera.unproject_position(m.node.position + Vector3(0, h, 0))

func update(delta: float) -> void:
	time += delta
	snapshot_age += delta
	_sync_fighters(delta)
	_sync_shots(delta)
	_sync_zones()
	_update_timed(delta)
	_update_camera(delta)

func _sync_fighters(delta: float) -> void:
	var seen := {}
	for f in sim.fighters:
		seen[f.id] = true
		if not models.has(f.id):
			_add_model(f)
		var m: Dictionary = models[f.id]
		var node: PetModel = m.node
		var p := f.pos
		if use_prediction:
			if f.id == local_id:
				p = predicted
			else:
				p = f.pos + f.vel * minf(snapshot_age, 0.1)
		var target := world(p)
		if node.position.distance_to(target) > 3.0:
			node.position = target
		else:
			node.position = node.position.lerp(target, 1.0 - exp(-26.0 * delta))
		if f.dash_t > 0.0 and f.invuln > 0.25:
			node.position.y = 1.2
		var yaw := atan2(f.facing.x, f.facing.y)
		if f.alive:
			node.rotation.y = lerp_angle(node.rotation.y, yaw, 1.0 - exp(-14.0 * delta))
		node.set_dead(not f.alive)
		var tint := Color.WHITE
		if f.has("freeze"):
			tint = Color(0.55, 0.8, 1.5)
		elif f.has("burn"):
			tint = Color(1.25, 0.75, 0.6)
		elif f.has("weaken"):
			tint = Color(0.72, 0.6, 0.85)
		elif f.has("shock") and fmod(time, 0.12) < 0.06:
			tint = Color(1.6, 1.5, 0.6)
		elif f.invuln > 0.0 and fmod(time, 0.14) < 0.07:
			tint = Color(1.5, 1.5, 1.7)
		var spd := f.vel.length() / maxf(1.0, f.speed)
		node.animate(0.0 if Game.is_tv_build() or f.has("freeze") else delta, clampf(spd, 0.0, 1.0), tint)
		var ring: MeshInstance3D = m.ring
		ring.position = Vector3(node.position.x, 0.05, node.position.z)
		ring.visible = f.alive
		var shield: MeshInstance3D = m.shield
		shield.visible = f.alive and (f.shield > 0.0 or f.has("mirror") or f.has("armor"))
		if shield.visible:
			shield.position = node.position + Vector3(0, 0.75, 0)
			shield.scale = Vector3.ONE * node.scale.x * (1.0 if Game.is_tv_build() else (1.0 + sin(time * 7.0) * 0.04))
	for id in models.keys():
		if not seen.has(id):
			var m: Dictionary = models[id]
			_burst_particles(m.node.position + Vector3(0, 0.5, 0), Color.WHITE, 10, 2.0)
			m.node.queue_free()
			m.ring.queue_free()
			m.shield.queue_free()
			models.erase(id)

func _add_model(f: Fighter) -> void:
	var node := PetModel.create(f.pet, f.stage, cosmetics.get(f.id, {}))
	if f.is_summon:
		node.scale *= 0.45
	elif f.is_boss:
		node.scale *= 2.1
	node.position = world(f.pos)
	node.rotation.y = atan2(f.facing.x, f.facing.y)
	add_child(node)
	var palette_index := int(team_colors[clampi(f.team, 0, team_colors.size() - 1)]) if not team_colors.is_empty() else f.team
	var col: Color = TEAM_PALETTE[clampi(palette_index, 0, TEAM_PALETTE.size() - 1)]
	var ring := _mi(_torus(f.radius * 1.15, f.radius * 1.35), mat(col))
	add_child(ring)
	var c := Elements.color(f.pet.element)
	var shield := _mi(_sphere(1.0), mat(Color(c.r, c.g, c.b, 0.22), true))
	shield.visible = false
	add_child(shield)
	models[f.id] = {"node": node, "ring": ring, "shield": shield}

func sim_local_team() -> int:
	var f := sim.get_fighter(local_id)
	return f.team if f else 0

func _sync_shots(delta: float) -> void:
	var seen := {}
	for p in sim.projectiles:
		seen[p.id] = true
		var key: String = "shot_" + p.el + p.kind
		if not shots.has(p.id):
			var n := pool.take(key, func(): return _mi(_shot_mesh(p.el, p.kind), _glow_material()))
			n.position = world(p.pos, 0.75)
			shots[p.id] = n
		var n: Node3D = shots[p.id]
		var pos: Vector2 = p.pos + (p.vel * minf(snapshot_age, 0.1) if use_prediction else Vector2.ZERO)
		n.position = world(pos, 0.75)
		n.scale = Vector3.ONE * clampf(p.r * 2.0, 0.8, 1.5)
		if p.kind == "boomerang":
			n.rotation.y += delta * 18.0
		else:
			n.rotation = Vector3(0, atan2(p.vel.x, p.vel.y), time * 9.0 if p.kind != "lance" else 0.0)
	for id in shots.keys():
		if not seen.has(id):
			pool.give(shots[id])
			shots.erase(id)

func _sync_zones() -> void:
	var seen := {}
	var my_team := sim_local_team()
	for z in sim.zones:
		seen[z.id] = true
		var hostile: bool = z.team != my_team
		if not zone_nodes.has(z.id):
			var key: String = "zone_%s_%s_%s" % [z.kind, z.el, hostile]
			var n := pool.take(key, func(): return _zone_node(z.kind, z.el, hostile))
			n.set_meta("max_delay", maxf(z.delay, 0.01))
			zone_nodes[z.id] = n
		var n: Node3D = zone_nodes[z.id]
		n.position = world(z.pos, 0.07)
		var warn: float = clampf(1.0 - z.delay / n.get_meta("max_delay"), 0.0, 1.0) if z.delay > 0.0 else 1.0
		if z.kind == "beam":
			n.rotation.y = atan2(z.dir.x, z.dir.y)
			n.scale = Vector3(z.r, 1.0, z.len)
		else:
			n.scale = Vector3(z.r, 1.0, z.r)
			var fill: Node3D = n.get_child(1)
			var f := warn if z.delay > 0.0 else 1.0
			fill.scale = Vector3(f, 1.0, f)
			if n.get_child_count() > 2:
				var extra: Node3D = n.get_child(2)
				extra.rotation.y = time * (6.0 if z.kind == "storm" else 1.5)
				extra.visible = z.delay <= 0.0 or z.kind == "meteor"
				if z.kind == "meteor":
					extra.position = Vector3(0, z.delay * 11.0, 0)
	for id in zone_nodes.keys():
		if not seen.has(id):
			pool.give(zone_nodes[id])
			zone_nodes.erase(id)
	while wall_nodes.size() > sim.walls.size():
		pool.give(wall_nodes.pop_back())
	for i in sim.walls.size():
		var w: Dictionary = sim.walls[i]
		if i >= wall_nodes.size():
			wall_nodes.append(pool.take("wall_" + w.el, func(): return _wall_node(w.el)))
		wall_nodes[i].position = world(w.pos)
		wall_nodes[i].scale = Vector3(w.r, minf(1.0, w.ttl * 3.0), w.r)

func _wall_node(el: String) -> Node3D:
	var k := MeshKit.new()
	for i in 9:
		var a := TAU * i / 9
		var p := Vector3(cos(a), 0, sin(a)) * 0.65
		k.crystal(p, p * 1.15 + Vector3(0, 1.3 + (i % 3) * 0.3, 0), 0.34, Color(Elements.color(el), 0.7), 5)
	return _mi(k.build(), _glow_material())

func _zone_node(kind: String, el: String, hostile: bool) -> Node3D:
	var root := Node3D.new()
	var c := Elements.color(el)
	var edge := Color(1.0, 0.22, 0.2, 0.9) if hostile else Color(c.r, c.g, c.b, 0.9)
	if kind == "beam":
		var box := BoxMesh.new()
		box.size = Vector3(2.0, 0.02, 1.0)
		var n := _mi(box, mat(Color(edge.r, edge.g, edge.b, 0.3), true))
		n.position.z = 0.5
		root.add_child(n)
		return root
	root.add_child(_mi(_torus(0.93, 1.0), mat(edge)))
	root.add_child(_mi(_disc(), mat(Color(c.r, c.g, c.b, 0.12), true)))
	var k := MeshKit.new()
	var solid := Color(c, 0.25)
	var bright := Color(Elements.color2(el), 0.1)
	match kind:
		"trap":
			for i in 6:
				var a := TAU * i / 6
				k.cone(Vector3(cos(a), 0, sin(a)) * 0.45, Vector3(cos(a) * 0.6, 0.3, sin(a) * 0.6), 0.09, solid, 5)
		"meteor":
			k.ellipsoid(Vector3.ZERO, Vector3.ONE * 0.28, solid, Basis.IDENTITY, 6, 8)
			k.cone(Vector3(0, 0.1, 0), Vector3(0, 1.3, 0), 0.24, bright, 7)
		"storm":
			for i in 14:
				var a := i * 1.3
				var d := 0.3 + (i % 5) * 0.14
				k.ellipsoid(Vector3(cos(a) * d, 0.5 + i * 0.16, sin(a) * d), Vector3(0.05, 0.035, 0.13), solid if i % 2 else bright, Basis(Vector3.UP, -a), 4, 6)
		"field", "domain":
			for i in 10:
				var a := TAU * i / 10
				var p := Vector3(cos(a), 0, sin(a)) * 0.82
				k.crystal(p, p + Vector3(0, 0.45 + (i % 2) * 0.35, 0), 0.055, solid, 4)
		"nova":
			for i in 8:
				var a := TAU * i / 8
				k.ellipsoid(Vector3(cos(a) * 0.4, 0.4 + (i % 2) * 0.5, sin(a) * 0.4), Vector3.ONE * 0.08, bright, Basis.IDENTITY, 4, 6)
	if not k.verts.is_empty():
		root.add_child(_mi(k.build(), _glow_material()))
	return root

# --- one-shot effects ------------------------------------------------------------

func _burst_particles(at: Vector3, color: Color, amount: int, speed: float) -> void:
	if Game.is_tv_build():
		return
	var p: CPUParticles3D = pool.take("burst", func():
		var n := CPUParticles3D.new()
		n.one_shot = true
		n.explosiveness = 0.95
		n.lifetime = 0.55
		n.amount = 4 if quality == 0 else (8 if quality == 1 else 22)
		n.mesh = _sphere(0.11)
		n.spread = 180.0
		n.gravity = Vector3(0, -5.0, 0)
		n.scale_amount_min = 0.4
		n.scale_amount_max = 1.3
		var curve := Curve.new()
		curve.add_point(Vector2(0, 1))
		curve.add_point(Vector2(1, 0))
		n.scale_amount_curve = curve
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.emitting = false
		return n)
	p.position = at
	p.material_override = mat(color)
	p.initial_velocity_min = speed * 0.6
	p.initial_velocity_max = speed * 1.6
	p.restart()
	p.emitting = true
	timed.append({"n": p, "t": 0.0, "dur": 0.7, "kind": "particles"})

func _ring_fx(at: Vector3, color: Color, size: float, dur := 0.4) -> void:
	if Game.is_tv_build():
		return
	var n := pool.take("ring" + color.to_html(), func(): return _mi(_torus(0.86, 1.0), mat(Color(color.r, color.g, color.b, 0.8), true)))
	n.position = at
	n.scale = Vector3.ONE * 0.1
	timed.append({"n": n, "t": 0.0, "dur": dur, "kind": "ring", "size": size})

func _text(at: Vector3, text: String, color: Color, size := 64) -> void:
	if Game.is_tv_build():
		return
	var l: Label3D = pool.take("label", func():
		var n := Label3D.new()
		n.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		n.no_depth_test = true
		n.fixed_size = false
		n.pixel_size = 0.009
		n.outline_size = 18
		n.font = ThemeDB.get_project_theme().default_font if ThemeDB.get_project_theme() else ThemeDB.fallback_font
		n.text_direction = TextServer.DIRECTION_RTL
		n.render_priority = 4
		n.outline_render_priority = 3
		return n)
	l.text = text
	l.modulate = color
	l.outline_modulate = Color(0.08, 0.03, 0.12)
	l.font_size = size
	l.position = at + Vector3(randf_range(-0.3, 0.3), 0, 0)
	timed.append({"n": l, "t": 0.0, "dur": 0.85, "kind": "text"})

func _bolt_line(a: Vector3, b: Vector3, color: Color) -> void:
	if Game.is_tv_build():
		return
	var prev := a
	for i in range(1, 7):
		var p := a.lerp(b, i / 6.0)
		if i < 6:
			p += Vector3(randf_range(-0.35, 0.35), randf_range(-0.25, 0.35), randf_range(-0.35, 0.35))
		var n := pool.take("seg" + color.to_html(), func():
			var box := BoxMesh.new()
			box.size = Vector3(0.14, 0.14, 1.0)
			return _mi(box, mat(Color(color.r, color.g, color.b, 0.9), true)))
		n.position = (prev + p) * 0.5
		n.scale = Vector3.ONE
		n.look_at_from_position(n.position, p + Vector3(0.0001, 0, 0), Vector3.UP)
		n.scale = Vector3(1, 1, prev.distance_to(p))
		timed.append({"n": n, "t": 0.0, "dur": 0.22, "kind": "flash"})
		prev = p

func handle_event(ev: Dictionary) -> void:
	match ev.e:
		"cast":
			var m: Dictionary = models.get(ev.id, {})
			var f := sim.get_fighter(ev.id)
			if m.is_empty() or f == null:
				return
			if not Game.is_tv_build():
				if ev.slot == 0:
					m.node.attack()
				else:
					m.node.cast(0.55 if ev.slot == 4 else 0.35)
					_ring_fx(m.node.position + Vector3(0, 0.1, 0), Elements.color(f.pet.element), 1.3)
			if ev.slot != 0 or ev.id == local_id:
				Audio.ability(f.pet, ev.k, -12.0 if ev.slot == 0 else -7.0)
		"dodge":
			var m: Dictionary = models.get(ev.id, {})
			if not m.is_empty():
				if quality > 1:
					m.node.roll()
				_burst_particles(m.node.position + Vector3(0, 0.2, 0), Color(0.95, 0.95, 1.0), 10, 2.0)
				Audio.ability(sim.get_fighter(ev.id).pet, "dodge", -10.0)
		"ultimate":
			var f := sim.get_fighter(ev.id)
			if f:
				if not Game.is_tv_build():
					cine = 0.9
					cine_focus = world(f.pos)
				_text(world(f.pos, 2.9), ev.name, Elements.color2(f.pet.element), 48)
				_ring_fx(world(f.pos, 0.2), Elements.color2(f.pet.element), 4.0, 0.7)
				Audio.voice(f.pet, 0.0)
		"hit":
			var m: Dictionary = models.get(ev.id, {})
			var at := world(ev.pos, 1.0)
			if not Game.is_tv_build() and not m.is_empty() and ev.dmg > 4:
				m.node.hit()
			_burst_particles(at, Elements.color(ev.el), 12, 3.0)
			if Save.data.settings.numbers:
				if ev.blocked:
					_text(at + Vector3(0, 0.8, 0), "دفع شد", Color(0.6, 0.85, 1.0), 48)
				else:
					var strong: bool = ev.mult > 1.1
					_text(at + Vector3(0, 0.8, 0), Fa.num(ev.dmg), Color(1.0, 0.8, 0.2) if strong else Color.WHITE, 84 if strong else 60)
			if ev.id == local_id and ev.dmg > 40:
				shake = maxf(shake, minf(0.35, ev.dmg / 500.0))
			Audio.impact(ev.el)
		"combo":
			_text(world(ev.pos, 2.4), ev.text, Color(1.0, 0.55, 0.9), 72)
		"heal":
			var f := sim.get_fighter(ev.id)
			if f and ev.v > 15:
				_text(world(f.pos, 1.9), "+" + Fa.num(ev.v), Color(0.45, 1.0, 0.45), 60)
				_burst_particles(world(f.pos, 0.6), Color(0.5, 1.0, 0.5), 12, 1.5)
		"pop":
			_burst_particles(world(ev.pos, 0.75), Elements.color2(ev.el), 8, 2.0)
		"reflect":
			_ring_fx(world(ev.pos, 0.8), Color(0.8, 0.95, 1.0), 1.2, 0.25)
		"burst":
			var at := world(ev.pos, 0.3)
			_ring_fx(at, Elements.color(ev.el), ev.r)
			for i in ((1 if quality == 0 else (2 if quality == 1 else 5)) if ev.k == "nova" else (1 if quality <= 1 else 2)):
				var off = Vector3.ZERO if i == 0 else Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * ev.r * 0.6
				_burst_particles(at + off, Elements.color(ev.el) if i % 2 == 0 else Elements.color2(ev.el), 20, 4.0 + ev.r)
			shake = maxf(shake, 0.12 + ev.r * 0.035)
		"cone":
			var at := world(ev.pos, 0.6)
			var d := world(ev.dir)
			for i in (1 if quality == 0 else (2 if quality == 1 else 4)):
				_burst_particles(at + d * (ev.r * (i + 1) / 4.5) + d.cross(Vector3.UP) * randf_range(-0.5, 0.5) * i * 0.4, Elements.color(ev.el) if i % 2 == 0 else Elements.color2(ev.el), 10, 1.8)
		"beam":
			var from := world(ev.from, 0.8)
			var dir := world(ev.dir)
			var to = from + dir * ev.len
			for i in (1 if quality <= 1 else 3):
				var w: float = ev.w * (1.0 - i * 0.3)
				var c: Color = [Elements.color(ev.el), Elements.color2(ev.el), Color.WHITE][i]
				var n := pool.take("beam" + c.to_html(), func():
					var cyl := CylinderMesh.new()
					cyl.top_radius = 1.0
					cyl.bottom_radius = 1.0
					cyl.height = 1.0
					cyl.radial_segments = 14
					var holder := Node3D.new()
					var mi := _mi(cyl, mat(Color(c.r, c.g, c.b, 0.55), true))
					mi.rotation.x = PI / 2
					holder.add_child(mi)
					return holder)
				n.look_at_from_position((from + to) * 0.5, to, Vector3.UP)
				n.scale = Vector3(w * 0.8, w * 0.8, ev.len)
				timed.append({"n": n, "t": 0.0, "dur": 0.4, "kind": "beam", "size": w * 0.8, "len": ev.len})
			for i in (1 if quality == 0 else (2 if quality == 1 else 6)):
				_burst_particles(from + dir * (ev.len * i / 6.0), Elements.color(ev.el), 10, 2.5)
			shake = 0.4
		"chain":
			_bolt_line(world(ev.from, 0.9), world(ev.to, 0.9), Elements.color(ev.el))
			if quality > 1:
				_bolt_line(world(ev.from, 0.9), world(ev.to, 0.9), Elements.color2(ev.el))
		"blink":
			for p in [ev.from, ev.to]:
				_burst_particles(world(p, 0.7), Elements.color2(ev.el), 4 if quality == 0 else (8 if quality == 1 else 16), 2.5)
				if quality > 1:
					_ring_fx(world(p, 0.1), Elements.color(ev.el), 1.2, 0.3)
		"ko":
			var f := sim.get_fighter(ev.id)
			_burst_particles(world(ev.pos, 0.7), Color(1.0, 0.95, 0.6), 22, 5.0)
			shake = 0.35
			if f and not f.is_summon:
				if not Game.is_tv_build():
					cine = 1.2
					cine_focus = world(ev.pos)
				Audio.voice(f.pet, -2.0)
		"count":
			Audio.ui("count")
		"go":
			Audio.ui("go")

func _update_timed(delta: float) -> void:
	for i in range(timed.size() - 1, -1, -1):
		var t: Dictionary = timed[i]
		t.t += delta
		var u: float = t.t / t.dur
		var n: Node3D = t.n
		if u >= 1.0:
			pool.give(n)
			timed.remove_at(i)
			continue
		match t.kind:
			"ring":
				var s: float = t.size * (1.0 - pow(1.0 - u, 3.0))
				n.scale = Vector3(s, maxf(0.05, 1.0 - u), s)
			"text":
				n.position.y += delta * (1.6 - u)
				n.scale = Vector3.ONE * (1.0 + maxf(0.0, 0.25 - u) * 2.0) * (1.0 - maxf(0.0, u - 0.7) * 2.0)
			"beam":
				var w: float = t.size * (1.0 - u * u)
				n.scale = Vector3(w, w, t.len)

func _update_camera(delta: float) -> void:
	var me := sim.get_fighter(local_id)
	var mine := focus
	if me and models.has(me.id):
		mine = models[me.id].node.position
		spread = 0.0
		var other := sim.nearest_enemy(me)
		if other and models.has(other.id):
			var o: Vector3 = models[other.id].node.position
			spread = mine.distance_to(o)
			mine += (o - mine).limit_length(9.0) * 0.34
	mine.y = 0.0
	focus = focus.lerp(mine, 1.0 - exp(-5.0 * delta))
	wide = lerpf(wide, clampf(spread - 6.0, 0.0, 9.0), 1.0 - exp(-3.0 * delta))
	var dist := 16.5 + wide * 0.8
	var pitch := deg_to_rad(49.0)
	var yaw := 0.0
	var look := focus
	if intro > 0.0:
		intro -= delta
		var k := clampf(intro / 1.6, 0.0, 1.0)
		k = k * k
		dist += k * 16.0
		yaw = k * 0.9
		pitch += k * 0.25
	if cine > 0.0:
		cine -= delta
		var k := sin(clampf(cine, 0.0, 1.0) * PI)
		dist -= k * 2.5
		look = focus.lerp(cine_focus, k * 0.3)
	if me and me.team != 0:
		yaw += PI
	var offset := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * dist
	shake = maxf(0.0, shake - delta * 1.4)
	var jitter := Vector3.ZERO
	if not Game.is_tv_build() and Save.data.settings.shake and shake > 0.0:
		jitter = Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake * 0.5
	camera.position = look + offset + jitter
	camera.look_at(look + Vector3(0, 0.6, 0) + jitter * 0.5, Vector3.UP)
