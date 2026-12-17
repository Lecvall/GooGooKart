shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D encre : source_color, filter_nearest_mipmap, repeat_disable;

void fragment() {
	vec4 pixel = texture(encre, UV);
	if (pixel.a < 0.47) {
		discard;
	}
	ALBEDO = pixel.rgb * COLOR.rgb;
}
