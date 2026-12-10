shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
uniform vec4 teinte : source_color = vec4(0.35, 0.8, 1.0, 1.0);

void fragment() {
	float bord = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 2.2);
	vec3 irise = 0.5 + 0.5 * cos(10.0 * UV.y + TIME * 3.0 + vec3(0.0, 2.0, 4.0));
	ALBEDO = mix(teinte.rgb, irise, 0.55);
	ALPHA = 0.08 + 0.75 * bord;
}
