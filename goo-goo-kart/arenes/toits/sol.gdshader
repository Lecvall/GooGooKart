shader_type spatial;
// Dalles de toit mouillées : les néons s'y reflètent en flaques rose et cyan.
render_mode specular_disabled;
varying vec3 monde;
void vertex() {
	monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
float hasard(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}
float bruit(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hasard(i), hasard(i + vec2(1, 0)), f.x),
		mix(hasard(i + vec2(0, 1)), hasard(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	vec2 p = monde.xz;
	vec2 dalle = p / vec2(4.0, 3.0);
	dalle.x += 0.5 * mod(floor(dalle.y), 2.0);
	vec2 bord = min(fract(dalle), 1.0 - fract(dalle)) * vec2(4.0, 3.0);
	float flou = fwidth(p.x) + fwidth(p.y);
	float joint = (1.0 - smoothstep(0.05, 0.10 + flou, min(bord.x, bord.y))) / (1.0 + 4.0 * flou);
	vec3 c = COLOR.rgb * (0.90 + 0.20 * hasard(floor(dalle)));
	c *= mix(1.0, 0.62, joint);
	float flaque = smoothstep(0.50, 0.72, bruit(p * 0.16) * 0.65 + bruit(p * 0.55) * 0.35);
	c *= 1.0 - 0.28 * flaque;
	float rasant = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	vec3 reflet = mix(vec3(1.0, 0.18, 0.75), vec3(0.10, 0.80, 1.0), smoothstep(0.35, 0.65, bruit(p * 0.07 + 9.0)));
	ALBEDO = c;
	EMISSION = reflet * rasant * (0.10 + 0.50 * flaque);
	ROUGHNESS = 1.0;
}
