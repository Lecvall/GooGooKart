shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

void fragment() {
	vec2 face = fract(UV * vec2(3.0,2.0));
	vec2 dist = min(face, 1.0 - face);
	float bord = 1.0 - smoothstep(0.026, 0.063, min(dist.x, dist.y));
	float reflet = 1.0 - smoothstep(0.018, 0.076, abs(fract(UV.x * 0.64 + UV.y - TIME * 0.25) - 0.52));
	vec3 verre = mix(vec3(0.09,0.71,0.80), vec3(0.49,0.27,0.91), UV.y);
	ALBEDO = mix(verre, vec3(0.78,1.0,0.94), max(bord, reflet * 0.67));
	ALPHA = 0.30 + max(bord * 0.65, reflet * 0.24);
}
