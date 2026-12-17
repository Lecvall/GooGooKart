shader_type spatial;
render_mode unshaded, fog_disabled;

uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform float tour;
uniform float rive;
uniform bool allege = false;

float bande(float x, float rayon, float filtre) {
	return 1.0 - smoothstep(rayon - filtre, rayon + filtre, abs(x));
}

float rectangle(vec2 p, vec2 taille, vec2 filtre) {
	return bande(p.x, taille.x, filtre.x) * bande(p.y, taille.y, filtre.y);
}

vec3 maree(vec3 sol, vec2 p, vec2 filtre, float bord, float bruit) {
	float rive_encre = 1.45 + 1.15 * sin(p.y * 0.26 + sign(p.x))
		+ 0.68 * sin(p.y * 0.57 - sign(p.x)) + bruit * 0.8;
	float largeur = 0.30 + filtre.x + filtre.y * 0.28;
	float peinture = 1.0 - smoothstep(rive_encre - largeur, rive_encre + largeur, bord);
	// Les bords de la coulure se divisent en gouttes à deux échelles.
	float cellule = floor(p.y / 8.0);
	float jet = sin(cellule * 2.3 + sign(p.x));
	vec2 point = vec2((bord - 2.95 + 0.83 * jet) * 0.89, (mod(p.y, 8.0) - 4.0) * 0.39);
	point.x += point.y * (0.36 + jet * 0.15);
	float lobes = 0.11 * sin(point.y * 8.0 + jet) + 0.09 * sin(point.x * 11.0);
	float d = length(point) + lobes;
	float goutte = 1.0 - smoothstep(0.55 - largeur * 0.32, 0.56 + largeur * 0.32, d);
	vec2 grain_encre = vec2(point.x - 0.56 - 0.17 * jet, (mod(p.y + 2.2, 4.0) - 2.0) * 0.9);
	float eclaboussure = 1.0 - smoothstep(0.12, 0.23 + largeur * 0.25, length(grain_encre));
	vec3 encre = vec3(0.036, 0.045, 0.042);
	sol = mix(sol, encre, max(peinture, max(goutte * 0.97, eclaboussure * 0.88)));
	float reflet = bande(bord - rive_encre + 0.27, 0.25, min(0.39, largeur)) * smoothstep(-0.15, 0.52, sin(p.y * 0.18));
	float couleur = smoothstep(0.27, 0.85, sin(p.y * 0.048 + sign(p.x)));
	float filet = bande(d - 0.38, 0.072, min(0.13, largeur * 0.16)) * smoothstep(0.04, 0.44, point.x);
	return mix(sol, mix(vec3(0.78), vec3(0.32, 0.67, 0.35), couleur), max(reflet * 0.76, filet * 0.58));
}

vec3 pellicule(vec3 sol, vec2 p, vec2 filtre, float bord) {
	float bordure = bande(bord - 1.73, 1.43, filtre.x);
	float ruban = bande(bord - 1.67, 0.55, filtre.x) * bande(mod(p.y, 5.26) - 2.63, 2.25, filtre.y);
	float perforation = bande(mod(p.y, 2.63) - 1.31, 0.56, filtre.y);
	float lumiere = (bande(bord - 0.92, 0.29, filtre.x) + bande(bord - 2.41, 0.28, filtre.x)) * perforation;
	float rail = bande(bord - 2.80, 0.115, filtre.x) + bande(bord - 3.14, 0.115, filtre.x);
	float traverse = bande(bord - 2.92, 0.30, filtre.x) * bande(mod(p.y, 3.0) - 1.50, 0.18, filtre.y);
	sol = mix(sol, vec3(0.085), bordure);
	sol = mix(sol, vec3(0.47), ruban * 0.78);
	sol = mix(sol, vec3(0.85), lumiere * 0.94);
	sol = mix(sol, vec3(0.67, 0.22, 0.18), clamp(rail + traverse * 0.67, 0.0, 1.0));
	vec2 cellule = vec2(bord - 3.55, mod(p.y + 6.0 * sign(p.x), 21.0) - 10.5);
	float croix = max(rectangle(cellule, vec2(0.91, 0.18), filtre),
		rectangle(cellule, vec2(0.18, 1.33), filtre));
	return mix(sol, vec3(0.76, 0.65, 0.59), croix * 0.69);
}

void fragment() {
	// UV en mètres. Même couverture de peinture en perspective rasante.
	vec2 filtre = max(vec2(0.001), fwidth(UV) * 0.56);
	float bord = rive - abs(UV.x);
	float t = UV.y / tour;
	float lagune = smoothstep(0.303, 0.329, t) * (1.0 - smoothstep(0.635, 0.671, t));
	float regie = smoothstep(0.641, 0.673, t) * (1.0 - smoothstep(0.982, 1.0, t));
	float bruit = texture(grain, UV * 0.13).r - 0.5;
	float bitume = 0.24 + 0.045 * bruit + 0.075 * lagune - 0.052 * regie;
	if (!allege) {
		bitume += 0.040 * (texture(grain, UV * vec2(0.015, 0.0045)).r - 0.5);
	}
	vec3 couleur = vec3(bitume);
	if (regie > 0.0) {
		float offset = allege ? 0.0 : sin(TIME * 0.81 + floor(UV.y / 37.0) * 1.6) * 4.8;
		vec2 projecteur = vec2((UV.x - offset) * 0.20, (mod(UV.y, 37.0) - 18.5) * 0.116);
		float eclaire = 1.0 - smoothstep(0.16, 1.0, dot(projecteur, projecteur));
		vec3 scene = bord < 4.65 ? pellicule(couleur, UV, filtre, bord) : couleur;
		scene += vec3(0.29, 0.24, 0.20) * eclaire;
		couleur = mix(couleur, scene, regie);
	}
	if (lagune > 0.0 && bord < 5.2) {
		couleur = mix(couleur, maree(vec3(bitume), UV, filtre, bord, bruit), lagune);
	}
	float depart = min(UV.y, tour - UV.y);
	float blanc = 0.95 + bruit * 0.05;
	float ligne = bande(bord - 0.48, 0.124, filtre.x);
	float marque = bande(UV.x, 0.145, filtre.x) * min(1.0, 0.23 / filtre.x);
	float tiret = bande(mod(UV.y, 7.5) - 3.75, 1.64, filtre.y);
	couleur = mix(couleur, vec3(blanc), max(ligne, marque * tiret));

	if (depart < 1.6 && bord > 0.65) {
		float carre = mod(floor(UV.x / 0.56) + floor(UV.y < 1.6 ? UV.y / 0.56 : -depart / 0.56), 2.0);
		float damier = mix(0.5, mix(0.055, blanc, carre), 1.0 - smoothstep(0.08, 0.4, filtre.x + filtre.y));
		couleur = mix(couleur, vec3(mix(damier, blanc, smoothstep(1.12 - filtre.y, 1.12 + filtre.y, depart))),
			bande(depart, 1.23, filtre.y));
	}
	ALBEDO = couleur;
}
