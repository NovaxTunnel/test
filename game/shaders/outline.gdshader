shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;

uniform float width = 0.028;
uniform vec3 outline_color : source_color = vec3(0.09, 0.05, 0.14);

void vertex() {
	VERTEX += NORMAL * width;
}

void fragment() {
	ALBEDO = outline_color;
}
