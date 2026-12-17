shader_type canvas_item;
render_mode unshaded;
uniform sampler2D motif : source_color, repeat_enable, filter_linear_mipmap;
void fragment() {
	vec4 base = texture(TEXTURE, UV);
	mat3 projection = mat3(vec3(1.80720844, -.311354112, .000714249298), vec3(.826530189, .848421704, -.0000261928962), vec3(-1129.91467, -71.8017645, .503029475));
	vec3 plan = inverse(projection) * vec3(UV * vec2(1920., 1080.), 1.);
	vec2 point = plan.xy / plan.z;
	vec4 marque = texture(motif, point / vec2(566.666667, 293.428571) + vec2(-TIME / 60., 0.));
	COLOR = vec4(base.rgb + marque.rgb * marque.a * .119, base.a);
}
