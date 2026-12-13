shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;

uniform vec4 couleur_claire : source_color = vec4(1.0, 0.63, 0.27, 1.0);
uniform vec4 couleur_sombre : source_color = vec4(0.79, 0.20, 0.32, 1.0);
uniform float bandes = 1.0;
varying vec3 surface_locale;
varying vec3 normale_monde;

void vertex() {
	surface_locale = normalize(VERTEX);
	normale_monde = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 p = normalize(surface_locale);
	float latitude = p.y + sin(p.x * 7.0 + p.z * 4.0) * 0.09 + sin(p.z * 11.0 - p.x * 3.0) * 0.027;
	float rubans = sin(latitude * (12.0 + bandes * 8.0) + sin(latitude * 29.0) * 0.48);
	float vortex = sin(dot(p, vec3(17.0, 31.0, -22.0)) + sin(p.z * 22.0) * 1.7);
	float motif = smoothstep(-0.77, 0.93, rubans * 0.65 + vortex * 0.29);
	vec3 teinte = mix(couleur_sombre.rgb, couleur_claire.rgb, motif);
	float jour = smoothstep(-0.35, 0.70, dot(normalize(normale_monde), normalize(vec3(-0.5, 0.7, 0.45))));
	float limbe = pow(1.0 - max(0.0, dot(normalize(NORMAL), VIEW)), 3.5);
	ALBEDO = teinte * (0.28 + 0.78 * jour) + couleur_claire.rgb * limbe * (0.19 + 0.32 * jour);
}
