shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D encre : source_color, filter_nearest_mipmap, repeat_disable;
uniform sampler2D visages : source_color, filter_nearest_mipmap, repeat_disable;
uniform bool allege = false;
uniform int particules = 0;
uniform int nombre_karts = 0;
uniform vec3 positions_karts[8];

varying flat int mode;
varying flat float phase;
varying flat float rotation_rouleau;
varying vec3 monde;
varying flat float mouvement;
varying float gris;

float trame(vec2 p) {
	vec2 i = mod(floor(p), 2.0);
	return (2.0 * i.x + 3.0 * i.y - 4.0 * i.x * i.y + 0.5) * 0.25;
}

void vertex() {
	mode = int(round(COLOR.g * 16.0));
	gris = COLOR.r;
	phase = CUSTOM0.x;
	vec3 position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 centre = (MODEL_MATRIX * vec4(CUSTOM1.xyz, 1.0)).xyz;
	float distance_camera = length(centre - CAMERA_POSITION_WORLD);
	rotation_rouleau = 0.0;
	float temps = TIME;
	mouvement = 0.0;
	if (mode == 9 || mode == 11) {
		float hasard = fract(phase * 0.618034);
		bool confetti = mode == 9;
		float portee = confetti ? 68.0 : 79.0;
		float densite = 1.0 - smoothstep(portee - 26.0, portee, distance_camera);
		if (!allege && particules != 2 && densite > 0.0 && (particules == 0 || hasard < 0.5)) {
			float vie = fract(temps * (confetti ? 0.37 : 0.52) + hasard);
			mouvement = densite * smoothstep(0.01, 0.10, vie) * (1.0 - smoothstep(0.77, 1.0, vie));
			if (confetti) {
				float descente = 7.15 * vie;
				VERTEX.y -= descente;
				VERTEX.x += sin(vie * TAU + phase) * 1.8;
				VERTEX.z += 2.7 * vie;
				VERTEX.x += (VERTEX.x - CUSTOM1.x) * (cos(temps * 4.1 + phase) * 0.45);
			} else {
				VERTEX.y += 14.0 * vie * (1.0 - vie) - 0.95 * vie;
				VERTEX.x += CUSTOM0.y * vie * 1.08;
				VERTEX.z += sin(phase) * vie * 0.75;
			}
		}
	}
	if (mode == 1 || mode == 6) {
		float image = mod(floor(temps * CUSTOM0.z + CUSTOM0.w * CUSTOM0.z), 8.0);
		if (mode == 6) {
			bool reagit = false;
			if (distance_camera < 67.0 && !allege) {
				for (int i = 0; i < nombre_karts; i++) {
					vec3 ecart = positions_karts[i] - centre;
					reagit = reagit || dot(ecart, ecart) < 30.0 * 30.0;
				}
			}
			image = reagit ? image : 0.0;
		} else if (distance_camera > (allege ? 85.0 : 160.0)) {
			image = 1.0;
		}
		UV += CUSTOM0.xy * vec2(mod(image, 4.0), floor(image * 0.25));
	}
	if (mode == 10) {
		float etape = mod(temps, 4.0);
		float image = mod(floor(etape * 2.8), 4.0);
		if (etape >= 1.92) {
			bool lot = mod(floor(temps * 0.25), 3.0) == 1.0;
			image = (lot ? 6.0 : 4.0) + step(2.7, etape);
		}
		UV += CUSTOM0.xy * vec2(mod(image, 4.0), floor(image * 0.25));
	}
	if (mode == 2) {
		// Les trois rouleaux s'arrêtent de gauche à droite. En cas de gros lot,
		// on lit le même visage trois fois avant de repartir.
		float tour = floor(temps * 0.25);
		float etape = mod(temps, 4.0);
		float tirage = mod(tour * 3.0 + 1.0, 8.0);
		bool lot = mod(tour, 3.0) == 1.0;
		float defilement = temps * 8.0 + phase * 3.0;
		bool tourne = etape < 1.42 + phase * 0.24;
		float face = tourne ? mod(floor(defilement), 8.0) : mod(tirage + (lot ? 0.0 : phase * 3.0), 8.0);
		rotation_rouleau = tourne && !allege ? fract(defilement) : 0.0;
		phase = face;
	}
	monde = position;
}

void fragment() {
	vec3 pixel;
	if (mode == 3) {
		float rayon = length(UV2 - 0.5);
		if (rayon > 0.48) { discard; }
		float appel = allege ? 0.55 : smoothstep(-0.8, 0.85, cos(TIME * 2.65 - phase * 0.47));
		pixel = mix(vec3(0.55, 0.26, 0.05), vec3(1.0, 0.83, 0.31), 0.42 + appel * 0.58);
		pixel *= mix(1.18, 0.64, smoothstep(0.18, 0.49, rayon));
	} else if (mode == 4) {
		float derive = allege ? 0.0 : TIME * 0.55;
		vec2 p = monde.xz * vec2(0.16, 0.52);
		float onde = sin(p.x + sin(p.y * 0.5) - derive);
		float trait = smoothstep(0.86, 0.99, abs(onde)) * smoothstep(0.5, 0.85, sin(p.y + p.x * 0.33 + derive));
		float vert = smoothstep(0.30, 0.81, sin(p.x * 0.43 + p.y * 0.17));
		pixel = mix(vec3(0.035, 0.043, 0.039), mix(vec3(0.36), vec3(0.16, 0.47, 0.29), vert), trait * 0.72);
	} else if (mode == 5) {
		if (allege || particules >= 2) { discard; }
		// Trame découpée, comme un faisceau dessiné sur un transparent.
		float axe = 1.0 - abs(UV2.x - 0.5 + UV2.y * 0.40 * sin(TIME * 0.78 + phase));
		float densite = smoothstep(0.55, 0.98, axe) * (1.0 - 0.68 * UV2.y);
		if (densite * 0.96 < trame(FRAGCOORD.xy)) { discard; }
		pixel = mix(vec3(0.47, 0.40, 0.37), vec3(0.94, 0.73, 0.56), densite);
	} else if (mode == 9 || mode == 11) {
		if (mouvement < trame(FRAGCOORD.xy)) { discard; }
		bool confetti = mode == 9;
		float rayon = length((UV2 - 0.5) * vec2(1.2, 0.93));
		if (!confetti && rayon > 0.44) { discard; }
		float papier = fract(phase * 0.37);
		vec3 cuivre = mix(vec3(0.96, 0.69, 0.20), vec3(1.0, 0.94, 0.74), step(0.66, papier));
		pixel = confetti ? cuivre : mix(vec3(0.16, 0.45, 0.23), vec3(0.69, 0.92, 0.61), (1.0 - smoothstep(0.1, 0.43, rayon)));
	} else if (mode == 12) {
		// Disque de studio derrière les silhouettes, en trois valeurs d'encre.
		vec2 p = (UV2 - 0.5) * 2.0;
		float r = length(p);
		if (r > 0.99) { discard; }
		float filet = 1.0 - smoothstep(0.025, 0.046, abs(r - 0.91));
		float voile = 1.0 - smoothstep(0.48, 0.88, r);
		float noir = (0.25 + 0.48 * voile) * gris;
		pixel = vec3(mix(noir, 0.89 * gris, filet));
	} else if (mode == 13) {
		float reflet = 0.23 * sin(UV2.y * PI) + 0.16 * sin((UV2.x + UV2.y) * 25.0);
		pixel = vec3(0.89, 0.59, 0.23) * (0.69 + reflet) * gris;
	} else {
		vec4 papier;
		if (mode == 2) {
			vec2 dimensions = vec2(textureSize(visages, 0));
			float avance = min(UV2.y, 0.9999) + rotation_rouleau;
			float face = mod(phase + floor(avance), 8.0);
			vec2 fenetre = vec2(UV.x + face * 96.0 / dimensions.x,
				(4.5 + clamp(avance - floor(avance), 0.0, 1.0) * 58.0) / dimensions.y);
			papier = texture(visages, fenetre);
			vec3 visage = papier.rgb * (0.78 + 0.22 * sin(UV2.y * PI));
			papier = vec4(mix(vec3(0.24), visage, papier.a), 1.0);
		} else {
			papier = texture(encre, UV);
		}
		if (papier.a < 0.47) { discard; }
		pixel = papier.rgb * gris;
		if (mode == 7) {
			float neon = allege ? 0.83 : 0.84 + 0.16 * sin(TIME * 2.15);
			pixel = mix(pixel * 0.54, vec3(1.0, 0.22, 0.16) * neon, smoothstep(0.23, 0.76, papier.r));
		}
		if (mode == 8) {
			float distance_camera = length(VERTEX);
			float fondu = smoothstep(159.0, 266.0, distance_camera);
			float seuil = trame(FRAGCOORD.xy) + 0.25 * (trame(FRAGCOORD.xy * 0.5) - 0.5);
			if (fondu > seuil) { discard; }
			pixel = mix(pixel, vec3(0.64), fondu * 0.58);
		}
		if (!allege && mode != 2 && length(VERTEX) < 110.0) {
			vec2 point = floor(FRAGCOORD.xy * 0.5) + floor(TIME * 5.0);
			float grain = fract(dot(point, vec2(0.06711, 0.09050)) * 52.9829);
			float rayure = step(0.987, fract(floor(UV2.x * 149.0) * 0.617 + floor(TIME * 1.25) * 0.238));
			pixel *= 0.97 + 0.062 * grain - 0.075 * rayure * smoothstep(0.08, 0.46, UV2.y);
		}
	}
	ALBEDO = pixel;
}
