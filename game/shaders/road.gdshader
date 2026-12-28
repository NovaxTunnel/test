shader_type spatial;
// PBR ground with rain wetness, puddles and ripples.
render_mode cull_back;

global uniform float wetness;
global uniform float rain_amount;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap;
uniform sampler2D arm_tex : filter_linear_mipmap;
uniform float tiling = 0.25;
uniform vec3 tint : source_color = vec3(1.0);
uniform float puddle_strength = 1.0;

varying vec3 wpos;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec2 ripple(vec2 p, float t) {
	vec2 cell = floor(p);
	vec2 f = fract(p) - 0.5;
	float ph = fract(t * 1.3 + hash(cell));
	float d = length(f);
	float ring = sin((d - ph * 0.5) * 40.0) * smoothstep(0.06, 0.0, abs(d - ph * 0.5)) * (1.0 - ph);
	return normalize(f + 0.0001) * ring;
}

void fragment() {
	vec2 uv = wpos.xz * tiling;
	vec3 col = texture(albedo_tex, uv).rgb * tint * COLOR.rgb;
	float macro = noise(wpos.xz * 0.07);
	col *= 0.85 + 0.3 * macro;
	vec3 arm = texture(arm_tex, uv).rgb;
	float puddle = smoothstep(0.55, 0.68, noise(wpos.xz * 0.16 + 3.7) * 0.75 + noise(wpos.xz * 0.9) * 0.25) * wetness * puddle_strength;
	ALBEDO = col * mix(1.0, 0.55, wetness) * mix(1.0, 0.7, puddle);
	ROUGHNESS = mix(mix(arm.g, arm.g * 0.35, wetness), 0.03, puddle);
	METALLIC = 0.0;
	SPECULAR = mix(0.4, 0.7, wetness);
	AO = arm.r;
	vec3 n = texture(normal_tex, uv).rgb;
	vec2 rp = vec2(0.0);
	if (rain_amount > 0.05) {
		rp = ripple(wpos.xz * 2.5, TIME) * rain_amount * puddle;
	}
	NORMAL_MAP = mix(n, vec3(0.5, 0.5, 1.0), puddle) + vec3(rp * 0.35, 0.0);
}
