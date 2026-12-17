shader_type canvas_item;
render_mode unshaded;

uniform vec2 taille;
uniform float phase;
uniform float intensite;
uniform bool qualite_basse;

varying flat float opacite;
varying flat float teinte;

void vertex() {
	vec2 centre = taille * vec2(0.5, 0.48);
	vec2 rayon = COLOR.rg * taille - centre;
	vec2 direction = normalize(rayon);
	vec2 normale = vec2(-direction.y, direction.x);
	float graine = COLOR.b;
	float pas = fract(phase + graine);
	float echelle = min(taille.x, taille.y);
	float longueur = echelle * mix(0.1, 0.36, fract(graine * 4.77));
	longueur *= mix(0.52, 1.0, intensite);
	float largeur = echelle * mix(0.011, 0.035, fract(graine * 7.61));
	largeur *= mix(0.55, 1.0, intensite);
	float depart = mix(0.76, 0.56, intensite);
	vec2 pointe = centre + rayon * mix(depart, 1.01, pas);
	VERTEX = pointe + direction * UV.x * longueur + normale * (UV.y - 0.5) * largeur;
	if (qualite_basse && COLOR.a < 0.5) {
		VERTEX = pointe;
	}
	float apparition = smoothstep(0.0, 0.24, pas) * (1.0 - smoothstep(0.73, 1.0, pas));
	opacite = apparition * smoothstep(0.0, 0.85, intensite) * mix(0.87, 1.0, graine);
	teinte = fract(graine * 11.17);
}

void fragment() {
	float profil = min(mix(0.04, 1.35, UV.x), (1.0 - UV.x) * 3.8);
	float distance_bord = profil - abs(UV.y * 2.0 - 1.0);
	float aa = max(fwidth(distance_bord), 0.005);
	float contour = smoothstep(-aa * 0.5, aa * 0.5, distance_bord);
	float remplissage = smoothstep(0.16 - aa * 0.5, 0.16 + aa * 0.5, distance_bord);
	vec3 papier = mix(vec3(1.0, 0.97, 0.88), vec3(1.0, 0.85, 0.44), step(0.65, teinte));
	COLOR = vec4(mix(vec3(0.17, 0.08, 0.18), papier, remplissage), contour * opacite);
}
