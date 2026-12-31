shader_type spatial;
// Soft cel shading with rim light. Vertex colour alpha < 1 marks glowing parts.

uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0);
uniform vec3 tint : source_color = vec3(1.0);
uniform float rim_strength = 0.45;

varying vec4 vcol;

void vertex() {
	vcol = COLOR;
}

void fragment() {
	vec3 base = pow(vcol.rgb, vec3(2.2)) * tint;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(base, flash_color.rgb, flash);
	ROUGHNESS = 0.62;
	SPECULAR = 0.35;
	EMISSION = base * ((1.0 - vcol.a) * 2.2 + rim * rim_strength) + flash_color.rgb * flash * 0.8;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float band = smoothstep(-0.08, 0.22, ndl) * 0.8 + smoothstep(0.55, 0.72, ndl) * 0.2;
	DIFFUSE_LIGHT += band * ATTENUATION * LIGHT_COLOR / PI;
	vec3 h = normalize(VIEW + LIGHT);
	SPECULAR_LIGHT += smoothstep(0.96, 0.985, dot(NORMAL, h)) * ATTENUATION * LIGHT_COLOR * 0.07;
}
