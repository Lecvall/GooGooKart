shader_type spatial;
// Immeubles : UV en mètres sur la façade, COLOR.a = graine de l'immeuble.
render_mode unshaded, shadows_disabled;
varying float altitude;
void vertex() {
	altitude = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}
float hasard(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}
void fragment() {
	vec2 pas = vec2(3.4, 4.4);
	vec2 q = UV / pas;
	vec2 cellule = floor(q);
	vec2 f = abs(fract(q) - 0.5);
	vec2 w = fwidth(q);
	vec2 cadre = 1.0 - smoothstep(vec2(0.24, 0.30) - w, vec2(0.24, 0.30) + w, f);
	float graine = COLOR.a * 61.0;
	float tirage = hasard(cellule + graine);
	float teinte = hasard(cellule.yx * 1.7 + graine);
	vec3 lueur = mix(vec3(1.0, 0.20, 0.78), vec3(0.16, 0.80, 1.0), step(0.5, fract(teinte + COLOR.a * 3.0)));
	lueur = mix(lueur, vec3(1.0, 0.72, 0.30), step(0.86, teinte));
	// Quelques fenêtres s'allument et s'éteignent.
	float allumee = step(0.60, fract(tirage + 0.35 * floor(TIME * 0.25 + tirage * 9.0) * step(0.93, teinte)));
	float net = 1.0 - smoothstep(0.35, 0.9, max(w.x, w.y));
	float part = mix(0.13, cadre.x * cadre.y * allumee, net) * step(0.5, UV2.x);
	vec3 mur = COLOR.rgb * (0.72 + 0.28 * abs(NORMAL.x));
	vec3 c = mix(mur, lueur * (0.55 + 0.45 * tirage), part);
	// La brume violette de la rue mange le bas des tours.
	c = mix(c, vec3(0.36, 0.13, 0.55), 0.92 * smoothstep(-6.0, -52.0, altitude));
	ALBEDO = c;
}
