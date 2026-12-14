shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 pate_doree : source_color = vec4(1.0, 0.89, 0.62, 1.0);
uniform vec4 pate_claire : source_color = vec4(1.0, 0.96, 0.78, 1.0);
uniform vec4 pate_grillee : source_color = vec4(0.85, 0.67, 0.41, 1.0);
uniform float longueur : hint_range(1.0, 2000.0) = 600.0;

float grain(vec2 cellule) {
	vec3 p = fract(vec3(cellule.xyx) * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void fragment() {
	float bord = min(UV.x, 1.0 - UV.x);
	float liseret = 0.03125;
	float largeur_filtre = fwidth(UV.x);
	float queue_de_pate = (UV.x - liseret) / (1.0 - 2.0 * liseret);
	float sinuosite = sin(TAU * UV.y * 13.0) * 0.018 + sin(TAU * UV.y * 5.0) * 0.028;
	float bandes = queue_de_pate * 6.0 + sinuosite;
	float nervure = abs(fract(bandes) - 0.5) * 2.0;
	float pli = smoothstep(0.84, 0.99, nervure);
	float ruban = grain(vec2(clamp(floor(bandes), 0.0, 5.0), 0.0));
	vec3 pate = mix(pate_doree.rgb, pate_claire.rgb, ruban * 0.45 + (1.0 - nervure) * 0.38);
	pate = mix(pate, pate_grillee.rgb, pli * 0.64);
	float filaments = (sin(TAU * (UV.x * 144.0 + sinuosite)) + sin(TAU * (UV.x * 51.0 - UV.y * 7.0))) * 0.025;
	float ondulations = sin(TAU * (UV.y * 71.0 + UV.x * 0.65)) * 0.015;
	pate *= 1.0 + filaments + ondulations;

	// Les cellules se répètent exactement à la fermeture de la boucle.
	vec2 assaisonnement = UV * vec2(116.0, 2780.0);
	vec2 cellule = floor(assaisonnement);
	cellule.y = mod(cellule.y, 2780.0);
	float alea = grain(cellule);
	vec2 centre = vec2(0.23 + alea * 0.55, 0.29 + grain(cellule + vec2(4.0, 0.0)) * 0.45);
	float point = length(fract(assaisonnement) - centre);
	float poivre = (1.0 - smoothstep(0.06, 0.22, point)) * step(0.79, alea);
	poivre *= 1.0 - smoothstep(0.2, 1.2, fwidth(assaisonnement.y));
	pate = mix(pate, pate_grillee.rgb * 0.40, poivre * 0.82);

	float metre = UV.y * longueur;
	if (COLOR.a > 0.5 && metre >= 0.75 && metre < 2.35 && bord > 0.052) {
		float damier = mod(floor((metre - 0.75) / 0.8) + floor((UV.x - 0.052) * 18.0), 2.0);
		pate = mix(pate_grillee.rgb * 0.33, pate_claire.rgb * 1.28, damier);
	}

	float phase = TAU * (UV.y * 9.0 + step(0.5, UV.x) * 0.45);
	vec3 neon = 0.6 + 0.4 * cos(phase + vec3(0.25, 4.0, 2.0));
	float garniture = 1.0 - smoothstep(liseret - largeur_filtre, liseret + largeur_filtre, bord);
	float filet = 1.0 - smoothstep(0.002, 0.006 + largeur_filtre, abs(bord - 0.012));
	float halo = exp(-abs(bord - 0.012) * 104.0);
	float ponctuation = smoothstep(0.84, 0.96, cos(TAU * UV.y * 184.0));
	vec3 teinte = mix(COLOR.rgb * 0.42 + 0.37, vec3(1.0), COLOR.a);
	ALBEDO = mix(pate * teinte, neon * mix(0.34, 0.74, halo), garniture);
	// Complément à l’ambiante diffuse. Garder les nervures visibles sur la face roulable.
	float lumiere_pate = 0.22 * COLOR.a;
	EMISSION = pate * teinte * (1.0 - garniture) * lumiere_pate + neon * (halo * 0.62 + filet * (1.15 + 0.38 * ponctuation));
	ROUGHNESS = mix(0.64, 0.31, garniture);
}
