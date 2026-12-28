shader_type spatial;
render_mode cull_back;

uniform vec3 deep : source_color = vec3(0.01, 0.12, 0.17);
uniform vec3 shallow : source_color = vec3(0.08, 0.45, 0.45);
uniform float shore_z = 500.0;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec2 wave(vec2 p, vec2 dir, float freq, float speed) {
	return dir * cos(dot(p, dir) * freq + TIME * speed) * freq;
}

void fragment() {
	vec2 g = wave(wpos.xz, vec2(0.1, -1.0), 0.45, 1.4) * 0.22 + wave(wpos.xz, vec2(0.8, -0.6), 1.1, 2.1) * 0.07
		+ wave(wpos.xz, vec2(-0.7, -0.7), 2.7, 3.3) * 0.025;
	vec3 n = normalize(vec3(-g.x, 1.0, -g.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float shore = clamp((wpos.z - shore_z) / 60.0, 0.0, 1.0);
	float foam = smoothstep(0.75, 1.0, sin((wpos.z - shore_z) * 0.7 + TIME * 1.6 + sin(wpos.x * 0.15))) * (1.0 - smoothstep(0.0, 0.3, shore));
	ALBEDO = mix(mix(shallow, deep, shore), vec3(0.9), foam);
	ROUGHNESS = mix(0.06, 0.6, foam);
	METALLIC = 0.25;
	SPECULAR = 0.8;
}
