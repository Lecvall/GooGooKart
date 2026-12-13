shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

uniform vec4 teinte : source_color = vec4(0.65, 0.93, 0.27, 1.0);
varying vec3 position_gel;
varying vec3 vue_gel;

void vertex() {
	float t = TIME * 2.4;
	position_gel = VERTEX;
	// Compression et cisaillement comme sur la gelée du cube bonus.
	float phase = t * 1.5 + VERTEX.y * 6.0;
	float souffle = sin(t);
	vec3 echelle = vec3(1.0 - 0.025 * souffle, 1.0 + 0.05 * souffle, 1.0 - 0.025 * souffle);
	VERTEX *= echelle;
	VERTEX.x += 0.025 * sin(phase);
	VERTEX.z += 0.016 * cos(phase + 1.3);
	NORMAL.y -= 0.15 * cos(phase) * NORMAL.x - 0.096 * sin(phase + 1.3) * NORMAL.z;
	NORMAL = normalize(NORMAL / echelle);
	vec3 oeil = (INV_VIEW_MATRIX[3].xyz - MODEL_MATRIX[3].xyz) * mat3(MODEL_MATRIX);
	vec3 axes_carres = vec3(dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz),
		dot(MODEL_MATRIX[1].xyz, MODEL_MATRIX[1].xyz), dot(MODEL_MATRIX[2].xyz, MODEL_MATRIX[2].xyz));
	// VIEW est constant en visée orthographique.
	bool orthographique = PROJECTION_MATRIX[3][3] > 0.5;
	vec3 regard = orthographique ? INV_VIEW_MATRIX[2].xyz * mat3(MODEL_MATRIX) : oeil;
	vue_gel = regard / axes_carres - (orthographique ? vec3(0.0) : VERTEX);
}

float bulle(vec3 rayon, vec3 centre, float taille) {
	vec3 ecart = centre - position_gel;
	float profondeur = dot(ecart, rayon);
	float distance_bulle = length(ecart - rayon * profondeur) / taille;
	float disque = 1.0 - smoothstep(0.82, 1.05, distance_bulle);
	return disque * smoothstep(0.38, 0.84, distance_bulle) * step(0.0, profondeur);
}

void fragment() {
	vec3 normale = normalize(NORMAL);
	float incidence = max(dot(normale, normalize(VIEW)), 0.0);
	float bord = pow(1.0 - incidence, 2.25);
	vec3 rayon = -normalize(vue_gel);
	float t = TIME * 1.35;
	float bulles = bulle(rayon, vec3(-0.25, -0.15 + 0.05 * sin(t), 0.22), 0.043);
	bulles += bulle(rayon, vec3(0.27, 0.11 + 0.04 * cos(t), -0.17), 0.047);
	bulles += bulle(rayon, vec3(0.04, 0.27 + 0.035 * sin(t + 2.0), 0.20), 0.034);
	bulles += bulle(rayon, vec3(-0.15, 0.12 + 0.04 * cos(t + 1.0), -0.25), 0.039);
	vec3 reflechi = mat3(INV_VIEW_MATRIX) * reflect(-normalize(VIEW), normale);
	float reflet = smoothstep(0.85, 0.99, dot(reflechi, normalize(vec3(-0.45, 0.70, 0.55))));
	float vague = 0.5 + 0.5 * sin(position_gel.y * 20.0 + sin(position_gel.x * 11.0 + t) - t);
	vec3 couleur = teinte.rgb * mix(1.0, 0.45, bord);
	couleur = mix(couleur, mix(teinte.rgb, vec3(1.0), 0.75), clamp(reflet + bulles * 0.52, 0.0, 1.0));
	ALBEDO = couleur;
	ALPHA = clamp((0.18 + 0.48 * bord + 0.36 * reflet + 0.17 * bulles + 0.06 * vague) * teinte.a, 0.0, 0.88);
}
