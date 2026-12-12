shader_type spatial;
render_mode unshaded, shadows_disabled;

float segment(vec2 p, vec2 a, vec2 b) {
	vec2 axe = b - a;
	return length(p - a - axe * clamp(dot(p - a, axe) / dot(axe, axe), 0.0, 1.0));
}

void vertex() {
	float t = TIME + MODEL_MATRIX[3].x * 0.41;
	float angle = t * 1.35 + sin(t * 2.0) * 0.12;
	float roulis = 0.13 * sin(t * 2.4);
	VERTEX.xy = mat2(vec2(cos(roulis), sin(roulis)), vec2(-sin(roulis), cos(roulis))) * VERTEX.xy;
	VERTEX.xz = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle))) * VERTEX.xz;
	VERTEX.y += 0.13 * sin(t * 2.4);
}

void fragment() {
	vec2 p = fract(UV * vec2(3.0, 2.0)) - 0.5;
	float teinte = p.x * 0.43 + p.y * 0.57 - TIME * 0.22;
	vec3 iris = 0.51 + 0.44 * cos(6.283 * (teinte + vec3(0.0, 0.67, 0.33)));
	float bord = max(abs(p.x), abs(p.y));
	vec3 couleur = mix(iris, vec3(0.15, 0.09, 0.29), smoothstep(0.431, 0.447, bord));
	couleur = mix(couleur, mix(iris,vec3(1.0),0.65), smoothstep(0.453,0.473,bord));

	// Crosse, tige et point du pictogramme, tracés sur chaque face.
	vec2 q = p - vec2(0.0,-0.13);
	float signe = abs(length(q) - 0.133);
	if (q.y > 0.0 && q.y > q.x * 1.23) {
		signe = min(length(q - vec2(-0.133,0.0)), length(q - vec2(0.084,0.103)));
	}
	signe = min(signe, segment(p, vec2(0.084,-0.027), vec2(0.0,0.051)));
	signe = min(signe, segment(p, vec2(0.0,0.051), vec2(0.0,0.091)));
	signe = min(signe, length(p - vec2(0.0,0.226)));
	float aa = max(fwidth(signe),0.002);
	couleur = mix(vec3(0.16,0.08,0.27),couleur,smoothstep(0.071-aa,0.071+aa,signe));
	couleur = mix(vec3(1.0,0.98,0.84),couleur,smoothstep(0.046-aa,0.046+aa,signe));

	vec2 d = abs(p - vec2(0.29,-0.27));
	float etoile = sqrt(d.x) + sqrt(d.y);
	float scintille = (0.50 + 0.14 * sin(TIME * 4.8)) - etoile;
	ALBEDO = mix(couleur * (0.93 + 0.07 * sin(TIME * 3.2)), vec3(1.0), smoothstep(-0.02,0.02,scintille));
}
