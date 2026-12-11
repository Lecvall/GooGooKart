shader_type spatial;

varying vec3 position_locale;
uniform vec4 chair : source_color = vec4(0.82, 0.39, 0.36, 1.0);
uniform vec4 gras : source_color = vec4(1.0, 0.80, 0.65, 1.0);
uniform vec4 couenne : source_color = vec4(0.65, 0.34, 0.16, 1.0);

void vertex() {
	position_locale = VERTEX;
}

void fragment() {
	float bord = smoothstep(-0.3, 0.20, position_locale.y);
	float marbrure = abs(position_locale.x + 0.28 * position_locale.z - 0.13);
	float filet = 1.0 - smoothstep(0.035, 0.086, marbrure);
	ALBEDO = mix(mix(couenne.rgb, chair.rgb, bord), gras.rgb, filet * bord);
	ROUGHNESS = 0.54;
}
