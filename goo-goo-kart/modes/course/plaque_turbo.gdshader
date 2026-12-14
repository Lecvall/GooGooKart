shader_type spatial;
render_mode unshaded;

uniform vec3 fond : source_color = vec3(0.32156864, 0.5372549, 0.8666667); // #5289DD
varying vec2 position_locale;

void vertex() {
	position_locale = VERTEX.xz;
}

void fragment() {
	// Sur le carré de 4 m, les pointes et le défilement suivent l'avant local (-Z).
	vec2 p = position_locale;
	float phase = (p.y - abs(p.x) * 0.8) * 0.75 + TIME * 1.5;
	float filtre = max(0.001, 0.5 * fwidth(phase));
	float chevron = 1.0 - smoothstep(0.19 - filtre, 0.19 + filtre, abs(fract(phase) - 0.5));
	float marge = 1.0 - smoothstep(1.65, 1.8, max(abs(p.x), abs(p.y)));
	ALBEDO = mix(fond, vec3(1.0), chevron * marge);
}
