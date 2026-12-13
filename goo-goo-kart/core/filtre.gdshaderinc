// Filtres drôles (options > Graphismes > Filtre). L’ordre des modes suit Commandes.FILTRES.
// position : point dans l’image de 0 à 1 ; pixel : taille d’un pixel de la source.

float luminance(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

float bruit(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

// Dégradé en quatre couleurs, l de 0 à 1.
vec3 palette(float l, vec3 a, vec3 b, vec3 c, vec3 d) {
	if (l < 0.333) {
		return mix(a, b, l * 3.0);
	} else if (l < 0.667) {
		return mix(b, c, (l - 0.333) * 3.0);
	}
	return mix(c, d, (l - 0.667) * 3.0);
}

vec3 filtrer(sampler2D source, vec2 position, vec2 pixel, int mode, float temps) {
	vec2 uv = position;
	if (mode == 5 || mode == 8) {
		// Gros pixels ; un peu moins gros pour le rétro vert.
		vec2 taille = pixel * (mode == 5 ? 8.0 : 4.0);
		uv = (floor(uv / taille) + 0.5) * taille;
	} else if (mode == 6) {
		// Mal de mer : l’image tangue doucement.
		uv += vec2(sin(uv.y * 14.0 + temps * 2.3), cos(uv.x * 11.0 + temps * 1.9)) * 0.012;
		uv = clamp(uv, vec2(0.0), vec2(1.0));
	}
	vec3 c = texture(source, uv).rgb;
	float l = luminance(c);
	if (mode == 1) {
		c = vec3(1.0) - c;
	} else if (mode == 2) {
		c = vec3(l);
	} else if (mode == 3) {
		// Vieux film : sépia, grain, coins sombres et lumière qui vacille.
		c = vec3(l) * vec3(1.07, 0.86, 0.62) + vec3(0.05, 0.03, 0.0);
		c += (bruit(position * 700.0 + fract(temps) * 37.0) - 0.5) * 0.12;
		vec2 centre = position - 0.5;
		c *= 1.0 - dot(centre, centre) * 1.4;
		c *= 0.93 + 0.07 * sin(temps * 23.0);
	} else if (mode == 4) {
		// Arc-en-ciel : les teintes tournent sans cesse, en vague sur l’image.
		float angle = temps * 1.5 + (position.x + position.y) * 2.0;
		vec3 axe = vec3(0.57735);
		c = c * cos(angle) + cross(axe, c) * sin(angle) + axe * dot(axe, c) * (1.0 - cos(angle));
	} else if (mode == 7) {
		c = palette(l, vec3(0.0, 0.0, 0.25), vec3(0.55, 0.0, 0.75), vec3(1.0, 0.25, 0.0), vec3(1.0, 1.0, 0.45));
	} else if (mode == 8) {
		float marche = floor(l * 3.99) / 3.0;
		c = palette(marche, vec3(0.06, 0.22, 0.06), vec3(0.19, 0.38, 0.19), vec3(0.55, 0.67, 0.06), vec3(0.61, 0.74, 0.06));
	}
	return clamp(c, 0.0, 1.0);
}
