shader_type spatial;
// Procedural arena floor; each pattern gives an arena its own identity.

uniform vec3 color_a : source_color;
uniform vec3 color_b : source_color;
uniform vec3 color_c : source_color;
uniform int pattern = 0; // 0 meadow, 1 ice, 2 lava cracks, 3 tiles, 4 facets, 5 sand, 6 stars
uniform float arena_radius = 14.0;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec2 hash2(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}

// Returns distance to the nearest cell border and a per-cell random value.
vec2 cells(vec2 p) {
	vec2 g = floor(p);
	float d1 = 8.0;
	float d2 = 8.0;
	float id = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = g + vec2(float(x), float(y));
			vec2 h = hash2(c);
			float d = distance(p, c + h);
			if (d < d1) { d2 = d1; d1 = d; id = h.x; }
			else if (d < d2) { d2 = d; }
		}
	}
	return vec2(d2 - d1, id);
}

void fragment() {
	vec2 p = wpos.xz;
	float n = texture(noise, p * 0.045).r;
	float fine = texture(noise, p * 0.22).r;
	float r = length(p);
	vec3 col = mix(color_a, color_b, smoothstep(0.35, 0.68, n));
	col *= 0.9 + fine * 0.2;
	float emit = 0.0;
	float rough = 0.9;
	if (pattern == 1) {
		vec2 c = cells(p * 0.45);
		col = mix(col, color_c, (1.0 - smoothstep(0.0, 0.035, c.x)) * 0.7);
		rough = 0.25;
	} else if (pattern == 2) {
		vec2 c = cells(p * 0.4 + vec2(n));
		float crack = 1.0 - smoothstep(0.02, 0.09, c.x);
		col = mix(col, color_c, crack);
		emit = crack * (0.55 + sin(TIME * 2.0 + c.y * 6.0) * 0.3);
	} else if (pattern == 3) {
		vec2 q = p * 0.55;
		q.x += step(1.0, mod(q.y, 2.0)) * 0.5;
		vec2 f = abs(fract(q) - 0.5);
		float line = smoothstep(0.455, 0.49, max(f.x, f.y));
		col *= 0.88 + hash2(floor(q)).x * 0.22;
		col = mix(col, color_c, line * 0.75);
	} else if (pattern == 4) {
		vec2 c = cells(p * 0.55);
		col = mix(col, color_c, step(0.72, c.y) * 0.55);
		col += color_c * (1.0 - smoothstep(0.0, 0.05, c.x)) * 0.35;
		emit = step(0.93, c.y) * 0.5;
		rough = 0.35;
	} else if (pattern == 5) {
		float ripple = sin(p.x * 2.1 + p.y * 0.7 + n * 9.0);
		col = mix(col, color_c, smoothstep(0.55, 1.0, ripple) * 0.45);
	} else if (pattern == 6) {
		vec2 h = hash2(floor(p * 3.0));
		float star = step(0.975, h.x) * smoothstep(0.35, 0.0, length(fract(p * 3.0) - 0.5));
		col = mix(col, color_c, smoothstep(0.6, 0.9, texture(noise, p * 0.02 + vec2(TIME * 0.004)).r) * 0.6);
		col += vec3(star);
		emit = star * (1.0 + sin(TIME * 3.0 + h.y * 30.0));
	} else {
		col = mix(col, color_c, step(0.76, fine) * 0.5);
	}
	// Painted combat circle and boundary rim.
	float ring = smoothstep(0.09, 0.0, abs(r - arena_radius * 0.28) - 0.05);
	float border = smoothstep(0.22, 0.0, abs(r - arena_radius) - 0.12);
	col = mix(col, color_c * 1.25, ring * 0.45);
	col = mix(col, color_c * 1.4, border);
	col *= 1.0 - smoothstep(arena_radius, arena_radius + 2.5, r) * 0.3;
	ALBEDO = col;
	ROUGHNESS = rough;
	EMISSION = color_c * (emit + border * 0.35);
}
