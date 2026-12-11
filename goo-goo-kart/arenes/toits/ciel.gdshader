shader_type sky;
float hasard(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}
float bruit(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hasard(i), hasard(i + vec2(1, 0)), f.x),
		mix(hasard(i + vec2(0, 1)), hasard(i + vec2(1, 1)), f.x), f.y);
}
void sky() {
	vec3 d = EYEDIR;
	float y = d.y;
	vec3 c = mix(vec3(0.17, 0.09, 0.42), vec3(0.035, 0.025, 0.16), smoothstep(0.02, 0.62, y));
	c = mix(c, vec3(0.80, 0.22, 0.66), 0.85 * exp(-max(y, 0.0) * 8.5));
	c = mix(c, vec3(0.50, 0.20, 0.62), smoothstep(0.02, -0.06, y));
	vec2 grille = d.xz / (abs(y) + 0.25) * 34.0;
	vec2 decalage = fract(grille) - 0.5 + 0.5 * (hasard(floor(grille) + 3.0) - 0.5);
	float etoile = step(0.955, hasard(floor(grille))) * (1.0 - smoothstep(0.03, 0.14, length(decalage)));
	c += etoile * smoothstep(0.08, 0.3, y) * vec3(0.85, 0.9, 1.0);
	vec2 n = d.xz / (max(y, 0.0) + 0.16) * vec2(0.9, 1.4);
	n.x += TIME * 0.006;
	float nuage = bruit(n) * 0.55 + bruit(n * 2.1 + 4.0) * 0.3 + bruit(n * 4.3) * 0.15;
	nuage = smoothstep(0.52, 0.60, nuage) * smoothstep(0.03, 0.12, y) * (1.0 - smoothstep(0.4, 0.75, y));
	float ventre = bruit(n * 2.1 + vec2(4.0, 4.25));
	c = mix(c, mix(vec3(0.62, 0.22, 0.74), vec3(0.27, 0.13, 0.52), ventre), 0.8 * nuage);
	vec3 lune = normalize(vec3(0.42, 0.40, -1.0));
	float ecart = distance(d, lune);
	c += vec3(0.25, 0.55, 0.9) * 0.55 * exp(-ecart * 9.0);
	if (ecart < 0.115) {
		vec2 q = vec2(d.x - lune.x, d.y - lune.y);
		float crateres = smoothstep(0.02, 0.024, distance(q, vec2(-0.035, 0.03)))
			* smoothstep(0.013, 0.017, distance(q, vec2(0.04, 0.01)))
			* smoothstep(0.017, 0.021, distance(q, vec2(0.0, -0.05)));
		c = mix(c, mix(vec3(0.55, 0.78, 0.96), vec3(0.80, 0.95, 1.0), crateres), 1.0 - smoothstep(0.112, 0.115, ecart));
	}
	COLOR = c;
}
