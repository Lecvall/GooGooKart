shader_type canvas_item;
uniform vec2 cadre;
uniform float rayon = 14.0;
uniform vec2 fondu = vec2(0.23, 0.76);
uniform bool voile = false;

void fragment() {
	vec2 ratio = cadre * TEXTURE_PIXEL_SIZE;
	vec2 uv = (UV - 0.5) * ratio / max(ratio.x, ratio.y) + 0.5;
	vec4 pixel = texture(TEXTURE, uv);
	vec2 q = abs(UV - 0.5) * cadre - cadre * 0.5 + rayon;
	float bord = length(max(q, vec2(0.0))) - rayon;
	if (voile) {
		pixel.a *= 1.0 - smoothstep(fondu.x, fondu.y, UV.y);
	}
	COLOR = vec4(pixel.rgb, pixel.a * (1.0 - smoothstep(-1.0, 0.0, bord)));
}
