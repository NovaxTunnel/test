class_name Mats
extends RefCounted
## Shared PBR material library (created once, reused by every chunk).

static var cache := {}
static var night_emitters: Array = []

static func tex(folder: String, file: String) -> Texture2D:
	return load("res://assets/textures/%s/%s.jpg" % [folder, file])

static func pbr(name: String, folder: String, tile: float, tint := Color.WHITE, metal := 0.0, rough := 1.0) -> Material:
	if cache.has(name):
		return cache[name]
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex(folder, "albedo")
	m.albedo_color = tint
	m.normal_enabled = true
	m.normal_texture = tex(folder, "normal")
	m.ao_enabled = true
	m.ao_texture = tex(folder, "arm")
	m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.roughness_texture = tex(folder, "arm")
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.roughness = rough
	m.metallic = metal
	m.uv1_scale = Vector3(tile, tile, 1)
	m.vertex_color_use_as_albedo = true
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	cache[name] = m
	return m

static func flat(name: String, color: Color, rough := 0.6, metal := 0.0, emission := 0.0) -> StandardMaterial3D:
	if cache.has(name):
		return cache[name]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	m.vertex_color_use_as_albedo = true
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	cache[name] = m
	return m

## Emissive material whose energy follows the night factor.
static func lamp(name: String, color: Color, energy: float) -> StandardMaterial3D:
	var m := flat(name, color, 0.3, 0.0, 0.001)
	if not night_emitters.any(func(e): return e[0] == m):
		night_emitters.append([m, energy])
	return m

static func set_night(n: float) -> void:
	for e in night_emitters:
		e[0].emission_energy_multiplier = 0.05 + e[1] * n
	if cache.has("lightpool"):
		cache["lightpool"].albedo_color = Color(1.0, 0.72, 0.4, 0.55 * n)

static func ground(name: String, folder: String, tile: float, tint := Color.WHITE, puddles := 1.0) -> Material:
	if cache.has(name):
		return cache[name]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/road.gdshader")
	m.set_shader_parameter("albedo_tex", tex(folder, "albedo"))
	m.set_shader_parameter("normal_tex", tex(folder, "normal"))
	m.set_shader_parameter("arm_tex", tex(folder, "arm"))
	m.set_shader_parameter("tiling", tile)
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("puddle_strength", puddles)
	cache[name] = m
	return m

static func glass(name: String, room: Vector2, tint: float, lit: float, shop := false) -> ShaderMaterial:
	if cache.has(name):
		return cache[name]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/window.gdshader")
	m.set_shader_parameter("room_size", room)
	m.set_shader_parameter("glass_tint", tint)
	m.set_shader_parameter("lit_ratio", lit)
	m.set_shader_parameter("shop", 1.0 if shop else 0.0)
	cache[name] = m
	return m

static func foliage(name: String, file: String) -> StandardMaterial3D:
	if cache.has(name):
		return cache[name]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/textures/foliage/%s.png" % file)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.4
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.85
	m.vertex_color_use_as_albedo = true
	m.backlight_enabled = true
	m.backlight = Color(0.25, 0.35, 0.12)
	cache[name] = m
	return m

static func light_pool() -> StandardMaterial3D:
	if cache.has("lightpool"):
		return cache["lightpool"]
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1))
	grad.set_color(1, Color(1, 1, 1, 0))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 64
	gt.height = 64
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = gt
	m.albedo_color = Color(1.0, 0.72, 0.4, 0.0)
	cache["lightpool"] = m
	return m

# Shortcuts ------------------------------------------------------------------
static func asphalt() -> Material: return ground("asphalt", "asphalt", 0.22, Color(0.62, 0.62, 0.66))
static func sidewalk() -> Material: return ground("sidewalk", "paving", 0.35, Color(0.95, 0.93, 0.9), 0.5)
static func plaza() -> Material: return ground("plaza", "tile", 0.3, Color(0.95, 0.9, 0.82), 0.4)
static func grass() -> Material: return ground("grass", "grass", 0.25, Color(0.75, 0.95, 0.65), 0.1)
static func sand() -> Material: return ground("sand", "sand", 0.08, Color(1.0, 0.92, 0.76), 0.0)
static func brick() -> Material: return pbr("brick", "brick", 0.45)
static func plaster() -> Material: return pbr("plaster", "plaster", 0.3)
static func concrete() -> Material: return pbr("concrete", "concrete", 0.25)
static func stone() -> Material: return pbr("stone", "tile", 0.35)
static func roof() -> Material: return pbr("roof", "roof", 0.25, Color(0.8, 0.78, 0.76))
static func corrugated() -> Material: return pbr("corrugated", "metal", 0.4, Color(0.85, 0.87, 0.9), 0.55, 0.8)
static func wood() -> Material: return pbr("wood", "wood", 0.6)
static func bark() -> Material: return pbr("bark", "bark", 0.7)
static func trim() -> Material: return flat("trim", Color(0.86, 0.84, 0.8), 0.7)
static func dark_metal() -> Material: return flat("darkmetal", Color(0.12, 0.13, 0.15), 0.4, 0.7)
static func chrome() -> Material: return flat("chrome", Color(0.75, 0.77, 0.8), 0.2, 0.9)
static func white_paint() -> Material: return ground("whitepaint", "concrete", 0.6, Color(1.7, 1.7, 1.65), 0.6)
static func yellow_paint() -> Material: return ground("yellowpaint", "concrete", 0.6, Color(2.2, 1.6, 0.25), 0.6)
static func colored() -> Material: return flat("colored", Color.WHITE, 0.65)
static func gloss() -> Material: return flat("gloss", Color.WHITE, 0.2, 0.35)
