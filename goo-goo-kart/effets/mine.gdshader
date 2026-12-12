shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform vec4 teinte : source_color = vec4(1.0, 0.13, 0.55, 1.0);

void fragment() {
	vec2 pixel = floor(fract(UV * vec2(3.0, 2.0)) * 6.0);
	float saut = mod(floor(TIME * 4.0), 6.0);
	float bande = step(abs(pixel.y - saut), 0.1) * step(1.0, pixel.x);
	ALBEDO = mix(teinte.rgb, vec3(0.20, 1.0, 0.86), bande);
}
