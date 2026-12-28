class_name Props
extends RefCounted
## Reusable prop meshes, instanced through MultiMesh.

static var cache := {}

static func model(slug: String) -> Mesh:
	if cache.has(slug):
		return cache[slug]
	var scene: Node3D = load("res://assets/props/%s/%s.gltf" % [slug, slug]).instantiate()
	var out := ArrayMesh.new()
	for mi in scene.find_children("*", "MeshInstance3D", true, false):
		var xf: Transform3D = mi.transform
		var p: Node = mi.get_parent()
		while p != scene:
			xf = p.transform * xf
			p = p.get_parent()
		for s in mi.mesh.get_surface_count():
			var st := SurfaceTool.new()
			st.append_from(mi.mesh, s, xf)
			st.set_material(mi.mesh.surface_get_material(s))
			st.commit(out)
		break  # first variant only (packs contain several variants)
	scene.free()
	# Import LODs keep the triangle count low on distant instances.
	var lod := ImporterMesh.new()
	for s in out.get_surface_count():
		lod.add_surface(Mesh.PRIMITIVE_TRIANGLES, out.surface_get_arrays(s), [], {}, out.surface_get_material(s))
	lod.generate_lods(25.0, 60.0, [])
	cache[slug] = lod.get_mesh()
	return cache[slug]

static func tree() -> ArrayMesh:
	if not cache.has("tree"):
		var mb := MeshBuilder.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		mb.cylinder(Mats.bark(), Vector3.ZERO, 0.2, 0.12, 2.8, 8, Color.WHITE, false)
		for i in 4:
			var a := i * TAU / 4.0 + 0.4
			mb.cylinder(Mats.bark(), Vector3(cos(a) * 0.3, 2.3 + i * 0.12, sin(a) * 0.3), 0.08, 0.04, 1.4, 6)
		var lm := Mats.foliage("leaves", "leaves")
		for i in 26:
			var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.6, 1), rng.randf_range(-1, 1)).limit_length(1.0)
			var shade := 0.75 + 0.3 * (dir.y * 0.5 + 0.5)
			mb.card(lm, Vector3(0, 3.9, 0) + dir * Vector3(1.55, 1.25, 1.55), 1.7, 1.7, rng.randf() * TAU, rng.randf_range(-0.9, 0.9), Color(shade, shade, shade))
		cache["tree"] = mb.build()
	return cache["tree"]

static func palm() -> ArrayMesh:
	if not cache.has("palm"):
		var mb := MeshBuilder.new()
		var x := 0.0
		for i in 9:
			mb.cylinder(Mats.bark(), Vector3(x, i * 0.7, 0), 0.24 - i * 0.012, 0.2 - i * 0.012, 0.74, 8, Color(1.1, 0.95, 0.75), false)
			x += i * 0.012
		var pm := Mats.foliage("palm", "palm")
		var top := Vector3(x, 6.3, 0)
		for i in 9:
			var yaw := i * TAU / 9.0
			var dir := Vector3(sin(yaw), 0, cos(yaw))
			var side := Vector3(dir.z, 0, -dir.x)
			# Drooping frond built from three segments.
			var pts := [top, top + dir * 1.2 + Vector3(0, 0.65, 0), top + dir * 2.4 + Vector3(0, 0.4, 0), top + dir * 3.3 + Vector3(0, -0.6, 0)]
			var g := mb._group(pm)
			var base: int = g[0].size()
			for k in 4:
				for s in 2:
					g[0].append(pts[k] + side * (0.65 if s == 1 else -0.65) + Vector3(0, -0.12 if k > 0 else 0.0, 0))
					g[1].append(Vector3.UP)
					g[2].append(Vector2(s, 1.0 - k / 3.0))
					g[3].append(Color.WHITE)
					g[4].append_array([side.x, 0.0, side.z, 1.0])
			for k in 3:
				var a := base + k * 2
				g[5].append_array([a, a + 2, a + 3, a, a + 3, a + 1])
		mb.cylinder(Mats.colored(), top + Vector3(0, -0.35, 0), 0.3, 0.2, 0.35, 8, Color(0.45, 0.25, 0.08))
		cache["palm"] = mb.build()
	return cache["palm"]

static func bush() -> ArrayMesh:
	if not cache.has("bush"):
		var mb := MeshBuilder.new()
		var lm := Mats.foliage("leaves_o", "leaves_orange")
		var rng := RandomNumberGenerator.new()
		rng.seed = 11
		for i in 14:
			var at := Vector3(rng.randf_range(-0.45, 0.45), rng.randf_range(0.2, 0.55), rng.randf_range(-0.45, 0.45))
			var shade := 0.9 + at.y * 0.6
			mb.card(lm, at, 0.75, 0.65, rng.randf() * TAU, rng.randf_range(-0.7, 0.7), Color(shade, shade, shade * 0.9))
		cache["bush"] = mb.build()
	return cache["bush"]

static func street_lamp() -> ArrayMesh:
	if not cache.has("lamp"):
		var mb := MeshBuilder.new()
		var m := Mats.dark_metal()
		mb.cylinder(m, Vector3.ZERO, 0.19, 0.15, 0.5, 8)
		mb.cylinder(m, Vector3(0, 0.5, 0), 0.1, 0.065, 5.6, 8)
		mb.box(m, Vector3(0, 6.1, 0.7), Vector3(0.09, 0.09, 1.5))
		mb.box(m, Vector3(0, 6.05, 1.55), Vector3(0.34, 0.14, 0.62))
		mb.box(Mats.lamp("streetbulb", Color(1.0, 0.82, 0.55), 4.0), Vector3(0, 5.96, 1.55), Vector3(0.26, 0.06, 0.5))
		cache["lamp"] = mb.build()
	return cache["lamp"]

static func traffic_light() -> ArrayMesh:
	if not cache.has("tlight"):
		var mb := MeshBuilder.new()
		var m := Mats.dark_metal()
		mb.cylinder(m, Vector3.ZERO, 0.11, 0.09, 4.6, 8)
		mb.box(m, Vector3(0, 4.3, 0), Vector3(0.36, 1.0, 0.36))
		for i in 3:
			var col: Color = [Color(0.9, 0.1, 0.08), Color(0.95, 0.65, 0.05), Color(0.1, 0.8, 0.3)][i]
			var lm := Mats.flat("tl%d" % i, col, 0.3, 0.0, 0.9 if i != 1 else 0.15)
			mb.box(lm, Vector3(0, 4.62 - i * 0.3, 0.19), Vector3(0.2, 0.2, 0.03))
		cache["tlight"] = mb.build()
	return cache["tlight"]

static func light_quad(size: float) -> ArrayMesh:
	var key := "pool%d" % int(size)
	if not cache.has(key):
		var m := ArrayMesh.new()
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		var h := size * 0.5
		arr[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-h, 0, h), Vector3(h, 0, h), Vector3(h, 0, -h), Vector3(-h, 0, -h)])
		arr[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])
		arr[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 2, 1, 0, 3, 2])
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		m.surface_set_material(0, Mats.light_pool())
		cache[key] = m
	return cache[key]

static func umbrella() -> ArrayMesh:
	if not cache.has("umbrella"):
		var mb := MeshBuilder.new()
		mb.cylinder(Mats.chrome(), Vector3.ZERO, 0.04, 0.04, 2.2, 6)
		mb.cylinder(Mats.colored(), Vector3(0, 2.0, 0), 1.6, 0.05, 0.55, 12, Color(0.95, 0.3, 0.2), false)
		mb.cylinder(Mats.colored(), Vector3(0, 1.94, 0), 1.6, 1.6, 0.08, 12, Color(0.95, 0.92, 0.85), false)
		mb.box(Mats.wood(), Vector3(0.9, 0.3, 0.4), Vector3(0.7, 0.1, 1.8))
		mb.box(Mats.colored(), Vector3(0.9, 0.38, 0.4), Vector3(0.66, 0.06, 1.7), Color(0.1, 0.5, 0.6))
		cache["umbrella"] = mb.build()
	return cache["umbrella"]

static func multimesh(parent: Node3D, mesh: Mesh, transforms: Array, range_end := 0.0, shadows := true) -> void:
	if transforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	if not shadows:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if range_end > 0.0:
		node.visibility_range_end = range_end
	parent.add_child(node)
