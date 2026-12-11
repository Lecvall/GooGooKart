// Distances entre les volumes du plan : signale tout passage de moins de 9 m (cible du projet : 8 m).
import * as D from './donnees.mjs';
const b=(cx,cz,w,d)=>({x0:cx-w/2,x1:cx+w/2,z0:cz-d/2,z1:cz+d/2});
const obs={};
D.bancs.forEach((a,i)=>obs['banc'+i]=b(...a));D.tables.forEach((a,i)=>obs['table'+i]=b(...a));D.livres.forEach((a,i)=>obs['livres'+i]=b(...a));
obs.barre=b(D.barre.x,D.barre.z,7,7);obs.estrade=D.estrade;D.rampesNord.forEach((r,i)=>obs['rampe'+i]=r);
obs.jures={x0:38,x1:48,z0:-20,z1:26};obs.grille0={x0:-36.25,x1:-35.75,z0:-10,z1:-2};obs.grille1={x0:-36.25,x1:-35.75,z0:6,z1:14};
const dist=(a,c)=>Math.hypot(Math.max(0,a.x0-c.x1,c.x0-a.x1),Math.max(0,a.z0-c.z1,c.z0-a.z1));
const n=Object.keys(obs);for(let i=0;i<n.length;i++)for(let j=i+1;j<n.length;j++){const d=dist(obs[n[i]],obs[n[j]]);if(d<9)console.log(n[i],n[j],d.toFixed(2))}
for(const k of n){const o=obs[k];const m={O:o.x0+48,E:48-o.x1,N:o.z0+39,S:39-o.z1};for(const c in m)if(m[c]>0&&m[c]<9)console.log(k,'mur',c,m[c].toFixed(2))}
for(const [nom,l] of [['depart',D.departs.map(p=>[p[0],p[2]])],['cube',D.cubes.map(p=>[p[0],p[2]])],['arbre',D.arbres]])l.forEach((p,i)=>{const r={x0:p[0],x1:p[0],z0:p[1],z1:p[1]};console.log(nom,i+1,n.map(k=>[k,dist(r,obs[k])]).sort((a,c)=>a[1]-c[1]).slice(0,2).map(a=>a[0]+' '+a[1].toFixed(1)).join(' | '))});
// rotation libre
let best=99;for(const k of n){const p=dist({x0:0,x1:0,z0:-9,z1:-9},obs[k]);if(p<best){best=p;console.log('libre autour de (0,-9):',k,p.toFixed(1))}}
console.log('departs min',Math.min(...D.departs.flatMap((a,i)=>D.departs.slice(i+1).map(c=>Math.hypot(a[0]-c[0],a[2]-c[2])))).toFixed(1));
console.log('pente estrade',(Math.atan(3/17)*57.3).toFixed(1),'jures',(Math.atan(2/12)*57.3).toFixed(1));
