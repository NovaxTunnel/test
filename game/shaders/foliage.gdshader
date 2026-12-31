shader_type spatial;
render_mode cull_back;
// Vertex-coloured scenery with a wind sway that grows with height.

uniform float sway = 0.0;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = max(VERTEX.y, 0.0);
	VERTEX.x += sin(TIME * 1.6 + w.x * 0.6 + w.z * 0.4) * sway * h * 0.06;
	VERTEX.z += cos(TIME * 1.3 + w.z * 0.5) * sway * h * 0.04;
}

void fragment() {
	vec3 base = pow(COLOR.rgb, vec3(2.2));
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = base;
	ROUGHNESS = 0.85;
	EMISSION = base * ((1.0 - COLOR.a) * 2.0 + rim * 0.18);
}
