shader_type spatial;
varying vec3 monde;
void vertex() {
    monde = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
}
float valeur(vec2 p) {
    return fract(sin(dot(mod(p, 421.),vec2(12.9898,78.233)))*4375.8545);
}
void fragment() {
    vec2 p = monde.xz;
    vec2 t = p / vec2(4.5, 3.3);
    t.x += .5*mod(floor(t.y),2.);
    vec2 joint = min(fract(t),1.-fract(t));
    float bords = smoothstep(.001,.012,min(joint.x,joint.y));
    float grain = valeur(floor(p*22.));
    float bruit = .91+.10*valeur(floor(t))+.035*grain;
    vec3 teinte = mix(vec3(.21,.21,.31), vec3(.38,.355,.44)*bruit,bords);
    float haut = step(3.,monde.y);
    float bord = mix(min(abs(abs(p.x)-38.),abs(p.y-36.)),min(abs(abs(abs(p.x)-25.)-17.),abs(abs(p.y+23.)-11.)),haut);
    float rose = exp(-.28*bord) * (.8+.2*sin(p.x*1.1+p.y*.23));
    float cyan = exp(-.11*length(vec2(abs(p.x)-17.,p.y-5.)));
    ALBEDO = teinte + vec3(.39,.018,.24)*rose + vec3(.0,.08,.11)*cyan;
    ROUGHNESS = .51;
}
