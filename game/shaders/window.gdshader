shader_type spatial;
// Glass with interior mapping: every window shows a parallax room that is lit at night.
render_mode cull_back;

global uniform float night;

uniform vec2 room_size = vec2(3.0, 3.2);
uniform float room_depth = 3.5;
uniform float glass_tint = 0.5;
uniform float lit_ratio = 0.45;
uniform float shop = 0.0;

varying vec3 wpos;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 17231.77); }

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 world_n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 t = normalize(cross(vec3(0.0, 1.0, 0.0), world_n));
	vec3 view = normalize(wpos - CAMERA_POSITION_WORLD);
	vec3 rd = vec3(dot(view, t), view.y, max(0.001, dot(view, -world_n)));
	vec2 p = vec2(dot(wpos, t), wpos.y - 0.1);
	vec2 cell = floor(p / room_size);
	vec2 local = p - cell * room_size;
	vec3 ro = vec3(local, 0.0);
	vec3 far_plane = vec3(rd.x > 0.0 ? room_size.x : 0.0, rd.y > 0.0 ? room_size.y : 0.0, room_depth);
	vec3 th = (far_plane - ro) / rd;
	float d = min(min(th.x, th.y), th.z);
	vec3 hit = ro + rd * d;
	float h = hash(cell + floor(world_n.xz * 3.0) * 13.0);
	vec3 wall = mix(vec3(0.7, 0.63, 0.52), vec3(0.52, 0.57, 0.6), step(0.6, h));
	wall = mix(wall, vec3(0.66, 0.5, 0.42), step(0.85, h));
	vec3 room;
	if (d == th.z) {
		room = wall;
		vec2 q = hit.xy / room_size;
		float furniture = step(abs(q.x - 0.3 - h * 0.3), 0.18) * step(q.y, 0.3 + 0.15 * h);
		float picture = step(abs(q.x - 0.7), 0.1) * step(abs(q.y - 0.6), 0.09);
		room = mix(room, vec3(0.22, 0.14, 0.09), furniture);
		room = mix(room, vec3(0.2, 0.35, 0.4), picture);
		if (shop > 0.5) {
			// Shelving with bottles, jars and boxes drawn as rounded, shaded items.
			vec2 g = vec2(hit.x * 4.5, hit.y * 2.2);
			vec2 id = floor(g);
			vec2 f = fract(g) - vec2(0.5, 0.0);
			float hh = hash(id);
			float body = (1.0 - smoothstep(0.24, 0.3, abs(f.x))) * (1.0 - smoothstep(0.45 + 0.3 * hh, 0.5 + 0.3 * hh, f.y)) * step(0.08, f.y);
			vec3 goods = mix(vec3(0.55, 0.3, 0.16), vec3(0.16, 0.38, 0.4), step(0.5, hash(id + 7.0)));
			goods = mix(goods, vec3(0.75, 0.66, 0.45), step(0.75, hash(id + 13.0)));
			goods *= 0.75 + 0.5 * (1.0 - abs(f.x) * 2.5);
			vec3 back = vec3(0.62, 0.5, 0.36) * (0.8 + 0.2 * q.y);
			float shelf = 1.0 - smoothstep(0.05, 0.09, f.y);
			room = mix(mix(back, goods, body), vec3(0.24, 0.15, 0.09), shelf);
			room = mix(room, back, step(0.82, q.y));
			float counter = step(q.y, 0.24) * step(abs(q.x - 0.5), 0.3);
			room = mix(room, vec3(0.3, 0.17, 0.1), counter);
		}
	} else if (d == th.y) {
		room = rd.y > 0.0 ? vec3(0.85) : vec3(0.3, 0.2, 0.13);
		if (rd.y > 0.0) room += vec3(0.6) * step(length(hit.xz - vec2(room_size.x * 0.5, room_depth * 0.5)), 0.35);
	} else {
		room = wall * 0.75;
	}
	room *= 1.0 - 0.45 * clamp(hit.z / room_depth, 0.0, 1.0);
	float curtain = step(0.72, hash(cell * 1.7)) * step(local.x / room_size.x, 0.35) * (1.0 - shop);
	room = mix(room, vec3(0.8, 0.75, 0.66), curtain);
	float lit = step(1.0 - max(lit_ratio, shop), hash(cell * 3.1 + 5.0)) * (0.6 + 0.4 * hash(cell + 9.0));
	ALBEDO = room * mix(0.28, 0.1, glass_tint);
	EMISSION = room * lit * night * vec3(1.35, 1.05, 0.7) * (1.0 + shop * 0.6) + room * (1.0 - night) * (0.04 + shop * 0.12);
	// Curtain walls read as reflective glass, especially far away.
	float fade = glass_tint * clamp(length(wpos - CAMERA_POSITION_WORLD) / 90.0, 0.35, 0.9);
	ALBEDO = mix(ALBEDO, vec3(0.16, 0.24, 0.32), fade);
	EMISSION *= mix(1.0, 0.75, fade);
	ROUGHNESS = 0.04;
	METALLIC = glass_tint * 0.75;
	ALBEDO += vec3(0.05, 0.09, 0.12) * glass_tint;
}
