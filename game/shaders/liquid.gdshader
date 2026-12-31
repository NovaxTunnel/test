shader_type spatial;
// Stylised water / lava / cloud sea around the arena.

uniform vec3 deep : source_color;
uniform vec3 shallow : source_color;
uniform vec3 foam : source_color;
uniform float glow = 0.0;
uniform float shore = 16.0;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(wpos.x * 0.5 + TIME * 1.3) * 0.12 + cos(wpos.z * 0.4 + TIME) * 0.12;
}

void fragment() {
	vec2 p = wpos.xz * 0.035;
	float a = texture(noise, p + vec2(TIME * 0.012, TIME * 0.007)).r;
	float b = texture(noise, p * 1.7 - vec2(TIME * 0.01, 0.0)).r;
	float w = smoothstep(0.35, 0.65, (a + b) * 0.5);
	vec3 col = mix(deep, shallow, w);
	float lines = smoothstep(0.04, 0.0, abs(a - b) - 0.008);
	float r = length(wpos.xz);
	float surf = smoothstep(1.6, 0.0, r - shore - sin(TIME * 1.5 + a * 8.0) * 0.4);
	col = mix(col, foam, clamp(lines * 0.45 + surf * 0.7, 0.0, 1.0));
	ALBEDO = col;
	ROUGHNESS = 0.18;
	METALLIC = 0.1;
	EMISSION = col * glow;
}
