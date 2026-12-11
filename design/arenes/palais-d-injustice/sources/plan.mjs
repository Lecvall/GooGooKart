// Dessine le plan coté à partir de donnees.mjs. Écrit plan.html dans le dossier donné en argument.
import * as D from './donnees.mjs';import fs from 'fs';
const k=8.9,X=x=>+(500+x*k).toFixed(1),Y=z=>+(505+z*k).toFixed(1);
let o='';const p=s=>o+=s+'\n';
const re=(x0,x1,z0,z1,f,s,w=3,r=4)=>p(`<rect x="${X(x0)}" y="${Y(z0)}" width="${(x1-x0)*k}" height="${(z1-z0)*k}" rx="${r}" fill="${f}" stroke="${s}" stroke-width="${w}"/>`);
const bloc=(x,z,w,d)=>{p(`<rect x="${X(x-w/2)+6}" y="${Y(z-d/2)+8}" width="${w*k}" height="${d*k}" rx="4" fill="#081726"/>`);re(x-w/2,x+w/2,z-d/2,z+d/2,'#7a4325','#e0a268',2.5)};
const t=(x,z,s,sz=14,c='#f6e6cf',a='middle',tr='')=>p(`<text x="${X(x)}" y="${Y(z)}" font-size="${sz}" fill="${c}" text-anchor="${a}" ${tr}>${s}</text>`);
const chev=(x,z,rot)=>p(`<g transform="translate(${X(x)} ${Y(z)}) rotate(${rot})" fill="none" stroke="#fff" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"><path d="M-14 10 0 -4 14 10M-14 24 0 10 14 24"/></g>`);
p(`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1000 1000" width="1000" height="1000" font-family="DejaVu Sans,Ubuntu,sans-serif" font-weight="700"><rect width="1000" height="1000" fill="#081726"/><rect x="37" y="37" width="927" height="927" rx="24" fill="#241a24" stroke="#7d97ac" stroke-width="2"/>`);
for(let i=80;i<940;i+=40)p(`<path d="M${i} 64V937M64 ${i}H937" stroke="#33262f" stroke-width="1"/>`);
p(`<polygon points="${D.contour.map(a=>X(a[0])+','+Y(a[1])).join(' ')}" fill="#6b5d52" stroke="#e7c36b" stroke-width="6"/>`);
// tapis
re(-4,4,13,39,'#9c2433','none',0,0);
// estrade + rampes
const E=D.estrade;re(E.x0,E.x1,E.z0,E.z1,'#8e2c3c','#f0b0a0',3);
p(`<path d="M${X(-8)} ${Y(E.z1)}H${X(8)}" stroke="#241a24" stroke-width="5"/><path d="M${X(-8)} ${Y(E.z1)}H${X(8)}" stroke="#fff" stroke-width="3" stroke-dasharray="9 7"/>`);
for(const r of D.rampesNord){re(r.x0,r.x1,r.z0,r.z1,'#445273','#fff',3);chev((r.x0+r.x1)/2+(r.x0<0?1:-1),(r.z0+r.z1)/2,r.x0<0?90:-90)}
// jurés
const J=D.jures;re(J.x0,J.x1,J.z0,J.z1,'#2c6b56','#9fe0c0',3);p(`<path d="M${X(J.x0)} ${Y(-1)}V${Y(7)}" stroke="#241a24" stroke-width="5"/><path d="M${X(J.x0)} ${Y(-1)}V${Y(7)}" stroke="#fff" stroke-width="3" stroke-dasharray="9 7"/>`);
J.rampes.forEach((r,i)=>{re(J.x0,J.x1,r[0],r[1],'#445273','#fff',3);chev(43,(r[0]+r[1])/2,i?0:180)});
// cage
const G=D.cage;re(G.x0,G.x1,G.z0,G.z1,'#4b4654','none',0,0);for(const[a,b]of[[G.z0,-2],[6,G.z1]]){p(`<path d="M${X(G.x1)} ${Y(a)}V${Y(b)}" stroke="#0d1420" stroke-width="9"/><path d="M${X(G.x1)} ${Y(a)}V${Y(b)}" stroke="#e7c36b" stroke-width="5" stroke-dasharray="3 5"/>`)}
// disque
const d=D.disque;p(`<defs><pattern id="h" width="12" height="12" patternUnits="userSpaceOnUse" patternTransform="rotate(45)"><rect width="12" height="12" fill="#a93a2a"/><path d="M0 0V12" stroke="#ff8a52" stroke-width="4"/></pattern></defs><circle cx="${X(0)}" cy="${Y(d.z)}" r="${d.r*k}" fill="url(#h)" stroke="#ff8a52" stroke-width="4"/>`);
// manche (en l'air)
p(`<path d="M${X(D.pivot.x)} ${Y(D.pivot.z+2)}L${X(1)} ${Y(d.z-1)}" stroke="#f3d08a" stroke-width="5" stroke-dasharray="14 9" opacity=".85"/>`);
// couverts
for(const[x,z,w,h]of[...D.bancs,...D.tables,...D.livres])bloc(x,z,w,h);
p(`<path d="M${X(-3.5)} ${Y(9)}A${3.5*k} ${3.5*k} 0 0 0 ${X(3.5)} ${Y(9)}" fill="none" stroke="#e0a268" stroke-width="13"/><path d="M${X(-3.5)} ${Y(9)}A${3.5*k} ${3.5*k} 0 0 0 ${X(3.5)} ${Y(9)}" fill="none" stroke="#7a4325" stroke-width="8"/>`);
// zones
t(-12,-28.6,'ESTRADE +3 m',15);t(43,11.6,'JURY +2 m',12);t(-42,-7.2,'CAGE',15);t(-12.4,-11,'MARTEAU',15,'#ffc19b');t(-16,30.6,'bancs du public',13);t(21,30.6,'bancs du public',13);t(-28,-21,'livres',13);t(28,-21,'livres',13);t(-19.5,3.2,'défense',13);t(19.5,3.2,'accusation',13);t(0,15,'barre',13);
// repères
D.arbres.forEach(a=>p(`<g transform="translate(${X(a[0])} ${Y(a[1])})"><path d="M0-18 17-6 11 10H5V18H-5V10H-11L-17-6Z" fill="#b2f48b" stroke="#081726" stroke-width="2.5" stroke-linejoin="round"/></g>`));
D.cubes.forEach(c=>p(`<g transform="translate(${X(c[0])} ${Y(c[2])})" stroke="#081726" stroke-width="2.5" stroke-linejoin="round"><path d="M0-17 15-8.5V8.5L0 17-15 8.5V-8.5Z" fill="#6ce9ff"/><path d="M-15-8.5 0 0 15-8.5M0 0V17" fill="none"/></g>`));
D.departs.forEach((c,i)=>p(`<g transform="translate(${X(c[0])} ${Y(c[2])})"><circle r="16" fill="#ffb65f" stroke="#081726" stroke-width="3"/><text y="6" font-size="16" fill="#081726" text-anchor="middle">${i+1}</text></g>`));
// juge + jurés hors piste
p(`<g transform="translate(500 118)"><ellipse cx="0" cy="0" rx="62" ry="30" fill="#3f7a34" stroke="#b2f48b" stroke-width="2"/><text y="5" font-size="14" fill="#f2ffe6" text-anchor="middle">JUGE</text></g>`);
for(let i=0;i<6;i++)p(`<circle cx="946" cy="${Y(-6+i*3.6)}" r="9" fill="#d9775a" stroke="#081726" stroke-width="2"/>`);
// échelle, N, titre
t(0,0,'');p(`<text x="64" y="92" font-size="20" fill="#f6e6cf">Palais d’injustice</text><text x="64" y="114" font-size="13" fill="#b8a99c">96 × 78 m</text><path d="M64 918v8h${20*k}v-8" fill="none" stroke="#f6e6cf" stroke-width="3"/><text x="${64+10*k}" y="912" font-size="13" fill="#f6e6cf" text-anchor="middle">20 m</text><path d="M920 72 936 110 920 101 904 110Z" fill="#fff"/><text x="920" y="130" font-size="17" fill="#fff" text-anchor="middle">N</text></svg>`);
fs.writeFileSync(process.argv[2]+'/plan.html','<!doctype html><link rel=icon href=data:,><meta charset=utf-8><style>body{margin:0}svg{display:block}</style>'+o);
