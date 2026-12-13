shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;

uniform bool sauce = false;
varying vec3 surface_locale;
varying vec3 normale_monde;

float grain(vec3 p) {
	return fract(sin(dot(mod(p, 127.0), vec3(13.71, 37.19, 51.13))) * 15731.74);
}

float pepite(vec3 p, float rayon) {
	float n = grain(floor(p));
	vec3 centre = vec3(fract(n * 7.1), fract(n * 13.3), fract(n * 17.9)) * 0.42 + 0.29;
	return (1.0 - smoothstep(rayon * 0.55, rayon, length(fract(p) - centre))) * n;
}

void vertex() {
	surface_locale = VERTEX;
	normale_monde = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 p = surface_locale;
	vec3 n = normalize(normale_monde);
	vec3 lumiere = normalize(vec3(-0.45, 0.75, 0.53));
	float eclairement = max(0.0, dot(n, lumiere));
	float rebond = max(0.0, dot(n, vec3(0.8, -0.5, 0.3)));
	vec3 lumiere_vue = normalize((VIEW_MATRIX * vec4(lumiere, 0.0)).xyz);
	float reflet = pow(max(0.0, dot(normalize(NORMAL), normalize(lumiere_vue + VIEW))), 22.0);
	float bord = pow(1.0 - max(0.0, dot(normalize(NORMAL), VIEW)), 3.0);

	vec3 teinte;
	if (sauce) {
		float poivre = max(pepite(p * 5.3, 0.27), pepite(p * 10.1 + 6.7, 0.17) * 0.75);
		vec3 creme = mix(vec3(0.92, 0.68, 0.39), vec3(1.0, 0.91, 0.71), 0.6 + 0.25 * sin(p.x * 6.0 + p.z * 5.0));
		teinte = mix(creme, vec3(0.14, 0.065, 0.036), smoothstep(0.08, 0.72, poivre));
	} else {
		float couche = p.y + sin(p.x * 7.5 + p.z * 4.0) * 0.052 + sin(p.x * 15.0) * 0.02;
		float gras = smoothstep(0.10, 0.16, couche) * (1.0 - smoothstep(0.20, 0.26, couche));
		gras = max(gras, (1.0 - smoothstep(-0.19, -0.06, couche)) * 0.92);
		vec3 chair = mix(vec3(0.91, 0.27, 0.33), vec3(0.99, 0.53, 0.49), 0.5 + 0.5 * sin(p.x * 5.2 + p.z * 2.0));
		teinte = mix(chair, vec3(1.0, 0.76, 0.58), gras);
		float croute = smoothstep(0.30, 0.41, couche);
		float croustillant = pepite(p * 13.0, 0.33);
		vec3 caramel = mix(vec3(1.0, 0.61, 0.18), vec3(0.42, 0.10, 0.028), croustillant);
		teinte = mix(teinte * (1.0 - croustillant * 0.23), caramel, croute);
	}
	ALBEDO = teinte * (0.50 + eclairement * 0.55 + rebond * 0.17);
	ALBEDO += vec3(1.0, 0.87, 0.73) * reflet * 0.32;
	ALBEDO += vec3(0.24, 0.31, 0.52) * bord * 0.21;
}
