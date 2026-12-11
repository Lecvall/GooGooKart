// Maquette de la vue de concept (three.js), pas du code de jeu. Lancée par generer.sh.
// Paramètres d'URL : pos, vis, fov (caméra), ech (taille des karts), m (angle du marteau), moi (kart du joueur).
import * as T from 'three';
import {GLTFLoader} from 'three/addons/loaders/GLTFLoader.js';
import {RoundedBoxGeometry} from 'three/addons/geometries/RoundedBoxGeometry.js';
import * as D from './donnees.mjs';
const W=innerWidth,H=innerHeight;
const R=new T.WebGLRenderer({antialias:true,preserveDrawingBuffer:true});R.setSize(W,H);document.body.append(R.domElement);
R.shadowMap.enabled=true;R.shadowMap.type=T.PCFSoftShadowMap;R.toneMapping=T.ACESFilmicToneMapping;R.toneMappingExposure=1.1;
const Q=new URLSearchParams(location.search);const S=new T.Scene();S.fog=new T.Fog('#3a1a2c',90,230);
const M={};const m=(c,o={})=>M[c+JSON.stringify(o)]??=new T.MeshStandardMaterial({color:c,roughness:.75,flatShading:true,...o});
const bois=m('#8a4a26'),bois2=m('#6a3419'),boisClair=m('#b06a34'),or=m('#f2b632',{metalness:.35,roughness:.35}),rouge=m('#b81f33'),rouge2=m('#8c1529'),creme=m('#efe0c2'),marbre=m('#dccaa8'),noir=m('#26212e'),fer=m('#33364a',{metalness:.4,roughness:.5}),vert=m('#1c7a5c'),blanc=m('#fffaf0');
const add=(g,mat,x,y,z,p=S)=>{const o=new T.Mesh(g,mat);o.position.set(x,y,z);o.castShadow=o.receiveShadow=true;p.add(o);return o};
const box=(x,y,z,w,h,d,mat,p=S,r=.12)=>add(r?new RoundedBoxGeometry(w,h,d,1,Math.min(r,w/3,h/3,d/3)):new T.BoxGeometry(w,h,d),mat,x,y,z,p);
const cyl=(x,y,z,r1,r2,h,mat,p=S,n=20)=>add(new T.CylinderGeometry(r1,r2,h,n),mat,x,y,z,p);
{const k=document.createElement('canvas');k.width=2048;k.height=512;const x=k.getContext('2d');const gr=x.createLinearGradient(0,0,0,512);gr.addColorStop(0,'#120c28');gr.addColorStop(.25,'#2a1540');gr.addColorStop(.42,'#5c2348');gr.addColorStop(.52,'#b3583f');gr.addColorStop(1,'#5a2636');x.fillStyle=gr;x.fillRect(0,0,2048,512);
 let g=1;const al=()=>(g=(g*16807)%2147483647)/2147483647;x.fillStyle='#ffe9a8';for(let i=0;i<0;i++){x.globalAlpha=.25+al()*.6;x.beginPath();x.arc(al()*2048,al()*200,.5+al()*1.1,0,7);x.fill()}
 const t=new T.CanvasTexture(k);t.colorSpace=T.SRGBColorSpace;const d=new T.Mesh(new T.SphereGeometry(190,48,32),new T.MeshBasicMaterial({map:t,side:T.BackSide,fog:false}));S.add(d)}
// --- sol damier
const cv=document.createElement('canvas');cv.width=2048;cv.height=1664;const c=cv.getContext('2d');
for(let i=0;i<16;i++)for(let j=0;j<13;j++){const v=((i*7+j*13)%5)*2;c.fillStyle=(i+j)%2?`rgb(${232-v},${214-v},${180-v})`:`rgb(${205-v},${178-v},${142-v})`;c.fillRect(i*128,j*128,128,128);c.strokeStyle='rgba(120,90,60,.35)';c.lineWidth=2;c.strokeRect(i*128,j*128,128,128)}
const tx=new T.CanvasTexture(cv);tx.colorSpace=T.SRGBColorSpace;tx.anisotropy=8;
const sh=new T.Shape(D.contour.map(p=>new T.Vector2(p[0],-p[1])));
const sg=new T.ShapeGeometry(sh);const uv=sg.attributes.uv,po=sg.attributes.position;for(let i=0;i<uv.count;i++)uv.setXY(i,(po.getX(i)+48)/96,(po.getY(i)+39)/78);
const sol=new T.Mesh(sg,new T.MeshStandardMaterial({map:tx,roughness:.45,metalness:.02}));sol.rotation.x=-Math.PI/2;sol.receiveShadow=true;S.add(sol);
const plat=(x,z,w,d,mat,y=.03)=>{const o=new T.Mesh(new T.PlaneGeometry(w,d),mat);o.rotation.x=-Math.PI/2;o.position.set(x,y,z);o.receiveShadow=true;S.add(o);return o};
// tapis
plat(0,26,9,26,or);plat(0,26,8,26,rouge,.05);
// --- murs
const mur=(a,b,h,mat)=>{const dx=b[0]-a[0],dz=b[1]-a[1],l=Math.hypot(dx,dz),g=new T.Group();g.position.set((a[0]+b[0])/2,0,(a[1]+b[1])/2);g.rotation.y=-Math.atan2(dz,dx);S.add(g);
 const n=-.6;box(0,h/2,n,l+1,h,1.2,mat,g);box(0,h,n,l+1.2,.5,1.7,or,g);box(0,.3,n,l+1,.6,1.5,bois2,g);
 const k=Math.max(1,Math.round(l/5));for(let i=0;i<k;i++){box(-l/2+(i+.5)*l/k,h/2+.1,n+.62,l/k-1.2,h-1.6,.14,boisClair,g);box(-l/2+(i+.5)*l/k,h/2+.1,n+.7,l/k-2,h-2.4,.1,mat,g)}
 return {g,l}};
const P=D.contour;for(let i=0;i<P.length;i++){const a=P[i],b=P[(i+1)%P.length];mur(a,b,i===4?2.2:(i===3||i===5)?3:4.2,bois)}
// socle extérieur
box(0,-1.6,0,104,3,86,bois2,S,0).position.y=-1.62;
// --- salle : colonnes + fenêtres au nord, à l'est et à l'ouest
const vitrail=new T.MeshBasicMaterial({color:'#ffdf8e'}),vit2=new T.MeshBasicMaterial({color:'#ff9f6b'}),vit3=new T.MeshBasicMaterial({color:'#7fd0ff'});
const colonne=(x,z,h=20)=>{cyl(x,.9,z,2.2,2.4,1.8,marbre);cyl(x,h/2,z,1.35,1.6,h,creme,S,14);cyl(x,h-.4,z,2.1,1.4,1.2,or);box(x,h+.5,z,4.6,1.1,4.6,marbre)};
const fenetre=(x,z,ry,w=6.5,h=13)=>{const g=new T.Group();g.position.set(x,5,z);g.rotation.y=ry;S.add(g);
 const s=(w,h)=>{const q=new T.Shape();q.moveTo(-w/2,0);q.lineTo(w/2,0);q.lineTo(w/2,h-w/2);q.absarc(0,h-w/2,w/2,0,Math.PI);q.lineTo(-w/2,0);return q};
 const f=new T.Mesh(new T.ExtrudeGeometry(s(w+1.6,h+.8),{depth:.4,bevelEnabled:false}),or);g.add(f);
 const v=new T.Mesh(new T.ShapeGeometry(s(w,h)),vitrail);v.position.z=.45;g.add(v);
 const v2=new T.Mesh(new T.CircleGeometry(w*.28,24),vit2);v2.position.set(0,h-w/2,.5);g.add(v2);const v3=new T.Mesh(new T.PlaneGeometry(w,2.2),vit3);v3.position.set(0,1.4,.5);g.add(v3);
 for(const a of[-w/6,w/6])box(a,h/2-.5,.55,.28,h,.2,bois2,g,0);for(const b of[2.6,5.6,8.6])box(0,b,.55,w,.25,.2,bois2,g,0)};
const fond=m('#7c3a3a');box(0,13,-63,150,28,2,fond,S,0);for(const s of[-1,1]){box(s*70,13,-20,2,28,90,fond,S,0)}
box(0,-.6,-52,140,1,24,bois2,S,0);for(const s of[-1,1])box(s*59,-.6,-5,20,1,100,bois2,S,0);
for(const x of[-58,-44,-28,28,44,58])colonne(x,-57,22);for(const x of[-51,-36,36,51])fenetre(x,-61.7,0);for(const x of [-18,18])fenetre(x,-61.7,0,8,17);
for(const s of[-1,1])for(const z of[-44,-28,-12,4,20]){colonne(s*64,z,22)}
for(const s of[-1,1])for(const z of[-36,-20,-4,12])fenetre(s*68.6,z,-s*Math.PI/2,7,14);
for(const s of[-1,1])box(s*64,23.4,-12,5.4,1.6,70,or);box(0,24.4,-57,134,2,5.4,or);
// fronton + œil/balance or au-dessus du juge
{const q=new T.Shape();q.moveTo(-26,0);q.lineTo(26,0);q.lineTo(0,7.5);const f=new T.Mesh(new T.ExtrudeGeometry(q,{depth:3,bevelEnabled:false}),creme);f.position.set(0,25.2,-60);S.add(f)}
{const k=document.createElement('canvas');k.width=2048;k.height=160;const x=k.getContext('2d');x.fillStyle='#e9b93c';x.fillRect(0,0,2048,160);x.fillStyle='#5a1a22';x.font='900 120px Georgia,serif';x.textAlign='center';x.textBaseline='middle';x.letterSpacing='14px';x.fillText('PALAIS D’INJUSTICE',1024,86);const t=new T.CanvasTexture(k);t.colorSpace=T.SRGBColorSpace;t.anisotropy=8;const o=new T.Mesh(new T.PlaneGeometry(38,2.97),new T.MeshBasicMaterial({map:t}));o.position.set(0,24.4,-54.1);S.add(o)}
box(0,24.4,-54.5,40,3.8,.6,or);
// draperies rouges
for(const x of[-9.5,9.5])for(let i=0;i<5;i++)cyl(x+(i-2)*1.1,12,-60.5,.75,.9,24,i%2?rouge:rouge2,S,10);
// --- estrade du juge
const E=D.estrade;box(0,E.y/2,(E.z0+E.z1)/2,44,E.y,12,bois,S,.05);plat(0,-33,43,11.4,rouge2,E.y+.02);plat(0,-33,41.6,10,rouge,E.y+.03);
box(0,E.y-.15,E.z1+.1,44.4,.4,.6,or);for(let i=0;i<11;i++)if(1){box(-20+i*4,1.35,E.z1+.12,3,1.7,.2,boisClair);box(-20+i*4,1.35,E.z1+.2,2.2,1,.2,bois2)}
for(const s of[-1,1]){box(s*15,E.y+.55,E.z1-.5,14,1.1,1,bois);box(s*15,E.y+1.2,E.z1-.5,14.4,.25,1.4,or)}
// lampes vertes de banquier
for(const x of[-20,-10,10,20]){cyl(x,E.y+1.9,E.z1-.5,.12,.2,1.3,or);const a=cyl(x,E.y+2.7,E.z1-.5,.6,1,.7,m('#23a074',{emissive:'#0f6b48',emissiveIntensity:.8}))}
// rampes générique
const rampe=(x0,x1,z0,z1,y,dir,mat,tapis)=>{const g=new T.BufferGeometry();let v;
 if(dir==='x+')v=[[x0,0,z0],[x1,0,z0],[x1,y,z0],[x0,0,z1],[x1,0,z1],[x1,y,z1]];
 if(dir==='x-')v=[[x1,0,z0],[x0,0,z0],[x0,y,z0],[x1,0,z1],[x0,0,z1],[x0,y,z1]];
 if(dir==='z+')v=[[x0,0,z0],[x0,0,z1],[x0,y,z1],[x1,0,z0],[x1,0,z1],[x1,y,z1]];
 if(dir==='z-')v=[[x0,0,z1],[x0,0,z0],[x0,y,z0],[x1,0,z1],[x1,0,z0],[x1,y,z0]];
 g.setAttribute('position',new T.Float32BufferAttribute(v.flat(),3));g.setIndex([0,2,1,3,4,5,0,3,5,0,5,2,1,2,5,1,5,4]);g.computeVertexNormals();
 const mm=mat.clone();mm.side=T.DoubleSide;const o=new T.Mesh(g,mm);o.castShadow=o.receiveShadow=true;S.add(o);
 const L=dir[0]==='x'?x1-x0:z1-z0,wd=dir[0]==='x'?z1-z0:x1-x0,a=Math.atan2(y,L);
 const gg=new T.Group();gg.position.set((x0+x1)/2,y/2+.04,(z0+z1)/2);gg.rotation.y={'x+':0,'x-':Math.PI,'z+':-Math.PI/2,'z-':Math.PI/2}[dir];const inc=new T.Group();inc.rotation.z=a;gg.add(inc);S.add(gg);
 const pl=new T.Mesh(new T.BoxGeometry(Math.hypot(L,y),.06,wd-1.4),tapis);pl.receiveShadow=true;inc.add(pl);
 for(const s of[-1,1]){box(0,.45,s*(wd/2-.3),Math.hypot(L,y),.9,.55,bois,inc);box(0,.95,s*(wd/2-.3),Math.hypot(L,y),.2,.75,or,inc)}
 for(const k of[-.25,0,.25])for(const s of[-1,1]){const f=new T.Mesh(new T.BoxGeometry(2.6,.05,.6),or);f.position.set(k*L*.9,.08,s*.8);f.rotation.y=s*.75;inc.add(f)}};
for(const r of D.rampesNord)rampe(r.x0,r.x1,r.z0,r.z1,E.y,r.x0<0?'x+':'x-',bois,rouge);
// --- box des jurés
const J=D.jures;box(43,J.y/2,3,10,J.y,22,bois,S,.05);plat(43,3,9.6,21.6,vert,J.y+.02);
rampe(38,48,-20,-8,J.y,'z+',bois,vert);rampe(38,48,14,26,J.y,'z-',bois,vert);
for(const[a,b]of[[-8,-1],[7,14]]){box(38.3,J.y+.5,(a+b)/2,.5,1,b-a,bois);box(38.3,J.y+1.05,(a+b)/2,.8,.22,b-a,or)}
for(let t=0;t<2;t++)box(51+t*4,2.1+t*1.1,3,4,4.2+t*2.2,24,bois2,S,.05),box(49.4+t*4,4.7+t*2.2,3,.6,1.2,24,boisClair);
// --- cage
const G=D.cage;for(const[a,b]of[[G.z0,G.ouverture[0]],[G.ouverture[1],G.z1]]){box(G.x1,.3,(a+b)/2,.8,.6,b-a,fer);box(G.x1,4.4,(a+b)/2,.7,.5,b-a,or);for(let z=a+.4;z<=b;z+=1)cyl(G.x1,2.4,z,.17,.17,4.2,fer,S,8);for(const z of[a,b]){cyl(G.x1,2.6,z,.45,.5,5.2,fer,S,8);add(new T.SphereGeometry(.6,10,8),or,G.x1,5.5,z)}}
// barreaux tordus à l'ouverture
for(const[z,r]of[[-1.2,.5],[5.2,-.45]]){const b=cyl(G.x1+.5,1.6,z,.17,.17,3.6,fer,S,8);b.rotation.x=r;b.rotation.z=-.35}
for(let i=0;i<8;i++)plat(-42,-8.5+i*3,12,1.5,m(i%2?'#2e2c3a':'#e9e2d2'),.03);
for(let i=0;i<8;i++)plat(-42,-7+i*3,12,1.5,m('#f3ecd9'),.03);
const boulet=(x,z)=>{add(new T.SphereGeometry(1,16,12),fer,x,1,z);for(let i=0;i<5;i++)add(new T.TorusGeometry(.3,.1,6,10),fer,x+1.1+i*.5,.2+(i%2)*.1,z+.2*i).rotation.y=i%2*1.5};boulet(-46,11.5);
// --- disque
cyl(0,.12,D.disque.z,6,6.2,.24,bois2,S,48);cyl(0,.2,D.disque.z,5.2,5.2,.26,boisClair,S,48);add(new T.TorusGeometry(6,.22,8,60),or,0,.2,D.disque.z).rotation.x=Math.PI/2;add(new T.TorusGeometry(2.8,.14,8,40),or,0,.34,D.disque.z).rotation.x=Math.PI/2;
const anneau=new T.Mesh(new T.RingGeometry(6.6,7.7,64),new T.MeshBasicMaterial({color:'#ff2e2e',transparent:true,opacity:.85}));anneau.rotation.x=-Math.PI/2;anneau.position.set(0,.07,D.disque.z);S.add(anneau);
// --- barre des témoins (arc ouvert au nord)
for(let i=0;i<=10;i++){const a=Math.PI*i/10,x=Math.cos(a)*3.5,z=9+Math.sin(a)*3.5;const o=box(x,.8,z,1.15,1.6,.5,bois);o.rotation.y=-a+Math.PI/2;const q=box(x,1.65,z,1.25,.22,.9,or);q.rotation.y=-a+Math.PI/2}
// --- bancs
for(const[x,z,w,d,h]of D.bancs){box(x,.75,z-.1,w,.35,1.8,boisClair);box(x,1,z+.85,w,1.9,.35,bois);box(x,1.95,z+.85,w+.2,.25,.55,or);for(const s of[-1,1]){box(x+s*w/2,.95,z,.5,1.9,2.3,bois2)}box(x,.35,z,w,.7,1.2,bois2)}
// --- tables d'avocats
for(const[x,z,w,d,h]of D.tables){box(x,h/2,z,w,h,d,bois);box(x,h,z,w+.5,.3,d+.5,boisClair);const s=Math.sign(x);for(let i=0;i<4;i++)box(x+(i%2)*.15,h+.3+i*.28,z-2.5,1.6,.26,1.2,[rouge,blanc,vert,blanc][i]);box(x,h+.2,z+1.5,1.5,.1,2,blanc);cyl(x,h+.9,z+3.2,.1,.2,1.2,or);cyl(x,h+1.6,z+3.2,.4,.75,.5,m('#23a074',{emissive:'#0f6b48',emissiveIntensity:.8}))}
// --- livres
for(const[x,z]of D.livres){let y=0;const cs=['#b81f33','#1c5f8a','#1c7a5c','#7a3fa0'];for(let i=0;i<4;i++){const g=new T.Group();g.position.set(x,y+.5,z);g.rotation.y=(i-1.5)*.16*(x<0?1:-1);S.add(g);box(0,0,0,4.1,.72,3.6,blanc,g,.05);box(0,.42,0,4.3,.16,4,m(cs[i]),g);box(0,-.42,0,4.3,.16,4,m(cs[i]),g);box(0,0,2,4.3,1,.2,m(cs[i]),g);box(0,0,2.13,2.4,.35,.05,or,g);y+=1}}
// --- balance géante
{const g=new T.Group();g.position.set(-33,0,-50);S.add(g);cyl(0,1,0,3,3.6,2,or,g);cyl(0,9,0,.5,.8,16,or,g);add(new T.SphereGeometry(1.2,16,12),or,0,17.4,0,g);const f=new T.Group();f.position.y=16;f.rotation.z=.16;g.add(f);box(0,0,0,18,.7,.7,or,f);
for(const s of[-1,1]){const px=s*8.7,py=16+s*8.7*.16;for(const a of[0,2.1,4.2]){const x=Math.cos(a)*2.6,z=Math.sin(a)*2.6,v=new T.Vector3(x,-6,z);const ch=cyl(px+x/2,py-3,z/2,.07,.07,v.length(),or,g,6);ch.quaternion.setFromUnitVectors(new T.Vector3(0,1,0),v.clone().normalize())}cyl(px,py-6.2,0,2.9,1.6,.9,or,g)}}
// --- lumière
S.add(new T.HemisphereLight('#ffe9c8','#4a2240',1.35));
const sun=new T.DirectionalLight('#fff0cf',2.6);sun.position.set(-38,62,30);sun.castShadow=true;sun.shadow.mapSize.set(4096,4096);Object.assign(sun.shadow.camera,{left:-75,right:75,top:70,bottom:-70,far:180});sun.shadow.bias=-.0006;sun.shadow.normalBias=.05;S.add(sun);
const pl=(x,y,z,c,i,d=45)=>{const p=new T.PointLight(c,i,d,1.6);p.position.set(x,y,z);S.add(p)};pl(0,14,-36,'#ffd08a',700);pl(0,2,-6,'#ff4040',90,16);pl(-50,10,0,'#ffb060',250);pl(50,12,0,'#ffb060',250);
// --- modèles du jeu
const L=new GLTFLoader(),glb=f=>new Promise((o,k)=>L.load('/goo-goo-kart/assets/'+f+'.glb',g=>o(g.scene),0,k));
const ombre=o=>o.traverse(n=>{if(n.isMesh){n.castShadow=n.receiveShadow=true;if(n.geometry.attributes.color)n.material=new T.MeshStandardMaterial({vertexColors:true,roughness:.7})}});
const[arb,kn,dj,mar,vin,rem]=await Promise.all(['decors/arbre_meme/arbre_meme','effets/knacki/knacki','pilotes/dj_alpinus/pilote','pilotes/margeniol/pilote','pilotes/vinaigre/buste','pilotes/remy/assis'].map(glb));
// le juge
{const J=new T.Group();J.position.set(-1,2.2,-50);J.scale.setScalar(3.3);S.add(J);ombre(arb);J.add(arb);window.arb=arb;
 // robe + rabat
 cyl(0,.35,0,2,2.9,1.5,noir,J,14);for(const s of[-1,1]){const b=box(s*.28,.35,2.45,.46,1.25,.12,blanc,J,.04);b.rotation.x=-.32;b.rotation.z=s*.08}
 const col=add(new T.TorusGeometry(1.75,.2,8,24),rouge,0,1.05,0,J);col.rotation.x=Math.PI/2;
 // perruque : boudins
 for(const s of[-1,1])for(let i=0;i<5;i++){const r=add(new T.CapsuleGeometry(.3,.75,4,10),blanc,s*(1.62+.06*i),4.25-i*.58,.75-.02*i,J);r.rotation.z=Math.PI/2;r.rotation.y=s*.5}
 for(let k=0;k<3;k++)for(let i=-3;i<=3;i++){const r=add(new T.CapsuleGeometry(.27,.34,4,10),blanc,i*.5,4.72+k*.36-Math.abs(i)*.06,1.35-k*.42-Math.abs(i)*.12,J);r.rotation.z=Math.PI/2}
}
// le marteau
{const p=D.pivot,g=new T.Group();g.position.set(p.x,p.y,p.z);const dx=D.disque.x-p.x,dz=D.disque.z-p.z,l=Math.hypot(dx,dz);g.rotation.y=-Math.atan2(dz,dx);S.add(g);const a=new T.Group();a.rotation.z=+(Q.get('m')??.25);g.add(a);window.marteau=a;
 const h=cyl(l/2-1,0,0,.62,.8,l-2,boisClair,a,14);h.rotation.z=-Math.PI/2;
 const t=new T.Group();t.position.set(l-1,-.5,0);a.add(t);cyl(0,0,0,3.5,3.5,6.4,bois,t,28);for(const y of[-3.2,3.2])cyl(0,y,0,3.9,3.9,1.3,bois2,t,28);for(const y of[-2.2,2.2])cyl(0,y,0,3.72,3.72,.55,or,t,28);
 // manche tenu par une main-branche
 const br=m('#7a5233');for(let i=0;i<4;i++){const f=add(new T.TorusGeometry(1.1,.36,8,16,5),br,2+i*.85,0,0,a);f.rotation.y=Math.PI/2}
 const cr=new T.CatmullRomCurve3([new T.Vector3(3,11,-49),new T.Vector3(12,15,-48),new T.Vector3(21,14,-44),new T.Vector3(23.5,9.4,-39.8)]);const t2=new T.Mesh(new T.TubeGeometry(cr,20,1.05,9),br);t2.castShadow=true;S.add(t2)}
// jurés knackis
ombre(kn);for(let r=0;r<2;r++)for(let i=0;i<6;i++){const g=new T.Group();g.position.set(51.5+r*4,5.6+r*2.2,-6.5+i*3.9+r*.9);g.rotation.y=-Math.PI/2;g.scale.setScalar(2);S.add(g);const k=kn.clone();k.rotation.y=i;g.add(k);for(const s of[-1,1]){add(new T.SphereGeometry(.2,12,10),blanc,s*.2,.45,.36,g);add(new T.SphereGeometry(.09,8,8),noir,s*.2+.03,.45+((i+r)%3-1)*.05,.53,g);add(new T.SphereGeometry(.24,10,8),blanc,s*.36,.7,.1,g)}add(new T.SphereGeometry(.42,12,8),blanc,0,1.05,0,g).scale.y=.6;add(new T.BoxGeometry(.24,.05,.05),noir,0,.1,.34,g)}
// karts (×2,4 pour l'illustration)
const kart=(x,y,z,ry,coul,pil,py=.39)=>{const g=new T.Group();g.position.set(x,y,z);g.rotation.y=ry;g.scale.setScalar(+(Q.get('ech')??2.4));S.add(g);const c=m(coul,{roughness:.35}),a=m('#fff3d6');
 box(0,.34,0,.86,.26,1.45,c,g,.1);box(0,.46,-.5,.66,.18,.5,c,g,.08);box(0,.5,-.5,.2,.19,.52,a,g,.05);box(0,.27,-.8,1.05,.14,.2,a,g,.05);box(0,.6,.42,.5,.42,.12,noir,g,.05);
 for(const[w,wx,wz]of[[.22,-.55,-.55],[.22,.55,-.55],[.27,-.55,.5],[.27,.55,.5]]){const q=cyl(wx,w,wz,w,w,.28,noir,g,16);q.rotation.z=Math.PI/2;const q2=cyl(wx,w,wz,w*.5,w*.5,.3,a,g,10);q2.rotation.z=Math.PI/2}
 for(const s of[-1,1]){add(new T.SphereGeometry(.07,8,6),vitrail,s*.28,.44,-.77,g);const e=cyl(s*.18,.4,.8,.06,.06,.25,fer,g,8);e.rotation.x=Math.PI/2}
 if(pil){const q=pil.clone();q.position.set(0,py,.08);g.add(q)}
 // poussière
 if(y<.1)for(let i=0;i<9;i++){const s=add(new T.SphereGeometry(.16+i*.035,8,6),new T.MeshStandardMaterial({color:'#fff4df',transparent:true,opacity:.62-i*.055}),(i%2-.5)*.5+(i%3-1)*.25,.16+i*.04,1.1+i*.3,g);s.castShadow=false}
};
[dj,mar,vin,rem].forEach(ombre);window.scene3=S;
kart(-11,0,20.5,-.7,'#7b3fd1',dj);kart(9.5,0,10.5,.45,'#e23b4a',mar);kart(-25,0,6,-1.1,'#2f9e58',vin);kart(25,0,-11,1.2,'#2b7de0',dj);kart(-13,3,-31,2.6,'#f08a24',mar);kart(42,2,-2,2.8,'#17a9b8',dj);kart(-42,0,9,.1,'#e05aa8',mar);kart(3,0,-1,-.1,'#f5c518',vin);
// cubes
for(const[x,y,z]of D.cubes){const b=box(x,y+2,z,2.1,2.1,2.1,new T.MeshStandardMaterial({color:'#12b4e8',emissive:'#0088d8',emissiveIntensity:.55,transparent:true,opacity:.88,roughness:.15}),S,.2);b.rotation.y=.6;b.castShadow=false;const r=new T.Mesh(new T.RingGeometry(1.2,1.6,32),new T.MeshBasicMaterial({color:'#3fe3ff',transparent:true,opacity:.7}));r.rotation.x=-Math.PI/2;r.position.set(x,y+(x==0&&y==0?.5:.1),z);S.add(r)}
// roquette knacki
{const k=kn.clone();k.scale.setScalar(1.6);k.position.set(-5,2.2,14);const dir=new T.Vector3(.64,0,-.77);k.quaternion.setFromUnitVectors(new T.Vector3(0,1,0),dir);S.add(k);for(let i=0;i<8;i++){const s=add(new T.SphereGeometry(.35+i*.1,8,6),new T.MeshBasicMaterial({color:i<3?'#ffb13d':'#fff1dc',transparent:true,opacity:.85-i*.09}),-5-.64*(2.4+i*1.1),2.2,14+.77*(2.4+i*1.1));s.castShadow=false}}
const q=Q;if(Q.get('moi')){kart(2.6,0,30,.12,'#7b3fd1',dj);kart(6,0,-9,2,'#f08a24',mar)}const cam=new T.PerspectiveCamera(+(q.get('fov')??42),W/H,.1,400);
const pos=(q.get('pos')??'-21,33,66').split(',').map(Number),vis=(q.get('vis')??'1.5,5,-12').split(',').map(Number);cam.position.set(...pos);cam.lookAt(...vis);
R.render(S,cam);R.render(S,cam);document.title='pret';window.pret=true;
