shader_type canvas_item;
render_mode unshaded;
void fragment() {
	float bas = smoothstep(.56, 1., UV.y) * .96;
	float gauche = (1. - smoothstep(.06, .78, UV.x)) * .88;
	COLOR = vec4(.008, .155, .145, 1. - (1. - bas) * (1. - gauche));
}
