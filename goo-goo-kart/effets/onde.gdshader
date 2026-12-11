shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform vec4 teinte : source_color = vec4(0.35,1.0,0.83,1.0);

void fragment() {
	float phase = fract(UV.x * 32.0 - TIME * 1.65);
	float repere = smoothstep(0.08, 0.15, phase) * (1.0 - smoothstep(0.26, 0.37, phase));
	ALBEDO = mix(teinte.rgb * 0.78, vec3(1.,0.985,0.76), repere * 0.93);
}
