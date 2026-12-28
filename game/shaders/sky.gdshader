shader_type sky;
// Procedural sky: gradient, sun, drifting clouds and stars.

uniform vec3 top_color : source_color = vec3(0.2, 0.42, 0.8);
uniform vec3 horizon_color : source_color = vec3(0.7, 0.8, 0.9);
uniform vec3 sun_color : source_color = vec3(1.0, 0.9, 0.7);
uniform vec3 cloud_color : source_color = vec3(1.0);
uniform float cloud_cover = 0.35;
uniform float star_amount = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void sky() {
	float h = clamp(EYEDIR.y, 0.0, 1.0);
	vec3 col = mix(horizon_color, top_color, pow(h, 0.55));
	if (LIGHT0_ENABLED) {
		float s = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0);
		col += sun_color * (pow(s, 900.0) * 12.0 + pow(s, 12.0) * 0.25) * (1.0 - cloud_cover * 0.8);
	}
	if (EYEDIR.y > 0.02) {
		vec2 uv = EYEDIR.xz / (EYEDIR.y + 0.12) * 1.4 + vec2(TIME * 0.004, 0.0);
		float n = noise(uv) * 0.55 + noise(uv * 2.3) * 0.27 + noise(uv * 5.1) * 0.13 + noise(uv * 11.0) * 0.05;
		float c = smoothstep(1.0 - cloud_cover - 0.1, 1.0 - cloud_cover + 0.28, n);
		col = mix(col, cloud_color * (0.75 + 0.35 * noise(uv * 3.0)), c * smoothstep(0.02, 0.25, EYEDIR.y));
		vec2 sp = floor(EYEDIR.xz / (EYEDIR.y + 0.3) * 260.0);
		col += vec3(step(0.9975, hash(sp))) * star_amount * (1.0 - c);
	}
	if (EYEDIR.y < 0.0) {
		col = mix(horizon_color, horizon_color * 0.35, clamp(-EYEDIR.y * 3.0, 0.0, 1.0));
	}
	COLOR = col;
}
