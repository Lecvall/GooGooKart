shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, depth_draw_always;

uniform mat4 repere_carrosserie;
uniform bool accent = false;
uniform float opacite_fantome : hint_range(0.0, 1.0) = 1.0;
uniform vec4 cristal : source_color = vec4(0.321569, 0.937255, 1.0, 1.0);
uniform vec4 profond : source_color = vec4(0.025, 0.24, 0.42, 1.0);

varying vec3 carrosserie;

void vertex() {
	carrosserie = (repere_carrosserie * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 p = carrosserie;
	// Losanges divisés en facettes triangulaires. La hauteur prolonge le motif sur les flancs.
	vec2 surface = vec2(p.x * 3.2, p.z * 2.85 + p.y * 1.7);
	vec2 grille = vec2(surface.y + surface.x, surface.y - surface.x);
	vec2 cellule = floor(grille);
	vec2 position_facette = fract(grille);
	float diagonale = 1.0 - position_facette.x - position_facette.y;
	float variation = fract(dot(cellule, vec2(0.381966, 0.618034)));
	float ton = mix(0.10, 0.53, variation) + 0.36 * step(0.0, diagonale);

	// Les arêtes restent fines à l'écran puis se fondent quand les facettes deviennent petites.
	vec2 bords = min(position_facette, 1.0 - position_facette);
	float bord = min(min(bords.x, bords.y), abs(diagonale) * 0.7071);
	float pixel = max(max(fwidth(grille.x), fwidth(grille.y)), 0.001);
	float detail = 1.0 - smoothstep(0.16, 0.55, pixel);
	float arete = (1.0 - smoothstep(0.012, 0.044 + pixel * 0.4, bord)) * detail;
	vec3 couleur = mix(profond.rgb, cristal.rgb, mix(0.53, ton, detail));
	couleur = mix(couleur, cristal.rgb, arete * 0.52);
	if (accent) {
		couleur = mix(profond.rgb, couleur, 0.76);
	}

	// Écusson taillé dans la peinture du nez.
	vec2 ecu = vec2(p.x, (p.z + 0.77) * 0.82);
	float contour = abs(ecu.x) + abs(ecu.y);
	float pixel_ecu = max(fwidth(p.x) + fwidth(p.z) * 0.82, 0.001);
	float losange = 1.0 - smoothstep(0.101 - pixel_ecu, 0.101 + pixel_ecu, contour);
	float coeur = 1.0 - smoothstep(0.078 - pixel_ecu, 0.078 + pixel_ecu, contour);
	vec3 taille = mix(profond.rgb, cristal.rgb, 0.17 + step(0.0, ecu.x) * 0.32 + step(ecu.y, 0.0) * 0.30);
	couleur = mix(couleur, mix(cristal.rgb, taille, coeur), losange);

	ALBEDO = couleur;
	METALLIC = 0.38;
	ROUGHNESS = mix(0.41, 0.26, ton);
	EMISSION = couleur * 0.24;
	ALPHA = opacite_fantome;
}
