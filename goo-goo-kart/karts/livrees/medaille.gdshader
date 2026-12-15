shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, depth_draw_always;

// Motifs en mètres dans Body, sans dépendance aux UV de la palette du kart.
// Pas de texture, boucle, écran lu ni éclairage personnalisé : GLES3/WebGL 2.
uniform mat4 repere_carrosserie;
uniform bool accent = false;
uniform bool bronze = false;
// Pilotée par KartRig pour les fantômes : alpha réel également en WebGL.
uniform float opacite_fantome : hint_range(0.0, 1.0) = 1.0;
uniform vec4 metal : source_color = vec4(0.72, 0.81, 0.91, 1.0);
uniform vec4 ombre : source_color = vec4(0.032, 0.065, 0.13, 1.0);
uniform vec4 filet : source_color = vec4(0.26, 0.8, 0.96, 1.0);

varying vec3 carrosserie;
varying vec3 normale_carrosserie;

void vertex() {
	carrosserie = (repere_carrosserie * vec4(VERTEX, 1.0)).xyz;
	normale_carrosserie = normalize(mat3(repere_carrosserie) * NORMAL);
}

float bande(float coord, float centre, float largeur, float aa) {
	return 1.0 - smoothstep(largeur - aa, largeur + aa, abs(coord - centre));
}

void fragment() {
	vec3 p = carrosserie;
	float aa = max(fwidth(p.x) * 0.75, 0.001);
	// Brossage horizontal fin, filtré à distance pour éviter le scintillement.
	float grain = sin(p.z * 1850.0 + sin(p.x * 47.0) * 2.0);
	float filtre_grain = 1.0 - smoothstep(0.002, 0.008, fwidth(p.z));
	float satin = sin(p.z * 69.0 + sin(p.x * 11.0)) * 0.5 + 0.5;
	vec3 couleur = metal.rgb * (0.91 + 0.09 * satin + 0.035 * grain * filtre_grain);
	float marquage;
	float liseret;
	float usure = 0.0;
	if (bronze) {
		// Fonderie : large bande centrale, filets oxydés et martelage irrégulier.
		marquage = bande(p.x, 0.0, 0.112, aa);
		liseret = bande(abs(p.x), 0.145, 0.016, aa);
		float tache = sin(p.x * 49.0 + sin(p.z * 21.0) * 2.5)
			* sin(p.z * 37.0 + p.y * 19.0);
		usure = smoothstep(0.36, 0.79, tache);
		float bord = smoothstep(0.30, 0.44, abs(p.x));
		couleur = mix(couleur, filet.rgb * 0.65, usure * (0.17 + bord * 0.55));
		// Sillons diagonaux larges sur les flancs, visibles en poursuite.
		float chevron = step(0.52, fract(p.z * 5.2 + abs(p.x) * 3.0));
		marquage = max(marquage, bord * chevron * 0.70);
	} else {
		// Cryo-rallye : deux bandes marine, séparées par une nervure argent.
		marquage = bande(abs(p.x), 0.095, 0.055, aa);
		liseret = bande(abs(p.x), 0.172, 0.008, aa) * smoothstep(0.2, 0.65, abs(normale_carrosserie.y));
		// Épaulements à chevrons glacés, motif différent de la fonderie.
		float epaule = smoothstep(0.29, 0.40, abs(p.x));
		float chevron = bande(fract(p.z * 3.8 - abs(p.x) * 2.0), 0.5, 0.10, aa * 4.0);
		couleur = mix(couleur, ombre.rgb, epaule * 0.52);
		liseret = max(liseret, epaule * chevron * 0.75);
	}
	couleur = mix(couleur, ombre.rgb, marquage);
	couleur = mix(couleur, filet.rgb, liseret);
	// Cartouche circulaire sur le nez : deux/ trois barrettes de rang, gravées.
	vec2 nez = vec2(p.x, p.z + 0.77);
	float rayon = length(nez);
	float disque = 1.0 - smoothstep(0.106, 0.112, rayon);
	float cerclage = bande(rayon, 0.098, 0.009, aa);
	float rang = bronze
		? max(bande(abs(nez.x), 0.045, 0.010, aa), bande(nez.x, 0.0, 0.010, aa))
		: bande(abs(nez.x), 0.026, 0.012, aa);
	rang *= 1.0 - smoothstep(0.045, 0.053, abs(nez.y));
	couleur = mix(couleur, metal.rgb * 0.95, disque);
	couleur = mix(couleur, ombre.rgb, disque * rang);
	couleur = mix(couleur, filet.rgb, cerclage);
	// Petits rivets sur les longerons : métal clair dans leurs logements sombres.
	vec2 rivet = vec2(abs(p.x) - 0.395, mod(p.z + 0.07, 0.24) - 0.12);
	float logement = 1.0 - smoothstep(0.023, 0.028, length(rivet));
	float tete = 1.0 - smoothstep(0.010, 0.016, length(rivet));
	couleur = mix(couleur, ombre.rgb, logement);
	couleur = mix(couleur, metal.rgb * 1.08, tete);
	if (accent) {
		// Capot et garde-boue : même livrée, métal légèrement plus soutenu.
		// Les surfaces Accent comprennent aussi le dessus du nez du Skart.
		couleur *= 0.82 + satin * 0.08;
	}
	ALBEDO = couleur;
	METALLIC = mix(0.78, 0.45, max(marquage, liseret));
	ROUGHNESS = clamp(0.31 + satin * 0.12 + usure * 0.22, 0.0, 1.0);
	// Petit plancher lumineux : lisibilité du métal hors des reflets, sans halo.
	EMISSION = couleur * 0.13;
	ALPHA = opacite_fantome;
}
