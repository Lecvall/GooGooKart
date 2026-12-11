shader_type spatial;
// Écran géant : un mème balayé par des lignes, avec un grésillement à chaque changement.
render_mode unshaded, shadows_disabled, fog_disabled;
uniform sampler2D image : source_color, filter_linear_mipmap;
uniform vec3 teinte = vec3(0.15, 0.9, 1.0);
uniform float gresil = 0.0;
uniform float proportion = 1.0;
const float ECRAN = 1.8;
void fragment() {
	vec2 uv = UV;
	float bande = fract(sin(floor(uv.y * 24.0) + floor(TIME * 20.0) * 7.3) * 437.5);
	uv.x += gresil * (bande - 0.5) * 0.5;
	vec2 cadre = (uv - 0.5) * 1.06;
	cadre.x *= max(ECRAN / proportion, 1.0);
	cadre.y *= max(proportion / ECRAN, 1.0);
	cadre += 0.5;
	float dedans = step(0.0, cadre.x) * step(cadre.x, 1.0) * step(0.0, cadre.y) * step(cadre.y, 1.0);
	float rayons = 0.5 + 0.5 * sin(atan(uv.y - 0.5, (uv.x - 0.5) * ECRAN) * 14.0 + TIME);
	vec3 fond = teinte * (0.35 + 0.30 * smoothstep(0.35, 0.65, rayons));
	vec4 m = texture(image, clamp(cadre, 0.0, 1.0));
	vec3 c = mix(fond, m.rgb, m.a * dedans);
	c *= 0.93 + 0.07 * sin(UV.y * 260.0);
	ALBEDO = mix(c, teinte * bande, gresil * 0.7);
}
