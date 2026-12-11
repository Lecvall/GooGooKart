// Dessine la coupe nord-sud. Écrit ../coupe.svg.
import fs from 'fs';
const k=9,X=z=>+(70+(z+60)*k).toFixed(1),Y=y=>+(262-y*k).toFixed(1);let o='';const p=s=>o+=s;
p(`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1010 320" role="img" aria-label="Coupe nord-sud : le marteau, articulé derrière l'estrade, s'abat sur le disque central en passant au-dessus des karts." font-family="sans-serif">`);
p(`<rect x="0" y="0" width="1010" height="320" rx="10" fill="#241a24"/>`);
p(`<path d="M${X(-60)} ${Y(0)}H${X(40)}" stroke="#e7d6b8" stroke-width="3"/><rect x="${X(-60)}" y="${Y(0)}" width="${100*k}" height="10" fill="#6b5d52"/>`);
// juge
p(`<path d="M${X(-55)} ${Y(0)}L${X(-53)} ${Y(6)}H${X(-46)}L${X(-44.5)} ${Y(0)}Z" fill="#15121c" stroke="#7d6a86" stroke-width="1.5"/><rect x="${X(-53)}" y="${Y(15)}" width="${7*k}" height="${9*k}" rx="14" fill="#8a6238"/><ellipse cx="${X(-49.5)}" cy="${Y(18)}" rx="${8.6*k}" ry="${4*k}" fill="#3f7a34"/><g fill="#fffaf0">${[0,1,2,3].map(i=>`<rect x="${X(-47.3)}" y="${Y(14.4-i*2)}" width="22" height="14" rx="7"/>`).join('')}</g>`);
// mur nord + estrade
p(`<rect x="${X(-40.2)}" y="${Y(4.2)}" width="${1.2*k}" height="${4.2*k}" fill="#8a4a26"/><rect x="${X(-39)}" y="${Y(3)}" width="${12*k}" height="${3*k}" fill="#8e2c3c" stroke="#f0b0a0" stroke-width="2"/>`);
// marteau levé / bas
const M=(a,op,dash)=>{const x0=X(-42),y0=Y(8.5),L=36*k;return `<g transform="translate(${x0} ${y0}) rotate(${a})" opacity="${op}"><path d="M0 0H${L-18}" stroke="#d09a5c" stroke-width="9" stroke-linecap="round" ${dash?'stroke-dasharray="12 8"':''}/><rect x="${L-31}" y="${4-36}" width="63" height="72" rx="6" fill="${dash?'none':'#7a4325'}" stroke="#f0b94a" stroke-width="3" ${dash?'stroke-dasharray="7 5"':''}/></g>`};
p(M(-24,.75,true));p(M(6.5,1,false));
const R=36*k,pt=a=>[X(-42)+R*Math.cos(a*Math.PI/180),Y(8.5)+R*Math.sin(a*Math.PI/180)];const a1=pt(-13),a2=pt(-6);
p(`<path d="M${a1[0]+6} ${a1[1]}A${R} ${R} 0 0 1 ${a2[0]+4} ${a2[1]}" fill="none" stroke="#ff8a52" stroke-width="4"/><path d="M${a2[0]-6} ${a2[1]-4}L${a2[0]+4} ${a2[1]+14}L${a2[0]+13} ${a2[1]-5}Z" fill="#ff8a52"/>`);
p(`<circle cx="${X(-42)}" cy="${Y(8.5)}" r="7" fill="#f0b94a"/>`);
// disque, barre, bancs, mur sud
p(`<rect x="${X(-12)}" y="${Y(0)-1}" width="${12*k}" height="6" fill="#ff8a52"/><rect x="${X(9)}" y="${Y(1.7)}" width="${3.5*k}" height="${1.7*k}" fill="#7a4325" stroke="#e0a268"/>`);
for(const z of[16,27])p(`<rect x="${X(z-1.1)}" y="${Y(1.6)}" width="${2.2*k}" height="${1.6*k}" fill="#7a4325" stroke="#e0a268"/>`);
p(`<rect x="${X(39)}" y="${Y(4.2)}" width="${1.2*k}" height="${4.2*k}" fill="#8a4a26"/>`);
// karts
const kart=(z,y,c)=>p(`<g transform="translate(${X(z)} ${Y(y)})"><rect x="-9" y="-9" width="18" height="6" rx="2" fill="${c}"/><circle cx="-6" cy="-3" r="3.4" fill="#0d0d12" stroke="#eee"/><circle cx="6" cy="-3" r="3.4" fill="#0d0d12" stroke="#eee"/><circle cx="0" cy="-12" r="4" fill="#ffe0b8"/></g>`);
kart(-33,3,'#f08a24');kart(-18,0,'#2b7de0');kart(21.5,0,'#7b3fd1');
p(`<path d="M${X(-30)} ${Y(4.4)}Q${X(-25.5)} ${Y(5)} ${X(-23)} ${Y(1.2)}" fill="none" stroke="#fff" stroke-width="2.5" stroke-dasharray="5 4"/>`);
const t=(x,y,s,a='middle',c='#f6e6cf')=>p(`<text x="${x}" y="${y}" fill="${c}" font-size="14" text-anchor="${a}">${s}</text>`);
t(X(-49.5),300,'Juge');t(X(-33),300,'Estrade +3 m');t(X(-19),300,'saut');t(X(-6),300,'Disque, 6 m de rayon','middle','#ffc19b');t(X(11),300,'Barre');t(X(21.5),300,'Bancs');t(X(40),300,'Sud','end');
t(X(6),70,'levé : on le voit de partout','start');p('</svg>');
fs.writeFileSync(new URL('../coupe.svg',import.meta.url),o);
