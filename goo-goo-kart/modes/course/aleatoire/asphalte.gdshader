shader_type spatial;
render_mode unshaded, fog_disabled;

uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform float tour;
uniform float rive;

float bande(float x, float rayon, float filtre) {
	return 1.0 - smoothstep(rayon - filtre, rayon + filtre, abs(x));
}

void fragment() {
	// UV en mètres. Filtrer la peinture à la taille du pixel évite le
	// scintillement des pointillés et du damier en perspective rasante.
	float dx = max(0.001, fwidth(UV.x) * 0.5);
	float dy = max(0.001, fwidth(UV.y) * 0.5);
	float bord = rive - abs(UV.x);
	float bruit = texture(grain, UV * 0.13).r - 0.5;
	float bitume = 0.275 + 0.067 * bruit;
	// Les faisceaux de la régie sont peints sur le bitume. Aucune lumière
	// ponctuelle à calculer sur la piste ou sur les personnages.
	float t = UV.y / tour;
	if (t > 0.63 && t < 0.97) {
		float scene = smoothstep(0.63, 0.68, t) - smoothstep(0.91, 0.97, t);
		vec2 projecteur = vec2(UV.x * 0.1, (mod(UV.y, 52.0) - 26.0) * 0.056);
		bitume += scene * (0.105 * (1.0 - smoothstep(0.25, 1.0, dot(projecteur, projecteur))) - 0.049);
	}
	bitume -= 0.14 * (1.0 - smoothstep(0.0, 0.95, bord));
	bitume += 0.048 * bande(bord - 0.54, 0.25, 0.44 + dx);
	float blanc = 0.95 + bruit * 0.05;
	float ligne = bande(bord - 0.54, 0.135, dx);
	float marque = bande(UV.x, 0.145, dx) * min(1.0, 0.23 / dx);
	float tiret = bande(mod(UV.y, 7.5) - 3.75, 1.64, dy);
	float l = mix(bitume, blanc, max(ligne, marque * tiret));

	float depart = min(UV.y, tour - UV.y);
	if (depart < 1.6 && bord > 0.65) {
		float carre = mod(floor(UV.x / 0.56) + floor(UV.y < 1.6 ? UV.y / 0.56 : -depart / 0.56), 2.0);
		float damier = mix(0.5, mix(0.055, blanc, carre), 1.0 - smoothstep(0.08, 0.4, dx + dy));
		l = mix(l, mix(damier, blanc, smoothstep(1.12 - dy, 1.12 + dy, depart)), bande(depart, 1.23, dy));
	}
	ALBEDO = vec3(l);
}
