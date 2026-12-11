shader_type spatial;
// Lueurs additives posées sur les dalles, vitres des garde-corps et faisceaux.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
void fragment() {
	ALBEDO = COLOR.rgb * COLOR.a;
}
