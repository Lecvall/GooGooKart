shader_type sky;

float hasard(vec2 p) {
    return fract(sin(dot(mod(p, 421.0), vec2(127.1, 311.7))) * 43758.5453);
}
float bruit(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hasard(i), hasard(i + vec2(1,0)), f.x),
               mix(hasard(i + vec2(0,1)), hasard(i + vec2(1)), f.x), f.y);
}
void sky() {
    vec3 d = EYEDIR;
    vec3 fond = mix(vec3(.30,.16,.53), vec3(.035,.043,.19), smoothstep(-.12,.52,d.y));
    vec2 v = SKY_COORDS * vec2(640.,320.);
    float etoile = smoothstep(.16,.015,length(fract(v)-.5)) * step(.972, hasard(floor(v)));
    fond += vec3(.55,.65,.95) * etoile;
    vec2 p = d.xz / max(.06,d.y+.13) * 2.4;
    float nuage = bruit(p)*.64 + bruit(p*2.1)*.25 + bruit(p*4.3)*.11;
    fond = mix(fond,vec3(.47,.23,.62),smoothstep(.59,.76,nuage)*smoothstep(.0,.11,d.y));
    vec3 lune = normalize(vec3(.28,.155,-1.0));
    float r = length(d-lune);
    fond += vec3(.08,.27,.39)*exp(-23.*r);
    float crateres = bruit(d.xy*180.)*.65+bruit(d.xy*85.)*.35;
    fond = mix(fond,mix(vec3(.28,.65,.92),vec3(.72,.93,1.),smoothstep(.34,.62,crateres)),1.-smoothstep(.049,.051,r));
    float faisceau = exp(-abs(d.x + .26 + d.y*.46)*83.) + exp(-abs(d.x + .24 + d.y*.18)*100.);
    fond += vec3(.09,.28,.40)*faisceau*(1.-smoothstep(.0,.48,d.y))*smoothstep(-.05,.05,d.y)*smoothstep(.5,.8,-d.z);
    COLOR = fond;
}
