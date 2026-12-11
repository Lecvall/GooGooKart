shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
uniform vec4 teinte : source_color = vec4(0.35, 0.8, 1.0, 1.0);

float hexagones(vec2 p) {
	vec2 pas = vec2(1.0, 1.732);
	vec2 a = mod(p, pas) - pas * 0.5;
	vec2 b = mod(p - pas * 0.5, pas) - pas * 0.5;
	vec2 h = abs(dot(a,a) < dot(b,b) ? a : b);
	return max(h.x, dot(h, vec2(0.5, 0.866)));
}

void fragment() {
	float bord = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 1.8);
	float grille = smoothstep(0.45, 0.49, hexagones(UV * vec2(32., 13.856)));
	float reflet = smoothstep(0.89, 0.99, dot(normalize(NORMAL), normalize(vec3(-0.4,0.65,0.58))));
	vec3 irise = 0.5 + 0.5 * cos(8.0 * UV.y + bord * 4.0 + TIME * 0.9 + vec3(0.0,2.0,4.0));
	ALBEDO = mix(mix(teinte.rgb, irise, 0.67), vec3(0.9,1.,1.), reflet + grille*0.16);
	ALPHA = 0.045 + 0.59 * bord + grille * 0.13 + reflet * 0.26;
}
