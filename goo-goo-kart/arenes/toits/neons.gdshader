shader_type spatial;
render_mode unshaded, cull_disabled;

// Le GLB stocke la palette en linéaire. Compatibility écrit directement en sRGB.
void fragment() {
    vec3 couleur = COLOR.rgb;
    if (OUTPUT_IS_SRGB) {
        couleur = 1.055 * pow(couleur, vec3(1.0 / 2.4)) - 0.055;
    }
    ALBEDO = clamp(couleur * 1.24, vec3(0.0), vec3(1.0));
}
