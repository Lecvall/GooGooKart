shader_type canvas_item;

uniform vec2 taille;

void fragment() {
	vec2 p = (UV - vec2(0.5, 0.54)) * vec2(1.0, 0.85);
	float rayon = clamp(length(p) * 1.8, 0.0, 1.0);
	vec3 teinte = mix(vec3(0.93, 0.73, 0.22), vec3(0.0, 0.48, 0.41), smoothstep(0.0, 0.65, rayon));
	teinte = mix(teinte, vec3(0.02, 0.30, 0.27), smoothstep(0.6, 1.0, rayon));
	float angle = atan(p.y, p.x) + 0.1;
	float bande = step(0.5, fract(angle * 20.0 / 6.2831853));
	teinte = mix(teinte, vec3(1.0, 0.96, 0.84), bande * 0.12);
	teinte = mix(teinte, vec3(0.043, 0.216, 0.204), smoothstep(0.70, 1.0, UV.y));
	vec2 q = abs(UV - .5) * taille - taille * .5 + 21.;
	float bord = length(max(q, vec2(0.0))) - 21.;
	COLOR = vec4(teinte, (1. - smoothstep(-1., 0., bord)) * (1. - smoothstep(.7, 1., UV.y)));
}
