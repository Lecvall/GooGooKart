shader_type spatial;
// Les avenues, soixante mètres plus bas, et leurs files de phares.
render_mode unshaded, shadows_disabled;
varying vec3 monde;
void vertex() {
	monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
float file(float travers, float long, float sens, float w) {
	float bande = 1.0 - smoothstep(0.5, 0.9 + w, abs(travers));
	float phare = smoothstep(0.80, 0.95, fract(long * 0.045 + sens * TIME * 0.33 + floor(long * 0.002)));
	return bande * mix(0.15, phare, clamp(1.0 - w * 0.05, 0.0, 1.0));
}
void fragment() {
	vec2 p = monde.xz;
	vec2 q = mod(p + 30.0, 60.0) - 30.0;
	float w = fwidth(p.x) + fwidth(p.y);
	vec3 c = vec3(0.25, 0.09, 0.42);
	float avenue = max(1.0 - smoothstep(6.0, 7.0 + w, abs(q.x)), 1.0 - smoothstep(6.0, 7.0 + w, abs(q.y)));
	c = mix(c, vec3(0.42, 0.14, 0.60), avenue);
	c += vec3(1.0, 0.75, 0.45) * (file(q.x - 3.0, p.y, 1.0, w) + file(q.y - 3.0, p.x, 1.0, w));
	c += vec3(1.0, 0.15, 0.45) * (file(q.x + 3.0, p.y, -1.0, w) + file(q.y + 3.0, p.x, -1.0, w));
	ALBEDO = mix(c, vec3(0.50, 0.20, 0.62), smoothstep(90.0, 320.0, length(p)));
}
