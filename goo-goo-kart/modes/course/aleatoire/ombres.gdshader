shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	ALBEDO = vec3(0.0);
	ALPHA = COLOR.a * (1.0 - smoothstep(0.24, 1.0, dot(p, p)));
}
