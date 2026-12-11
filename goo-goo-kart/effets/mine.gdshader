shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform vec4 teinte : source_color = vec4(1.0, 0.13, 0.55, 1.0);

float signal_pixel(vec2 uv) {
	vec2 cellule = floor(uv * vec2(12., 8.));
	return step(0.68, fract(sin(dot(cellule + floor(TIME * 10.),vec2(17.3,42.1))) * 4321.));
}

void fragment() {
	vec2 grille = floor(UV * vec2(20.0, 15.0));
	float bruit = fract(sin(dot(grille + floor(TIME * 12.0), vec2(31.7, 96.2))) * 7231.1);
	float bande = step(0.82, fract(UV.y * 8.0 - TIME * 2.0));
	ALBEDO = mix(vec3(0.10, 0.02, 0.20), teinte.rgb, step(0.62, bruit));
	ALBEDO = mix(ALBEDO, vec3(0.34, 1.0, 0.92), 0.85 * bande);
	ALBEDO += vec3(signal_pixel(UV + vec2(.07,0.)), signal_pixel(UV), signal_pixel(UV - vec2(.07,0.))) * .33;
}
