class_name DayNight
extends Node3D
## Sun/moon cycle, sky, fog and dynamic weather (clear, cloudy, rain, fog).

const HOUR_SECONDS := 60.0
# hour, sky top, horizon, sun colour, sun energy, ambient energy
const KEYS := [
	[0.0, Color(0.01, 0.015, 0.05), Color(0.05, 0.07, 0.14), Color(0.5, 0.62, 0.95), 0.34, 0.8],
	[5.0, Color(0.03, 0.05, 0.13), Color(0.16, 0.13, 0.2), Color(0.5, 0.55, 0.8), 0.14, 0.7],
	[6.5, Color(0.22, 0.34, 0.62), Color(1.0, 0.6, 0.38), Color(1.0, 0.62, 0.35), 0.8, 0.8],
	[9.0, Color(0.17, 0.39, 0.78), Color(0.68, 0.8, 0.92), Color(1.0, 0.93, 0.8), 1.35, 0.95],
	[15.0, Color(0.18, 0.4, 0.76), Color(0.72, 0.8, 0.9), Color(1.0, 0.9, 0.74), 1.3, 0.95],
	[18.2, Color(0.2, 0.25, 0.55), Color(1.0, 0.52, 0.28), Color(1.0, 0.55, 0.28), 0.95, 0.85],
	[19.8, Color(0.04, 0.06, 0.18), Color(0.3, 0.16, 0.26), Color(0.7, 0.45, 0.6), 0.2, 0.75],
	[21.0, Color(0.01, 0.015, 0.05), Color(0.05, 0.07, 0.14), Color(0.5, 0.62, 0.95), 0.34, 0.8],
	[24.0, Color(0.01, 0.015, 0.05), Color(0.05, 0.07, 0.14), Color(0.5, 0.62, 0.95), 0.34, 0.8],
]
# cloud cover, rain, fog density multiplier
const WEATHER := {1: [0.28, 0.0, 1.0], 2: [0.75, 0.0, 1.8], 3: [0.92, 1.0, 3.2], 4: [0.6, 0.0, 9.0]}

var sun := DirectionalLight3D.new()
var env := Environment.new()
var sky_mat := ShaderMaterial.new()
var rain := GPUParticles3D.new()
var time := 9.5
var running := true
var auto_weather := 1
var cover := 0.28
var rain_level := 0.0
var fog_mul := 1.0
var wet := 0.0
var follow := Vector3.ZERO
var _next_change := 140.0
var _flash := 0.0
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	var we := WorldEnvironment.new()
	sky_mat.shader = load("res://shaders/sky.gdshader")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.tonemap_white = 4.0
	env.glow_intensity = 0.55
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.1
	env.fog_enabled = true
	env.fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.08
	we.environment = env
	add_child(we)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.shadow_bias = 0.06
	sun.shadow_normal_bias = 1.6
	sun.shadow_blur = 1.2
	add_child(sun)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(22, 1, 22)
	pm.direction = Vector3(0.06, -1, 0)
	pm.spread = 2.0
	pm.initial_velocity_min = 22.0
	pm.initial_velocity_max = 27.0
	pm.gravity = Vector3(0, -6, 0)
	rain.process_material = pm
	var drop := QuadMesh.new()
	drop.size = Vector2(0.015, 0.6)
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.albedo_color = Color(0.72, 0.8, 0.95, 0.35)
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	drop.material = dm
	rain.draw_pass_1 = drop
	rain.lifetime = 0.8
	rain.preprocess = 0.8
	rain.local_coords = false
	rain.visibility_aabb = AABB(Vector3(-30, -30, -30), Vector3(60, 60, 60))
	rain.emitting = false
	add_child(rain)
	apply_quality()

func apply_quality() -> void:
	var p: Dictionary = G.preset()
	var shadows := int(G.settings.shadows)
	sun.shadow_enabled = shadows > 0
	sun.directional_shadow_max_distance = 55.0 if shadows == 1 else 110.0
	RenderingServer.directional_shadow_atlas_set_size(1024 if shadows == 1 else 2048 if G.settings.preset < 3 else 4096, true)
	env.glow_enabled = p.glow
	rain.amount = p.rain

func _sample() -> Array:
	for i in KEYS.size() - 1:
		var a: Array = KEYS[i]
		var b: Array = KEYS[i + 1]
		if time >= a[0] and time <= b[0]:
			var k: float = (time - a[0]) / (b[0] - a[0])
			return [a[1].lerp(b[1], k), a[2].lerp(b[2], k), a[3].lerp(b[3], k), lerpf(a[4], b[4], k), lerpf(a[5], b[5], k)]
	return [KEYS[0][1], KEYS[0][2], KEYS[0][3], KEYS[0][4], KEYS[0][5]]

func target_weather() -> int:
	var w := int(G.settings.weather)
	return auto_weather if w == 0 else w

func snap() -> void:
	var t: Array = WEATHER[target_weather()]
	cover = t[0]
	rain_level = t[1]
	fog_mul = t[2]
	wet = rain_level

func _process(delta: float) -> void:
	if running:
		time = fposmod(time + delta / HOUR_SECONDS, 24.0)
		_next_change -= delta
		if _next_change <= 0.0:
			_next_change = _rng.randf_range(100.0, 200.0)
			auto_weather = [1, 1, 1, 2, 2, 3, 4][_rng.randi_range(0, 6)]
	var t: Array = WEATHER[target_weather()]
	cover = move_toward(cover, t[0], delta * 0.12)
	rain_level = move_toward(rain_level, t[1], delta * 0.18)
	fog_mul = move_toward(fog_mul, t[2], delta * 1.2)
	wet = move_toward(wet, 1.0 if rain_level > 0.3 else 0.0, delta * (0.12 if rain_level > 0.3 else 0.015))
	var s := _sample()
	var night := clampf(1.0 - (s[3] - 0.36) / 0.6, 0.0, 1.0)
	night = maxf(night, rain_level * 0.25)
	var grey := clampf((cover - 0.35) / 0.6, 0.0, 1.0)
	var day_lum: float = clampf(s[3], 0.08, 1.0)
	var grey_col := Color(0.42, 0.46, 0.52) * day_lum
	grey_col.a = 1.0
	var top: Color = s[0].lerp(grey_col * 0.75, grey * 0.85)
	var hor: Color = s[1].lerp(grey_col, grey * 0.85)
	sky_mat.set_shader_parameter("top_color", top)
	sky_mat.set_shader_parameter("horizon_color", hor)
	sky_mat.set_shader_parameter("sun_color", s[2])
	sky_mat.set_shader_parameter("cloud_color", Color(1, 0.97, 0.94).lerp(s[1], 0.35) * clampf(day_lum, 0.07, 1.0) * (1.0 - rain_level * 0.45))
	sky_mat.set_shader_parameter("cloud_cover", cover)
	sky_mat.set_shader_parameter("star_amount", clampf(night - grey, 0.0, 1.0))
	# Sun by day, moon by night.
	var day := time > 5.8 and time < 19.4
	var ang := (time - 5.8) / 13.6 * PI if day else fposmod(time - 19.4, 24.0) / 10.4 * PI
	var dir := Vector3(cos(ang) * 0.8, maxf(sin(ang), 0.12) * 0.85, 0.45).normalized()
	sun.look_at_from_position(Vector3.ZERO, -dir, Vector3.UP)
	sun.light_color = s[2]
	sun.light_energy = s[3] * (1.0 - grey * 0.65) + _flash * 3.0
	env.ambient_light_color = top.lerp(hor, 0.55).lerp(Color(0.6, 0.62, 0.66), 0.35).lerp(Color(0.42, 0.5, 0.78), night * 0.8)
	env.ambient_light_energy = s[4] * (1.2 + night * 0.55) * (1.0 + _flash * 2.0)
	env.fog_light_color = hor.lerp(Color(0.55, 0.6, 0.7) * day_lum, 0.45)
	env.fog_density = 0.0009 * fog_mul
	var low: bool = G.preset().far < 600.0
	if low:
		env.fog_density = maxf(env.fog_density, 0.0028)
	WeatherState.night = night
	WeatherState.wetness = wet
	WeatherState.time = time
	RenderingServer.global_shader_parameter_set("night", night)
	RenderingServer.global_shader_parameter_set("wetness", wet)
	RenderingServer.global_shader_parameter_set("rain_amount", rain_level)
	Mats.set_night(night)
	rain.emitting = rain_level > 0.05
	rain.amount_ratio = clampf(rain_level, 0.05, 1.0)
	rain.global_position = follow + Vector3(0, 14, 0)
	_flash = move_toward(_flash, 0.0, delta * 6.0)
	if rain_level > 0.8 and _rng.randf() < delta * 0.035:
		_flash = 1.0
		Audio.play("thunder", 0.9, _rng.randf_range(0.8, 1.1))
