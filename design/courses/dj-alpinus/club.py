"""Source de Club.blend. À exécuter dans une scène de travail Blender dédiée."""
import bpy, random
from pathlib import Path
from math import *
from mathutils import Vector

base = Path(__file__).resolve().parent
jeu = base.parents[2]/'goo-goo-kart'
# L'assemblage et le tracé du jeu sont édités dans Godot.
dest = base/'apercu'
dest.mkdir(exist_ok=True)
random.seed(67)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version = 0

# Coordonnées du croquis (X, Z), altitude, largeur. Interpolation Hermite
# à tangentes bornées pour préserver les axes des deux ponts.
cles = [
 (0,0,0,26),(-58,0,0,19),(-95,0,3,16),(-120,-33,10,19),(-93,-66,15,27),
 (-66,-66,15,38),(53,-66,15,38),(87,-85,17,28),(91,-125,22,18),
 (64,-152,16,16),(30,-150,11,17),(-15,-174,7,22),(-56,-158,4,16),(-93,-175,3,19),
 (-143,-190,3,26),(-173,-178,6,26),(-185,-148,10,26),(-173,-118,15,26),
 (-143,-106,20,26),(-113,-118,26,26),(-101,-148,31,26),(-94,-191,36,23),
 (-64,-214,39,16),(-22,-223,34,19),(0,-253,23,27),(0,-304,12,44),
 (0,-360,12,44),(0,-422,12,40),(0,-602,12,40),(0,-623,19,30),
 (23,-656,25,18),(61,-653,30,16),(101,-628,30,19),(138,-651,25,17),
 (180,-659,28,21),(210,-628,39,17),(197,-590,47,19),(159,-550,46,16),
 (185,-506,54,18),(185,-468,56,22),(185,-308,56,22),(185,-295,56,22),(182,-275,51,21),
 (164,-248,41,16),(174,-218,31,19),(230,-206,13,18),(266,-187,7,16),
 (266,-160,6,16)]
FOURCHE=cles.index((0,-422,12,40))
PONT=cles.index((185,-468,56,22))
FETE=len(cles)-1
# Les angles droits ont un rayon de 18 m. Chaque quart de cercle débouche
# sur une ligne droite entre deux tribunes de festivaliers.
def coude(x,z,a):
    for j in range(7):
        t=radians(a+j*15) if a in (0,270) else radians(a-j*15)
        cles.append((x+18*cos(t),z+18*sin(t),6,16))
coude(248,-155,0)
coude(149,-119,-90)
cles.extend([(131,-106,6,16)])
coude(149,-101,180)
coude(248,-65,270)
cles.append((266,-49,6,16))
coude(248,-46,0)
cles.extend([(148,-28,6,16),(120,-26,6,19),(86,-4,4,22),(49,0,0,26)])
def point(i,t):
    a,b,c,d=[Vector(cles[k%len(cles)][:3]) for k in range(i-1,i+3)]
    def tangent(a,b,c):
        v=(c-a).normalized()*min((b-a).length,(c-b).length)
        for k in range(3):
            if (c[k]-b[k])*(b[k]-a[k])<=0:v[k]=0
        return v
    return b.lerp(c,t*t*(3-2*t))+tangent(a,b,c)*(t*(1-t)**2)-tangent(b,c,d)*(t*t*(1-t))
route=[]
for i,p in enumerate(cles):
    n=ceil(dist(p,cles[(i+1)%len(cles)])/3.2)
    for j in range(n):
        x,z,y=point(i,j/n)
        if FETE<=i<len(cles)-3:
            x,z,y=Vector(p[:3]).lerp(Vector(cles[i+1][:3]),j/n)
        w=p[3]+(cles[(i+1)%len(cles)][3]-p[3])*j/n
        if i in (FOURCHE,PONT):z=p[1]+(cles[i+1][1]-p[1])*j/n
        route.append((x,y,z,w,i))
# Lisser les rayons intérieurs avant extrusion, sans décaler les charnières.
for passe in range(28):
    suivant=route.copy()
    for k,(x,y,z,w,i) in enumerate(route):
        if FETE<=i<len(cles)-3 or i in (FOURCHE,PONT) or (i in (FOURCHE+1,PONT+1) and route[k-1][4]!=i) or k==0: continue
        if passe<16 and i not in (FOURCHE+1,FOURCHE+2,FOURCHE+3,FETE-4,FETE-3,FETE-2,FETE-1):continue
        a,b=route[k-1],route[(k+1)%len(route)]
        suivant[k]=tuple(.5*q+.25*(a[j]+b[j]) for j,q in enumerate((x,y,z)))+(w,i)
    route=suivant
# Filtrer le dévers avant extrusion pour éviter les cassures à la
# transition vers le plat. Une pente transversale de 12 % vaut 6,8°.
devers=[]
for k,(x,y,z,w,i) in enumerate(route):
    a,b=route[k-3],route[(k+3)%len(route)]
    u=Vector((a[2]-b[2],0,b[0]-a[0])).normalized()
    acceleration=Vector((a[0]+b[0]-2*x,0,a[2]+b[2]-2*z))
    actif=1<=i<=3 or 7<=i<=12 or 21<=i<=23 or FOURCHE+2<=i<=PONT-2 or PONT+2<=i<FETE-1
    devers.append(max(-.12,min(.12,-acceleration.dot(u)*.042)) if actif else 0)
for _ in range(24):
    devers=[(devers[k-1]+2*v+devers[(k+1)%len(devers)])/4 for k,v in enumerate(devers)]
def coupe(k):
    k%=len(route)
    x,y,z,w,i=route[k%len(route)]
    a,b=route[k-1],route[(k+1)%len(route)]
    u=Vector((a[2]-b[2],0,b[0]-a[0])).normalized()
    if i==FOURCHE or (i==FOURCHE+1 and route[k-1][4]==FOURCHE):u=Vector((1,0,0))
    if i==PONT or (i==PONT+1 and route[k-1][4]==PONT):u=Vector((-1,0,0))
    u.y=devers[k] if i not in (FOURCHE,PONT) else 0
    return Vector((x,y,z)),u,w/2
def ecart(z):
    t=min(-422-z,z+602)
    return 32*sin(pi/2*min(1,max(0,t/75)))**2
def axe(k):
    p,u,w=coupe(k)
    if route[k][4]==FOURCHE:p.x-=ecart(p.z)
    return p
pts=[axe(k) for k in range(len(route))]
longueur=sum((a-b).length for a,b in zip(pts,pts[1:]+pts[:1]))
data=','.join('0,0,0,0,0,0,%.4f,%.4f,%.4f'%tuple(p) for p in pts)
(dest/'trace.tres').write_text('[gd_resource type="Curve3D" format=3]\n\n[resource]\nclosed = true\nbake_interval = 1.0\n_data = {\n"points": PackedVector3Array('+data+'),\n"tilts": PackedFloat32Array('+','.join('0' for p in pts)+')\n}\npoint_count = %d\n'%len(pts))

# Palette en couleurs de sommets, une seule surface par élément animé.
sombre='15112e'; nuit='26204b'; violet='753cdd'; cyan='39fbff'; rose='ff359e'
or_='ffc137'; blanc='fffbde'; marine='112044'; peau='db9c78'; poil='8e4829'
m=bpy.data.materials.new('Club')
m.use_nodes=True
bs=m.node_tree.nodes.get('Principled BSDF')
attr=m.node_tree.nodes.new('ShaderNodeVertexColor');attr.layer_name='Encres'
m.node_tree.links.new(attr.outputs['Color'],bs.inputs['Base Color'])
bs.inputs['Roughness'].default_value=.67
V=[];F=[];C=[]
def face(pts,c):
    F.append(tuple(range(len(V),len(V)+len(pts))))
    V.extend((x,-z,y) for x,y,z in pts); C.extend([c]*len(pts))
def finir(nom,position=(0,0,0),parent=None):
    mesh=bpy.data.meshes.new(nom);mesh.from_pydata(V,[],F)
    col=mesh.color_attributes.new(name='Encres',type='BYTE_COLOR',domain='POINT')
    palette={h:[int(h[i:i+2],16)/255 for i in (0,2,4)]+[1] for h in set(C)}
    col.data.foreach_set('color_srgb',[v for h in C for v in palette[h]])
    obj=bpy.data.objects.new(nom,mesh);bpy.context.collection.objects.link(obj)
    mesh.materials.append(m);V.clear();F.clear();C.clear()
    obj.parent=parent
    x,y,z=position;obj.location=(x,-z,y)
    return obj
def boite(p,d,c):
    a,b,h=[v/2 for v in d]
    v=[Vector(p)+Vector((i*a,j*b,k*h)) for j in (-1,1) for i,k in ((-1,-1),(-1,1),(1,1),(1,-1))]
    face(v[:4][::-1],c);face(v[4:],c)
    for i in range(4):face([v[i-1 if i else 3],v[i],v[4+i],v[4+(i-1)%4]],c)
def rond(p,d,c,n=10,b=5):
    x,y,z=p;a,h,r=d
    def q(i,j):
        t=tau*i/n;u=pi*(j/b-.5)
        return (x+a*cos(t)*cos(u),y+h*sin(u),z+r*sin(t)*cos(u))
    for j in range(b):
        for i in range(n):
            l=[q(i,j),q(i,j+1),q(i+1,j+1),q(i+1,j)]
            if j==0:l.pop()
            if j==b-1:l.pop(1)
            face(l,c)
def disque(x,y,z,r,c,n=24,horizontal=False):
    face([(x+r*cos(tau*i/n),y if horizontal else y+r*sin(tau*i/n),z-r*sin(tau*i/n) if horizontal else z) for i in range(n)],c)
def vide(nom,pos):
    ob=bpy.data.objects.new(nom,None);bpy.context.collection.objects.link(ob)
    x,y,z=pos;ob.location=(x,-z,y)
    return ob

# Profil de la chaussée, plinthe et garde-corps. La collision partage
# exactement les sommets de la surface supérieure.
Y=Vector((0,1,0))
def profil(k,s):
    p,u,w=coupe(k)
    if s:
        e=ecart(p.z)
        p.x=s*e
        w=10
        p.x=s*max(10,e)
    return p,u,w
def troncon(a,b,k,mode,branche=0):
    def bande(l,r,h,g,c):
        def pt(o,t,v):
            p,u,w=o
            return p+u*(t(w) if callable(t) else t)+Y*v
        face([pt(a,l,h),pt(a,r,g),pt(b,r,g),pt(b,l,h)],c)
    if mode=='Sol':
        bande(lambda w:-w,lambda w:w,0,0,'69678f' if k%4 else '6b6992')
        bande(lambda w:w,lambda w:-w,-1.2,-1.2,sombre)
    for s,c in ((-1,cyan),(1,rose)):
        if branche and branche!=s and max(abs(a[0].x),abs(b[0].x))<=10.001:continue
        def bord(d):return lambda w:s*(w+d)
        if mode=='Rails':
            bande(bord(0),bord(0),-1.2,1.3,nuit)
            bande(bord(0),bord(.65),1.3,1.3,violet)
            bande(bord(.65),bord(.65),1.3,-1.2,sombre)
        if mode=='Guides':
            if k%2==0 and branche==0:
                bande(s*1.12,s*1.21,.045,.045,'9185be')
            bande(bord(-1.25),bord(-.35),.026,.026,c if k%4<2 else blanc)
            bande(bord(-1.65),bord(-1.52),.027,.027,c)
            bande(bord(-.025),bord(-.025),.81,1.15,c)
            if k%3==0:bande(bord(-4.2),bord(-2.3),.028,.028,'9978e5')
for mode in ('Sol','Rails','Guides'):
    for k,(_,_,_,_,i) in enumerate(route):
        if i==PONT:continue
        for s in ((-1,1) if i==FOURCHE else (0,)):
            troncon(profil(k,s),profil(k+1,s),k,mode,s)
    finir(mode)
# Modules articulés. La barrière fait partie du même corps que le tablier.
for taille,nom in [(40,'Rampe'),(80,'Bascule')]:
    for j in range(taille//4):
        for mode in ('Sol','Rails','Guides'):
            troncon((Vector((0,0,j*4)),Vector((-1,0,0)),11),
                    (Vector((0,0,j*4+4)),Vector((-1,0,0)),11),j,mode)
    finir(nom)
for i in range(26):
    for j in range(3):boite((j-1,.018,i-12.5),(1,.035,1),blanc if (i+j)%2 else sombre)
for s in (-1,1):
    boite((0,5,14*s),(2,10,2),violet)
    boite((1,5,14*s),(.12,10,1),cyan if s<0 else rose)
boite((0,11,0),(2,3,30),sombre)
for i in [*range(5),*range(24,29)]:boite((1.1,11,i-14),(.2,1+sin(i*1.6)*.8,.7),cyan if i%2 else rose)
finir('Arrivee')
def titre(texte,pos,taille,angle,c):
    police=bpy.data.curves.new(texte,'FONT')
    police.body=texte; police.extrude=.06; police.bevel_depth=.025
    police.align_x='CENTER';police.align_y='CENTER';police.size=taille
    obj=bpy.data.objects.new(texte,police);bpy.context.collection.objects.link(obj)
    obj.location=(pos[0],-pos[2],pos[1]);obj.rotation_euler=(pi/2,0,angle)
    mat=bpy.data.materials.new(texte);mat.diffuse_color=c;police.materials.append(mat)
titre('CLUB  ALPINUS',(1.35,11,0),2.52,pi/2,(1,.91,.35,1))
titre('6   7',(221,72,-388),13,-pi/2,(.1,.92,1,1))
for k in range(0,len(route),2):
    p,u,w=coupe(k)
    if route[k][4] in (FOURCHE,PONT):continue
    v=Vector((u.z,0,-u.x))
    variation=(coupe(k+4)[1]-coupe(k-4)[1]).dot(v)
    if abs(variation)<.32:continue
    s=1 if variation>0 else -1
    p+=s*u*(w+1.15)+Y*3.1
    for h in [-1,1]:
        face([p+v*x+Y*y*h for x,y in [(1.8,0),(-.6,1.55),(-1.85,1.55),(.38,0)]],or_)
finir('Fleches')
# Réutiliser la sculpture et les couleurs du pilote. Nouveau buste avec
# pivots indépendants aux épaules, les mains peuvent frapper ou soutenir.
bpy.ops.import_scene.gltf(filepath=str(jeu/'assets/pilotes/dj_alpinus/pilote.glb'))
bpy.data.objects.remove(bpy.data.objects['Buste'],do_unlink=True)
dj=vide('Alpinus',(0,0,0))
for n in ('Bijou','Head'):bpy.data.objects[n].parent=dj
rond((0,.24,.055),(.276,.288,.19),poil,18,9)
rond((0,.236,-.092),(.21,.207,.109),peau,14,7)
for s in (-1,1):
    rond((s*.105,.334,-.099),(.13,.105,.109),peau)
    rond((s*.17,.04,0),(.108,.123,.14),poil)
finir('Torse',parent=dj)
for s,nom in [(-1,'Gauche'),(1,'Droite')]:
    rond((0,0,0),(.135,.138,.141),poil,14,7)
    rond((s*.028,-.085,-.136),(.11,.132,.204),poil,14,7)
    rond((s*.02,-.139,-.314),(.108,.103,.17),'a75931',14,7)
    rond((0,-.143,-.444),(.127,.073,.12),peau,14,7)
    for i in range(4):rond(((i-1.5)*.05,-.156,-.536),(.031,.054,.084-.012*abs(i-1.5)),peau)
    rond((-s*.103,-.147,-.459),(.045,.054,.082),peau)
    for r,c in [(.109,sombre),(.112,or_)]:rond((0,-.141,-.375), (r,r,.024 if c==sombre else .012),c)
    bras=finir(nom,(s*.232,.365,0),dj)
    for t,angle in [(1,0),(18,.85),(22,0),(46,0)]:
        bras.rotation_euler.x=angle;bras.keyframe_insert('rotation_euler',frame=t+(23 if s>0 else 0))
    bras.rotation_euler.x=0
# Les bracelets, casquettes et sticks dessinent deux vagues de couleurs
# coordonnées. Les mains sont levées, écartées ou en position de rappel.
for j,c in enumerate((rose,cyan,or_,'ad81ff','5cf8b3','ff653e')):
    pelage=['864229','673322','9c5634'][j%3]
    rond((0,.89,0),(.62,.78,.42),pelage,6,3)
    rond((0,1.8,0),(.6,.59,.48),pelage,7,4)
    rond((0,1.60,.37),(.44,.24,.25),peau,6,3)
    boite((0,1.46,.60),(.18,.21,.08),rose)
    boite((0,1.92,.449),(1.05,.26,.115),'140e26')
    boite((0,2.38,0),(1.65,.12,.43),c)
    for s in (-1,1):
        boite((s*.56,2.5,.1),(.14,.16,.16),or_)
        boite((s*.28,1.99,.51),(.2,.04,.03),cyan)
        boite((s*.60,1.83,0),(.21,.32,.28),poil)
        # Manches avec silhouette oblique et poignet articulé.
        x,h=[(.87,2.94),(1.16,2.51),(.83,1.48),(1.18,1.98)][(j+(s==1)*2)%4]
        a=Vector((s*.48,1.24,0))
        b=Vector((s*x,h,.08))
        for u,v in [(0,.45),(.45,1)]:
            p=a.lerp(b,u);q=a.lerp(b,v)
            p.x+=s*.12*sin(pi*u);q.x+=s*.12*sin(pi*v)
            for k in range(4):
                def bout(o,i):
                    return o+Vector((.22*cos(pi/2*i),0,.22*sin(pi/2*i)))
                face([bout(p,k),bout(p,k+1),bout(q,k+1),bout(q,k)],pelage)
        boite(b,(.31,.3,.28),peau)
        boite(b-Vector((0,.18,0)),(.33,.1,.33),c)
        if h>2:
            boite(b+Vector((0,.61,.09)),(.115,1.15,.115),c)
            boite(b+Vector((0,1.2,.09)),(.14,.14,.14),blanc)
    boite((0,1.04,.427),(.69,.105,.06),or_)
    finir('Public'+str(j))
# Confettis en trois nappes de profondeur, puis lasers en éventail.
for j in range(3):
    for k in range(480):
        p=Vector((random.uniform(-84,84),random.uniform(0,8),random.uniform(-80,80)))
        t=random.random()*tau
        u=Vector((.15*cos(t),.15*sin(t),.06))
        v=Vector((-.38*sin(t),.38*cos(t),.08))
        face([p-u,p+v,p+v+u*2,p+u],random.choice([rose,cyan,or_,blanc,'77ff99']))
    finir('Pluie'+str(j))
for j in range(-5,6):
    p=Vector((0,0,0));q=Vector((j*11,8+abs(j)*1.5,78))
    face([p-Vector((.04,0,0)),q-Vector((.19,0,0)),q+Vector((.19,0,0)),p+Vector((.04,0,0))],cyan if j%2 else rose)
finir('Laser')
# Socles concentriques du dancefloor au pied du pont et tranches lumineuses.
for r,c,h in [(88,marine,0),(83,violet,.1),(81,nuit,.2),(65,rose,.3),(63,nuit,.4),(30,cyan,.5),(28,marine,.6)]:
    disque(185,h,-388,r,c,48,True)
for x in (110,296):
    for z in range(-170,1,25):
        if any(hypot(a-x,b-z)<w/2+5 for a,y,b,w,i in route):continue
        boite((x,10,z),(6,21,6),nuit)
        for h in (9,12,15,18,21):
            boite((x,h,z),(6.25,.78,6.25),rose if x<200 else cyan)
# Gradins continus par blocs dans les deux creux du zigzag.
for x,z,l in [(209,-110,137),(183,-55,137),(198,-180,125),(201,-6,125)]:
    for j in range(4):
        boite((x,5+j*.75,z),(l,2,23-j*4),nuit)
        boite((x,6.05+j*.75,z),(l,.1,23-j*4),violet if j%2 else marine)
# Piles des viaducs dégagées de la voie inférieure.
for k in range(0,len(route),11):
    p,u,w=coupe(k)
    if p.y<17 or route[k][4] in (FOURCHE,PONT):continue
    if any(hypot(a-p.x,b-p.z)<l/2+6 and y<p.y-6 for a,y,b,l,i in route):continue
    boite((p.x,p.y/2-24,p.z),(6,p.y+46,6),nuit)
    for h in (4,6,8):
        boite((p.x,p.y-h,p.z),(6.3,.65,6.3),violet if h!=6 else cyan)
finir('Festival')
# Double croche, enceinte à médaillon de singe et onde en dents de scie.
for s in (-1,1):
    rond((s*.89,.84,.0),(.94,.73,.6),rose,12,6)
    boite((s*.89+.66,2.25,0),(.4,3.4,.48),or_)
boite((.66,4,0),(2.18,.78,.5),or_)
boite((.66,3.0,0),(2.18,.38,.5),or_)
disque(0,.055,0,1.85,'271540',16,True)
finir('Note')
boite((0,5,0),(9,10,7),sombre)
for s in (-1,1):
    boite((s*4.25,5,0),(.45,10,7.1),rose)
    for r,c,d in [(3.88,cyan,0),(3.62,violet,.05),(3.37,nuit,.10),(2.9,'0d0923',.15),(2.47,or_,.2),(2.28,poil,.25)]:
        disque(0,5,s*(3.6+d),r,c)
    disque(0,4.35,s*3.9,1.41,peau)
    boite((0,5.63,s*3.98),(3.97,.94,.13),sombre)
    boite((0,7.32,s*3.98),(5.4,.43,.13),rose)
    boite((0,3.45,s*4),(.67,1,.14),rose)
    for a in (-1,1):boite((a,5.82,s*4.06),(.56,.16,.04),cyan)
finir('Caisson')
for r,c,h in [(6,or_,.04),(5.5,rose,.055),(4.9,'2f092e',.07)]:disque(0,h,0,r,c,40,True)
finir('Cible')
for j in range(22):
    h=.65+1.4*(sin(j*1.07)**2)
    boite((j-10.5,h/2,0),(.93,h,1.6),rose)
    boite((j-10.5,h,0),(.93,.22,1.65),or_)
boite((0,.08,1.16),(22,.12,.4),blanc)
finir('Onde')
# Platines, piste de danse, panneaux d'égaliseur et faisceaux de scène.
for x,z,r in [(-143,-148,26),(0,-512,20),(185,-388,18)]:
    for size,c,dy in [(1,nuit,0),(.98,cyan,.1),(.94,sombre,.2),(.8,violet,.3),(.77,sombre,.4),(.38,rose,.5),(.12,or_,.6)]:
        disque(x,2+dy,z,r*size,c,48,True)
boite((209,4.35,-102),(180,3,185),nuit)
for x in range(125,295,10):
    for z in range(-189,-9,10):
        boite((x,5.86,z),(9.7,.11,9.7),marine if (x+z)%20 else nuit)
for x,z,dx,dz in [(-282,-380,1,930),(403,-380,1,930),(60,84,686,1),(60,-843,686,1)]:
    boite((x,33,z),(dx,192,dz),sombre)
    for i in range(-30,31):
        a,b=x+dx*i/64,z+dz*i/64
        h=random.uniform(14,79)
        boite((a,h/2,b),(dx/85+2,h,dz/85+2),random.choice(['37215b','492775','26336b']))
        boite((a,h,b),(dx/85+3,1.3,dz/85+3),random.choice([rose,cyan,or_]))
boite((60,-49,-380),(690,2,950),'100924')
finir('Club')
for s in [-1,1]:
    for i in range(5):
        x,z=38*s,-293-i*29
        boite((x,19,z),(15,26,8),nuit)
        for y in [14,25]:
            for j,(r,c) in enumerate([(5.15,violet),(4.8,cyan if s<0 else rose),(4.48,sombre),(3.68,marine),(1.6,violet)]):
                disque(x,y,z+4.1+j*.12,r,c)
finir('Enceintes')
for k in range(9,len(route),15):
    p,u,w=coupe(k)
    if route[k][4] in (FOURCHE,PONT) or route[k][4]>=FETE:continue
    for s in (-1,1):
        pos=p+u*s*(w+3.6)
        if any((pos-autre).length<18 for autre in pts):continue
        boite(pos+Y*4,(2,11,2),nuit)
        for h in (1,6,8):boite(pos+Y*h,(2.25,.68,2.25),rose if s==1 else cyan)
        q=pos+Y*9
        r=q+Y*62+u*random.uniform(-35,35)
        face([q-u*.32,q+u*.32,r+u*3,r-u*3],random.choice([violet,cyan,rose]))
finir('Spots')
for i in range(24):
    for j in range(12):
        def facette(a,b):
            t=tau*a/24;v=pi*(b/12-.5)
            return (cos(t)*cos(v),sin(v),sin(t)*cos(v))
        face([facette(i,j),facette(i,j+1),facette(i+1,j+1),facette(i+1,j)],random.choice([cyan,blanc,'909be9',violet,rose]))
finir('Disco')
bpy.context.scene.frame_set(1)
bpy.ops.export_scene.gltf(filepath=str(dest/'club.glb'),export_animations=False,export_apply=True)

# Mise en scène de travail. Le glTF conserve les pivots neutres ci-dessus
# pour que la physique de Course commande la pose sur chaque machine.
dj=bpy.data.objects['Alpinus']
def copier(original,parent=None):
    double=original.copy()
    double.animation_data_clear()
    bpy.context.collection.objects.link(double)
    double.parent=parent
    for enfant in original.children:
        copier(enfant,double)
    return double
porteur=copier(dj)
porteur.name='Alpinus 67'
dj.location=(0,512,0);dj.scale=(54,54,54);dj.rotation_euler.z=pi
porteur.location=(239,388,33);porteur.scale=(100,63,62);porteur.rotation_euler.z=-pi/2
for acteur in (dj,porteur):
    for obj in acteur.children:
        if not obj.name.startswith(('Gauche','Droite')): continue
        cote=-1 if obj.name.startswith('Gauche') else 1
        obj.animation_data_clear()
        obj.scale.y=3 if acteur==dj else 1.92
        for t in range(0,456,3):
            age=(t%114)/30
            if acteur==porteur:
                angle=.034+cote*.014*2.65*sin(t*1.35/30)
            elif (t//114)%2==(0 if cote==1 else 1):
                angle=.096+.148*min(age/.82,1)-.202*min(max(0,(age-.88)/.27),1)+.054*min(max(0,(age-1.15)/.37),1)
            else: angle=.096
            obj.rotation_euler.x=angle
            obj.keyframe_insert('rotation_euler',frame=t+1)
for i in range(6):
    danseur=bpy.data.objects['Public'+str(i)]
    for t in range(0,456,4):
        danseur.location=(253+i*3,223,.45*abs(sin(t*4/30+i)))
        danseur.keyframe_insert('location',frame=t+1)
bpy.data.objects['Disco'].location=(0,338,63)
bpy.data.objects['Disco'].scale=(14,14,14)
bpy.data.objects['Caisson'].location=(-143,148,44)
bpy.data.objects['Cible'].location=(-143,190,3)
bpy.data.objects['Onde'].location=(-11,363,12)
bpy.data.objects['Note'].location=(-54,66,15)
bpy.data.objects['Note'].rotation_euler.z=pi/2
rampe=bpy.data.objects['Rampe']
rampe.location=(185,468,56)
copier(rampe).location=(185,348,56)
bpy.data.objects['Bascule'].location=(185,428,56)
bpy.context.scene.render.fps=30
bpy.context.scene.frame_end=456
bpy.context.scene.frame_set(21)
bpy.ops.wm.save_as_mainfile(filepath=str(base/'Club.blend'),compress=True)
