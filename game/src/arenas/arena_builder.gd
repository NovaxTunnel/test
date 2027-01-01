class_name ArenaBuilder
extends Node3D
## Builds sky, lighting, floor, scenery and ambience for one arena.

const FOLIAGE := preload("res://shaders/foliage.gdshader")
const GROUND := preload("res://shaders/ground.gdshader")
const LIQUID := preload("res://shaders/liquid.gdshader")

static var _noise: NoiseTexture2D

var def: Dictionary
var quality := 1
var rng := RandomNumberGenerator.new()
var floating: Array = []
var spinning: Array = []
var time := 0.0
var still_mat: ShaderMaterial
var sway_mat: ShaderMaterial
var _prop_cache := {}

static func create(id: String, quality_level := 1) -> ArenaBuilder:
	var a := ArenaBuilder.new()
	a.def = ArenaDefs.get_def(id)
	a.quality = 0 if Game.is_tv_build() else clampi(quality_level, 0, 3)
	a._build()
	return a

static func noise_texture() -> NoiseTexture2D:
	if _noise == null:
		var n := FastNoiseLite.new()
		n.frequency = 0.018
		n.fractal_octaves = 4
		_noise = NoiseTexture2D.new()
		_noise.width = 256
		_noise.height = 256
		_noise.seamless = true
		_noise.noise = n
	return _noise

func _build() -> void:
	rng.seed = def.id.hash()
	still_mat = ShaderMaterial.new()
	still_mat.shader = FOLIAGE
	sway_mat = ShaderMaterial.new()
	sway_mat.shader = FOLIAGE
	sway_mat.set_shader_parameter("sway", 1.0)
	_environment()
	_floor()
	_obstacles()
	_scenery()
	_grass()
	_particles()

func _environment() -> void:
	var env := Environment.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = def.sky
	sky_mat.sky_horizon_color = def.horizon
	sky_mat.ground_horizon_color = def.horizon
	sky_mat.ground_bottom_color = def.fog.darkened(0.4)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = def.horizon.lerp(def.sky, 0.5).lightened(0.1)
	env.ambient_light_energy = 0.38
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.95
	env.fog_enabled = not Game.is_tv_build()
	env.fog_light_color = def.fog
	env.fog_density = def.density
	env.fog_sky_affect = 0.15
	env.glow_enabled = quality > 1
	env.glow_intensity = 0.45
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.15
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = def.sun
	sun.light_energy = def.energy * 0.76
	sun.rotation_degrees = def.angle
	sun.shadow_enabled = quality > 1
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 45.0
	sun.shadow_blur = 1.6
	add_child(sun)

func _floor() -> void:
	var r := ArenaDefs.RADIUS
	var disc := CylinderMesh.new()
	disc.top_radius = r + 2.4
	disc.bottom_radius = r + 1.0
	disc.height = 3.0
	disc.radial_segments = 64
	disc.rings = 1
	var m := ShaderMaterial.new()
	m.shader = GROUND
	m.set_shader_parameter("color_a", def.a)
	m.set_shader_parameter("color_b", def.b)
	m.set_shader_parameter("color_c", def.c)
	m.set_shader_parameter("pattern", def.pattern)
	m.set_shader_parameter("arena_radius", r)
	m.set_shader_parameter("noise", noise_texture())
	var mi := MeshInstance3D.new()
	mi.mesh = disc
	mi.material_override = m
	mi.position.y = -1.5
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	# Boundary stones.
	var k := MeshKit.new()
	var boundary_count := 24 if Game.is_tv_build() else 52
	for i in boundary_count:
		var a := TAU * i / boundary_count
		var p := Vector3(cos(a), 0, sin(a)) * (r + 0.55)
		var s := rng.randf_range(0.22, 0.42)
		k.ellipsoid(p, Vector3(s, s * 0.75, s), def.a.lerp(Color(0.55, 0.52, 0.6), 0.55), Basis(Vector3.UP, a), 5, 7)
	_add(k, still_mat, Vector3.ZERO)
	if def.liquid != null:
		var plane := PlaneMesh.new()
		plane.size = Vector2(160, 160)
		plane.subdivide_width = 6 if Game.is_tv_build() else (60 if quality > 1 else 20)
		plane.subdivide_depth = plane.subdivide_width
		var lm := ShaderMaterial.new()
		lm.shader = LIQUID
		lm.set_shader_parameter("deep", def.liquid[0])
		lm.set_shader_parameter("shallow", def.liquid[1])
		lm.set_shader_parameter("foam", def.liquid[2])
		lm.set_shader_parameter("glow", def.liquid[3])
		lm.set_shader_parameter("shore", r + 2.0)
		lm.set_shader_parameter("noise", noise_texture())
		var w := MeshInstance3D.new()
		w.mesh = plane
		w.material_override = lm
		w.position.y = -1.1 if def.id != "sky" else -5.0
		add_child(w)
	elif def.id != "cosmic":
		var plane := PlaneMesh.new()
		plane.size = Vector2(160, 160)
		var pm := StandardMaterial3D.new()
		pm.albedo_color = def.b.darkened(0.18)
		pm.roughness = 1.0
		var w := MeshInstance3D.new()
		w.mesh = plane
		w.material_override = pm
		w.position.y = -0.7
		add_child(w)

func _add(k: MeshKit, mat: Material, pos: Vector3, mesh: ArrayMesh = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh if mesh else k.build()
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	return mi

## Props are generated once per variant and instanced afterwards.
func _prop(kind: String, pos: Vector3, scale_value: float) -> MeshInstance3D:
	var key := "%s%d" % [kind, rng.randi() % 3]
	if not _prop_cache.has(key):
		_prop_cache[key] = _make_prop(kind).build()
	var sway := kind in ["tree", "pine", "blossom", "kelp", "bush", "coral"]
	var mi := _add(null, sway_mat if sway else still_mat, pos, _prop_cache[key])
	mi.scale = Vector3.ONE * scale_value
	mi.rotation.y = rng.randf() * TAU
	if kind in ["island", "asteroid", "planet"]:
		floating.append([mi, pos.y, rng.randf() * TAU])
	if kind in ["planet", "asteroid"]:
		spinning.append(mi)
	return mi

func _make_prop(kind: String) -> MeshKit:
	var k := MeshKit.new()
	var bark := Color(0.45, 0.28, 0.18)
	var stone := def.a.lerp(Color(0.62, 0.6, 0.66), 0.6) as Color
	match kind:
		"tree", "blossom":
			var leaf := Color(0.2, 0.55, 0.22) if kind == "tree" else Color(0.98, 0.6, 0.75)
			k.tube([Vector3.ZERO, Vector3(0.1, 1.2, 0), Vector3(-0.05, 2.3, 0.05)], [0.42, 0.26, 0.2], bark)
			for i in 6:
				var p := Vector3(rng.randf_range(-0.9, 0.9), rng.randf_range(2.3, 3.6), rng.randf_range(-0.9, 0.9))
				var s := rng.randf_range(0.6, 1.1)
				k.ellipsoid(p, Vector3(s, s * 0.8, s), leaf.lightened(rng.randf() * 0.22), Basis.IDENTITY, 7, 10)
		"pine":
			k.tube([Vector3.ZERO, Vector3(0, 0.8, 0)], [0.25, 0.2], bark)
			for i in 4:
				var y := 0.6 + i * 0.7
				k.cone(Vector3(0, y, 0), Vector3(0, y + 1.25, 0), 1.25 - i * 0.23, Color(0.16, 0.42, 0.36), 10, Color(0.92, 0.96, 1.0))
		"deadtree":
			var c := Color(0.2, 0.14, 0.2)
			k.tube([Vector3.ZERO, Vector3(0.15, 1.1, 0), Vector3(-0.15, 2.1, 0.1), Vector3(0.05, 3.0, 0)], [0.34, 0.2, 0.13, 0.03], c, 7)
			k.tube([Vector3(0.1, 1.2, 0), Vector3(0.9, 1.7, 0.2), Vector3(1.1, 2.4, 0.1)], [0.14, 0.08, 0.02], c, 6)
			k.tube([Vector3(-0.1, 1.9, 0), Vector3(-0.8, 2.3, -0.3), Vector3(-0.9, 2.9, -0.3)], [0.11, 0.06, 0.02], c, 6)
		"mushroom":
			var cap := Color.from_hsv(rng.randf_range(0.93, 1.08) - floorf(rng.randf_range(0.93, 1.08)), 0.7, 0.95)
			k.tube([Vector3.ZERO, Vector3(0.05, 0.6, 0), Vector3(0, 1.0, 0)], [0.34, 0.24, 0.26], Color(0.95, 0.9, 0.8))
			k.ellipsoid(Vector3(0, 1.15, 0), Vector3(0.95, 0.5, 0.95), cap)
			for i in 7:
				var a := TAU * i / 7
				k.ellipsoid(Vector3(cos(a) * 0.62, 1.45, sin(a) * 0.62), Vector3(0.13, 0.08, 0.13), Color(1, 1, 0.9, 0.7), Basis.IDENTITY, 5, 8)
		"bush":
			for i in 5:
				var p := Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(0.2, 0.55), rng.randf_range(-0.6, 0.6))
				k.ellipsoid(p, Vector3.ONE * rng.randf_range(0.35, 0.6), Color(0.24, 0.6, 0.24).lightened(rng.randf() * 0.2), Basis.IDENTITY, 6, 9)
				k.ellipsoid(p + Vector3(0, 0.5, 0), Vector3.ONE * 0.08, Color(1.0, 0.75, 0.3, 0.8), Basis.IDENTITY, 4, 6)
		"rock":
			for i in 3:
				var p := Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(0.2, 0.5), rng.randf_range(-0.5, 0.5))
				k.ellipsoid(p, Vector3(rng.randf_range(0.5, 0.9), rng.randf_range(0.4, 0.8), rng.randf_range(0.5, 0.9)), stone.darkened(rng.randf() * 0.2), Basis(Vector3.UP, rng.randf() * TAU), 5, 7)
		"icespike", "crystal":
			var ice := kind == "icespike"
			for i in 5:
				var base := Vector3(rng.randf_range(-0.55, 0.55), 0, rng.randf_range(-0.55, 0.55))
				var c := Color(0.62, 0.86, 1.0, 0.8) if ice else Color.from_hsv(rng.randf_range(0.5, 0.88), 0.55, 1.0, 0.65)
				k.crystal(base, base + Vector3(base.x * 0.8, rng.randf_range(1.0, 2.7), base.z * 0.8), rng.randf_range(0.2, 0.42), c, 6)
		"pillar":
			var h := rng.randf_range(1.8, 3.4)
			k.box(Vector3(0, 0.18, 0), Vector3(1.4, 0.36, 1.4), stone.darkened(0.12))
			k.tube([Vector3(0, 0.4, 0), Vector3(0, h, 0)], [0.48, 0.42], stone.lightened(0.1), 10)
			k.box(Vector3(0, h + 0.4, 0), Vector3(1.25, 0.3, 1.25), stone, Basis(Vector3.FORWARD, rng.randf_range(-0.12, 0.12)))
		"torch":
			k.tube([Vector3.ZERO, Vector3(0, 1.7, 0)], [0.16, 0.12], Color(0.25, 0.2, 0.24))
			var c := Color(0.35, 0.65, 1.0, 0.1) if def.id == "castle" else Color(1.0, 0.55, 0.1, 0.1)
			k.ellipsoid(Vector3(0, 1.85, 0), Vector3(0.22, 0.18, 0.22), c)
			k.cone(Vector3(0, 1.85, 0), Vector3(0, 2.45, 0), 0.2, c)
		"lantern":
			k.tube([Vector3.ZERO, Vector3(0, 2.0, 0), Vector3(0.5, 2.3, 0)], [0.1, 0.07, 0.05], bark, 6)
			k.ellipsoid(Vector3(0.55, 1.95, 0), Vector3(0.28, 0.34, 0.28), Color(1.0, 0.72, 0.35, 0.25))
			k.cone(Vector3(0.55, 2.22, 0), Vector3(0.55, 2.45, 0), 0.3, Color(0.8, 0.2, 0.25))
		"coral":
			var c := Color.from_hsv(rng.randf_range(0.9, 1.15) - floorf(rng.randf_range(0.9, 1.15)), 0.65, 0.98)
			for i in 5:
				var d := Vector3(rng.randf_range(-0.8, 0.8), rng.randf_range(0.9, 1.9), rng.randf_range(-0.8, 0.8))
				k.tube([Vector3.ZERO, d * Vector3(0.6, 0.45, 0.6), d], [0.22, 0.13, 0.09], c, 7, c.lightened(0.35))
		"kelp":
			for i in 4:
				var x := rng.randf_range(-0.7, 0.7)
				var z := rng.randf_range(-0.7, 0.7)
				k.tube([Vector3(x, 0, z), Vector3(x + 0.2, 1.1, z), Vector3(x - 0.15, 2.2, z), Vector3(x + 0.1, 3.3, z)], [0.14, 0.12, 0.09, 0.02], Color(0.1, 0.55, 0.35), 6)
		"cactus":
			var g := Color(0.28, 0.6, 0.32)
			k.tube([Vector3.ZERO, Vector3(0, 2.1, 0)], [0.36, 0.32], g)
			k.tube([Vector3(0, 0.9, 0), Vector3(0.75, 1.0, 0), Vector3(0.75, 1.7, 0)], [0.2, 0.2, 0.18], g)
			k.tube([Vector3(0, 1.3, 0), Vector3(-0.65, 1.4, 0), Vector3(-0.65, 1.95, 0)], [0.18, 0.18, 0.16], g)
			k.ellipsoid(Vector3(0, 2.45, 0), Vector3.ONE * 0.17, Color(1.0, 0.4, 0.6))
		"volcano":
			k.cone(Vector3.ZERO, Vector3(0, 7.0, 0), 4.2, Color(0.22, 0.12, 0.13), 14, Color(0.5, 0.18, 0.1))
			k.ellipsoid(Vector3(0, 5.9, 0), Vector3(0.85, 0.4, 0.85), Color(1.0, 0.45, 0.05, 0.0))
			for i in 3:
				var a := TAU * i / 3
				k.tube([Vector3(cos(a) * 0.7, 5.9, sin(a) * 0.7), Vector3(cos(a) * 2.2, 3.4, sin(a) * 2.2), Vector3(cos(a) * 3.7, 1.0, sin(a) * 3.7)], [0.22, 0.2, 0.1], Color(1.0, 0.4, 0.0, 0.2), 6)
		"tower":
			k.tube([Vector3.ZERO, Vector3(0, 5.0, 0)], [1.3, 1.1], stone, 12)
			k.cone(Vector3(0, 5.0, 0), Vector3(0, 7.6, 0), 1.6, Color(0.42, 0.24, 0.62), 12)
			for i in 3:
				k.box(Vector3(0, 1.6 + i * 1.2, 1.2), Vector3(0.34, 0.55, 0.12), Color(1.0, 0.82, 0.35, 0.15))
			k.fan([Vector3(0, 7.5, 0), Vector3(0, 8.4, 0), Vector3(1.0, 8.0, 0)], Color(0.9, 0.3, 0.3))
		"island":
			k.ellipsoid(Vector3(0, 0, 0), Vector3(2.4, 0.45, 2.4), def.b, Basis.IDENTITY, 8, 14)
			k.cone(Vector3(0, -0.1, 0), Vector3(0.3, -3.2, 0), 2.2, Color(0.5, 0.36, 0.28), 9)
			k.tube([Vector3(0.4, 0.3, 0), Vector3(0.4, 1.4, 0)], [0.18, 0.13], bark)
			k.ellipsoid(Vector3(0.4, 1.9, 0), Vector3(0.95, 0.8, 0.95), Color(0.98, 0.6, 0.75) if def.id == "gardens" else Color(0.26, 0.62, 0.28))
		"planet":
			var c := Color.from_hsv(rng.randf(), 0.55, 0.9)
			k.ellipsoid(Vector3.ZERO, Vector3.ONE * 2.2, c, Basis.IDENTITY, 14, 22, c.darkened(0.45))
			var pts := []
			var rad := []
			for i in 33:
				var a := TAU * i / 32
				pts.append(Vector3(cos(a) * 3.3, sin(a) * 0.7, sin(a) * 3.3))
				rad.append(0.14)
			k.tube(pts, rad, Color(0.95, 0.85, 0.65, 0.6), 6)
		"asteroid":
			k.ellipsoid(Vector3(0, 0.6, 0), Vector3(0.95, 0.7, 0.85), Color(0.35, 0.3, 0.45), Basis.from_euler(Vector3(0.5, 0.3, 0.2)), 5, 7)
			k.crystal(Vector3(0.2, 1.0, 0), Vector3(0.5, 1.9, 0.1), 0.22, Color(0.7, 0.55, 1.0, 0.4))
	return k

func _obstacles() -> void:
	for o in ArenaDefs.obstacles(def.id):
		var p := Vector3(o[0].x, 0, o[0].y)
		var s: float = o[1]
		_prop(def.obstacle, p, s * (0.85 if def.obstacle != "deadtree" else 0.75))
		var k := MeshKit.new()
		for i in 9:
			var a := TAU * i / 9
			k.ellipsoid(Vector3(cos(a), 0.0, sin(a)) * s * 0.92, Vector3(0.24, 0.17, 0.24), def.a.lerp(Color(0.5, 0.5, 0.55), 0.5), Basis(Vector3.UP, a), 4, 6)
		_add(k, still_mat, p)

func _scenery() -> void:
	var r := ArenaDefs.RADIUS
	var count: int = (4 if def.id == "forest" else 3) if Game.is_tv_build() else ([14, 26, 38, 46][clampi(quality, 0, 3)] if def.id == "forest" else [10, 18, 30, 38][clampi(quality, 0, 3)])
	for i in count:
		var kind: String = def.props[i % def.props.size()]
		var a: float = TAU * i / count + rng.randf_range(-0.05, 0.05)
		var dist := r + rng.randf_range(3.2, 9.0)
		var s := rng.randf_range(0.7, 1.25)
		var y := -0.7
		# The camera looks from +Z: keep the near side low so it never hides the action.
		var near := sin(a) > 0.45
		if near:
			if kind in ["tree", "blossom", "pine", "pillar", "tower", "volcano", "deadtree", "kelp", "planet"]:
				s *= 0.45
			dist += 2.0
		if def.liquid != null:
			if kind in ["volcano", "island", "tower"]:
				dist = r + rng.randf_range(10.0, 22.0)
			else:
				dist = r + rng.randf_range(2.0, 2.3)
				y = -0.35
		if kind in ["island", "planet", "asteroid"]:
			if near:
				continue
			dist = r + rng.randf_range(8.0, 24.0)
			y = rng.randf_range(-3.0, 3.0)
		_prop(kind, Vector3(cos(a) * dist, y, sin(a) * dist), s)

func _grass() -> void:
	if Game.is_tv_build() or def.grass == null:
		return
	var k := MeshKit.new()
	var c: Color = def.grass
	for i in 5:
		var a := TAU * i / 5
		var base := Vector3(cos(a), 0, sin(a)) * 0.09
		k.cone(base, base * 2.6 + Vector3(0, 0.3 + (i % 2) * 0.14, 0), 0.042, c.darkened(0.12), 4, c.lightened(0.35))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = k.build()
	mm.instance_count = ([60, 120, 320, 560][clampi(quality, 0, 3)]) if def.id == "forest" else [40, 80, 180, 320][clampi(quality, 0, 3)]
	for i in mm.instance_count:
		var a := rng.randf() * TAU
		var d := sqrt(rng.randf()) * (ArenaDefs.RADIUS + 1.6)
		var t := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.6, 1.3)), Vector3(cos(a) * d, 0, sin(a) * d))
		mm.set_instance_transform(i, t)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = sway_mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)

func _particles() -> void:
	if Game.is_tv_build():
		return
	var cfg: Array = {
		"fireflies": [Color(1.0, 0.95, 0.4), 0.07, Vector3(0, 0.1, 0), 0.5, 2.0], "snow": [Color(1, 1, 1), 0.06, Vector3(0.2, -1.0, 0), 0.3, 6.0],
		"embers": [Color(1.0, 0.45, 0.05), 0.07, Vector3(0.1, 0.8, 0), 0.5, 1.0], "leaves": [Color(0.6, 0.8, 0.25), 0.11, Vector3(0.6, -0.5, 0.2), 0.4, 5.0],
		"sparkles": [Color(0.7, 0.9, 1.0), 0.06, Vector3(0, 0.3, 0), 0.3, 2.0], "petals": [Color(1.0, 0.7, 0.82), 0.11, Vector3(0.7, -0.4, 0.3), 0.5, 5.0],
		"bubbles": [Color(0.7, 0.95, 1.0), 0.1, Vector3(0, 0.9, 0), 0.2, 0.5], "wisps": [Color(0.75, 0.4, 1.0), 0.09, Vector3(0, 0.35, 0), 0.5, 1.5],
		"sand": [Color(1.0, 0.85, 0.55), 0.045, Vector3(3.0, 0.0, 0.5), 0.5, 1.0], "stars": [Color(1.0, 0.95, 0.85), 0.07, Vector3(0, -0.15, 0), 0.1, 3.0],
	}[def.particles]
	var mesh := SphereMesh.new()
	mesh.radius = cfg[1]
	mesh.height = cfg[1] * (0.7 if def.particles in ["leaves", "petals"] else 2.0)
	mesh.radial_segments = 6
	mesh.rings = 3
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = cfg[0]
	mesh.material = m
	var p := CPUParticles3D.new()
	p.mesh = mesh
	p.amount = ([10, 40, 70, 90][clampi(quality, 0, 3)]) if def.id == "forest" else [10, 20, 40, 60][clampi(quality, 0, 3)]
	p.lifetime = 8.0
	p.preprocess = 8.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(18, 2.0, 16)
	p.position = Vector3(0, cfg[4], 0)
	p.direction = cfg[2].normalized() if cfg[2].length() > 0.01 else Vector3.UP
	p.initial_velocity_min = cfg[2].length() * 0.5
	p.initial_velocity_max = cfg[2].length() * 1.4
	p.spread = 25.0
	p.gravity = Vector3.ZERO
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.2
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)

func _process(delta: float) -> void:
	if Game.is_tv_build():
		return
	time += delta
	for f in floating:
		f[0].position.y = f[1] + sin(time * 0.7 + f[2]) * 0.45
	for s in spinning:
		s.rotation.y += delta * 0.15
