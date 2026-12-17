shader_type spatial;
render_mode unshaded;
varying vec2 position_disque;

void vertex() {
	position_disque = VERTEX.xz;
}

void fragment() {
	vec2 p = position_disque;
	float r = length(p);
	// Les quatre pneus du châssis commun prennent appui sur le disque.
	vec2 q = vec2(abs(p.x), p.y);
	float d = min(length((q - vec2(.50, -.51)) * vec2(4., 6.)),
			length((q - vec2(.46, .45)) * vec2(3.6, 5.)));
	float ombre = (1. - .62 * exp(-pow(length(p * vec2(1.45, 1.16)), 4.))) * (1. - .94 * exp(-d * d));
	float angle = atan(p.y, p.x + 0.00001);
	float traits = step(.994, r) * step(r, 1.066) * smoothstep(.3, .6, sin(angle * 84.)) * .14;
	traits += .18 * step(abs(r - 1.09), .005) + .08 * step(abs(r - .97), .005);
	vec3 teinte = (vec3(.096, .144, .151) + vec3(traits)) * ombre;
	ALBEDO = OUTPUT_IS_SRGB ? teinte : pow(teinte, vec3(2.2));
}
