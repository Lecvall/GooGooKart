"""Depuis la racine du dépôt : /snap/bin/blender -b --python outils/blender/mine/modeliser.py

Génère un GLB par pièce dans goo-goo-kart/assets/arenes/mine, chacun avec ses
volumes de collision. La disposition des pièces vit dans mine.tscn : relancer
ce script remplace les modèles, jamais leur placement. Pour ne régénérer que
certaines pièces : ... --python outils/blender/mine/modeliser.py -- galerie
"""
import math
import random
import sys
from pathlib import Path
import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
sys.path.insert(0, str(Path(__file__).resolve().parent))
from faces_coplanaires import nettoyer
import pieces
from collisions import FORMES

random.seed(81)
dossier = Path(__file__).resolve().parents[3] / "goo-goo-kart/assets/arenes/mine"
sommets, faces, teintes, etiquettes = [], [], [], []
# Pièce qui reçoit les faces dessinées, et pièces à régénérer (toutes par défaut).
piece = "cuvette"
choisies = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
def face(points, couleur, nuance=1):
    # Coordonnées du plan Godot (est, sud, hauteur) vers Blender.
    debut = len(sommets)
    sommets.extend((x, -z, h) for x, z, h in points)
    faces.append(tuple(range(debut, debut + len(points))))
    teintes.append(tuple(min(1, (int(couleur[i:i+2],16)/255)**2.2 * nuance) for i in (0,2,4))+(1,))
    etiquettes.append(piece)

def prisme(base, bas, haut, couleur, dessus=None):
    a = [(x,z,bas) for x,z in base]
    b = [(x,z,haut) for x,z in base]
    face(b, dessus or couleur)
    for i in range(len(a)):
        face([a[i-1],a[i],b[i],b[i-1]], couleur, random.uniform(.75,1.05))

def boite(x,z,h,l,p,t,c):
    prisme([(x-l/2,z-p/2),(x-l/2,z+p/2),(x+l/2,z+p/2),(x+l/2,z-p/2)],h,h+t,c)

def poutre(a,b,largeur,c,ep=None,*, debut=True, fin=True):
    a,b=Vector(a),Vector(b)
    axe=(b-a).normalized()
    u=axe.cross(Vector((0,0,1)))
    if u.length < .01: u=Vector((1,0,0))
    u.normalize()
    v=axe.cross(u).normalized()*(ep or largeur)/2
    u*=largeur/2
    r=[a-u-v,a+u-v,a+u+v,a-u+v]
    s=[p+b-a for p in r]
    for i in range(4): face([r[i-1],r[i],s[i],s[i-1]],c)
    if fin: face(s,c)
    if debut: face(r,c)

def roche(x,z,bas,r,h,c,n=7):
    phase=random.random()
    tour=[(math.cos(i*math.tau/n+phase)*random.uniform(.9,1.1),math.sin(i*math.tau/n+phase)*random.uniform(.9,1.1)) for i in range(n)]
    couronnes=[[(x+a*r*k,z+b*r*k,bas+v+h*random.uniform(-.045,.045)) for a,b in tour] for k,v in [(1,0),(.96,h*.82),(.90,h*.93),(.77,h)]]
    for a,b in zip(couronnes,couronnes[1:]):
        for i in range(n): face([a[i-1],a[i],b[i],b[i-1]],c,random.uniform(.82,1.04))
    face(couronnes[-1],c,1.18)

bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete()
pigments=bpy.data.materials.new("Pigments")
pigments.use_nodes=True
attr=pigments.node_tree.nodes.new('ShaderNodeVertexColor')
attr.layer_name="Pigments"
pigments.node_tree.links.new(attr.outputs['Color'],pigments.node_tree.nodes.get('Principled BSDF').inputs['Base Color'])

def exporter(nom, origine=(0,0,0), volumes=(), etiquette=None, propre=True):
    """Exporte les faces de la pièce « etiquette » (toutes si None), ramenées à
    leur origine du repère Godot, avec les volumes nommés de collisions.py."""
    if choisies and nom not in choisies:
        return
    ox,oy,oz=origine
    points,polygones,couleurs=[],[],[]
    for indices,teinte,nom_piece in zip(faces,teintes,etiquettes):
        if etiquette is None or nom_piece==etiquette:
            debut=len(points)
            points.extend([sommets[i][0]-ox,sommets[i][1]+oz,sommets[i][2]-oy] for i in indices)
            polygones.append(tuple(range(debut,len(points))))
            couleurs.append(teinte)
    if propre:
        nettoyer(points,polygones,couleurs)
    mesh=bpy.data.meshes.new(nom)
    mesh.from_pydata(points,[],polygones)
    # Les faces sont dessinées des deux côtés (également les pans ouverts des décors).
    obj=bpy.data.objects.new(nom,mesh)
    bpy.context.collection.objects.link(obj)
    col=mesh.color_attributes.new(name="Pigments",type='BYTE_COLOR',domain='CORNER')
    for poly,teinte in zip(mesh.polygons,couleurs):
        for i in poly.loop_indices: col.data[i].color=teinte
    mesh.materials.append(pigments)
    formes=[pieces.volume(n, pieces.decaler(pts, origine)) for n,pts in FORMES
            if any(n.startswith(prefixe) for prefixe in volumes)]
    pieces.exporter(dossier/(nom+'.glb'), [obj]+formes)

def vider():
    for liste in (sommets,faces,teintes,etiquettes): liste.clear()

# Déforme uniquement les surfaces de terrain et les structures longues.
SX, SZ = 48 / 41, 39 / 31
GX, GZ = 48 / 76, 39 / 56

def dilater(debut, fx, fz):
    sommets[debut:] = [(fx(x), -fz(-nord), h) for x, nord, h in sommets[debut:]]

def galerie(z):
    return (-34 + (z + 18) * 1.45) * GZ

# Dalles de basalte : cellules de Voronoï découpées sur le contour octogonal.
contour=[(-34,-31),(34,-31),(41,-23),(41,22),(33,30),(-33,30),(-41,22),(-41,-23)]
def couper(poly,a,b,k):
    sortie=[]
    for i,q in enumerate(poly):
        p=poly[i-1]
        dp=a*p[0]+b*p[1]-k; dq=a*q[0]+b*q[1]-k
        if (dp<0)!=(dq<0):
            t=dp/(dp-dq)
            sortie.append((p[0]+t*(q[0]-p[0]),p[1]+t*(q[1]-p[1])))
        if dq<=0: sortie.append(q)
    return sortie
prisme(contour,-1.7,-.045,'483344')
graines=[(x+random.uniform(-1.4,1.4),z+random.uniform(-1.4,1.4)) for x in range(-42,45,4) for z in range(-32,34,4)]
for x,z in graines:
    poly=contour
    for u,v in graines:
        if (u,v)!=(x,z) and abs(x-u)<13 and abs(z-v)<13:
            poly=couper(poly,u-x,v-z,(u*u+v*v-x*x-z*z)/2)
    if poly:
        cx=sum(p[0] for p in poly)/len(poly); cz=sum(p[1] for p in poly)/len(poly)
        if random.random()<.24:
            a,b=poly[0],poly[1]
            mx=(a[0]+b[0])*.5+.08; mz=(a[1]+b[1])*.5-.04
            poutre((*a,.012),(mx,mz,.012),.065,'ff8819',.008)
            poutre((mx,mz,.012),(*b,.012),.047,'ffaf33',.008)
        face([(cx+(a-cx)*.989,cz+(b-cz)*.989,0) for a,b in poly],random.choice(['414352','505060','464655','393c48','595869']))
# Lave, veines incandescentes et falaises concentriques.
prisme([(76*math.cos(i*math.tau/64), 59*math.sin(i*math.tau/64)) for i in range(64)],-2.35,-2.15,'ff5312')
for i in range(220):
    x=random.uniform(-80,80);z=random.uniform(-70,70)
    if (abs(x)<32 and abs(z)<30) or (x/73)**2+(z/57)**2>1: continue
    l=random.uniform(.8,5);w=random.uniform(.15,.55)
    face([(x-l,z,-2.105),(x,z-w,-2.105),(x+l,z+.25,-2.105),(x,z+w,-2.105)],random.choice(['ffac15','ffe24a','e33512']))
for i in range(300):
    a=random.uniform(0,math.tau); rayon=random.uniform(1,1.58)
    x=math.cos(a)*53*rayon;z=math.sin(a)*44*rayon
    if abs(x)<45 and abs(z)<35: continue
    h=(rayon-1)*21+random.uniform(2,7)
    roche(x,z,-2.5,random.uniform(1.7,4.2),h,random.choice(['49455c','50485c','3c394e','554b5e','363547']))
    if i%12==0:
        boite(x,z+1.9,-2,1.1,.12,h-1,'ff8617')
# Quais maçonnés, balises et marquages jaunes.
dilater(0, lambda x: x*SX, lambda z: z*SZ)

def lampe(x,z,h):
    boite(x,z,h,.66,.66,1.15,'4d3643')
    boite(x,z,h+1.1,.70,.70,.88,'fff089')
    boite(x,z,h+1.98,.96,.96,.18,'754631')
contour = [(x*SX, z*SZ) for x,z in contour]
for i,(x,z) in enumerate(contour):
    u,v=contour[i-1];d=math.hypot(u-x,v-z);n=math.ceil(d/4.5)
    for j in range(n):
        def point(t,h): return (x+(u-x)*t,z+(v-z)*t,h)
        milieu = (j+.5)/n
        if (i == 5 and .34 < milieu < .66) or (i in (3,7) and .42 < milieu < .58):
            continue
        poutre(point(j/n,-.34),point((j+.98)/n,-.34),1.45,'544f60',1.90)
        poutre(point(j/n,.69),point((j+.98)/n,.69),1.58,'78727f',.18)
        if j%8 in [2,3,4,5]:
            poutre(point(j/n,.80),point((j+.98)/n,.80),1.52,'262634',.12)
            tx,tz=(u-x)/d,(v-z)/d
            nx,nz=-tz,tx
            for t in [.18,.68]:
                px,pz,_=point((j+t)/n,.84)
                face([(px+tx*a+nx*b,pz+tz*a+nz*b,.837) for a,b in
                      [(-.56,-.74),(.04,-.74),(.55,.74),(-.05,.74)]],'f2bc38')
        if j%3==0:
            px,pz,_=point(j/n,0)
            for k in range(3):
                roche(px*1.07+random.random(),pz*1.07+random.random(),random.uniform(-1,2),.065,random.uniform(.13,.31),'ffbd32',4)
        if j%5==1: lampe(*point(j/n,.79))
        if j%8 in [2,3,4]:
            px,pz,_=point(j/n,.02)
            poutre((px*.967,pz*.967,.035),(px*.988+.36,pz*.988,.035),.75,'efae39',.012)
# Rails des wagonnets et portiques aux entrées.
for x in range(-60,61,3): boite(x,0,.015,.6,3.8,.11,'634551')
for z in [-1.23,1.23]: boite(0,z,.13,122,.20,.12,'b8a2a3')
for x in [-51.8,51.8]:
    for z in [-2.7,2.7]:
        boite(x,z,-1,1,1,5.3,'775044'); lampe(x,z,4.35)
    boite(x,0,4,.9,6.6,.72,'9e6953')
# Galerie charpentée : trois rangs de poutres, jambages, équerres et toit en tôles.
piece = "galerie"
debut_galerie = len(sommets)
boite(0,-24,3.65,66,12,.35,'a87760')
for x in range(-32,33,8):
    for z in [-29,-18.5]:
        boite(x,z,-.1,1.0,1.0,8.35,'815743')
        for s in [-1,1]:
            poutre((x,z,2),(x+s*1.65,z,3.66),.39,'a97451')
            poutre((x,z,6.3),(x+s*1.65,z,8),.37,'a97451')
        lampe(x,z,6.18)
    boite(x,-24,8,.64,13,.4,'825b49')
for z in [-29,-18.6]:
    boite(0,z,7.95,66,.64,.48,'ac7954')
    boite(0,z,3.34,66,.58,.5,'795044')
for i in range(83): boite(-32.8+i*.8,-25.5,8.44,.79,9,.14,random.choice(['80627c','725770','96757c']))
for i in range(82): boite(-32.6+i*.8,-24,3.97,.785,12,.065,random.choice(['a27c6d','956d61','ad8676']))
dilater(debut_galerie, lambda x: x*1.65*GX, galerie)
# Chaque rampe, ses lisses et ses chevrons forment une pièce : du pied (y=0)
# au raccord avec la galerie, 4 m plus haut et 16,7 m au nord.
for x in [-50*GX,50*GX]:
    piece = "rampe_ouest" if x < 0 else "rampe_est"
    debut_rampe = len(sommets)
    for i in range(26):
        z=-34+(i+.5)*24/26
        a,b=z-12/26,z+12/26
        poutre((x,a,(-10-a)/6),(x,b,(-10-b)/6),9,
               random.choice(['91778a','987d8a','a08791']),.12,debut=i == 0,fin=i == 25)
    for signe in [-1,1]:
        xx=x+signe*4.68
        for z in [-32,-25,-18,-11]:
            h=(-10-z)/6
            boite(xx,z,h,.36,.36,1.12,'795040')
            boite(xx,z,h+1.12,.43,.43,.14,'ffaf31')
        poutre((xx,-34,5.06),(xx,-10,1.06),.20,'ba8050')
        poutre((xx,-34,4.23),(xx,-10,.23),.35,'c09779')
    for z in [-16,-22,-28]:
        h=(-10-z)/6+.10
        for signe in [-1,1]:
            poutre((x+signe*1.6,z+.85,h-.09),(x,z-.55,h+.14),.52,'ffc447',.035)
    dilater(debut_rampe, lambda x: x, lambda z: z*GZ)
piece = "galerie"
# Quatre îlots de colonnes prismatiques.
ILOTS = [(-12,-10),(13,-10),(-23,13),(20,15)]
for k,(x,z) in enumerate(ILOTS,1):
    piece = f"colonnes_{k}"
    for j in range(8):
        roche(x*SX+(j%4-1.5)*1.6,z*SZ+(j//4-.5)*2+random.uniform(-.27,.27),0,1.56,random.uniform(2.4,4),random.choice(['5c4860','73586e','52415f']),6)
# Cascades sur les falaises du fond et stocks de minerai sous l'auvent.
piece = "cuvette"
for sens in [-1,1]:
    x,z=sens*46*SX,-10*SZ
    roche(x,z,-2.5,4.6,14,'494658',8)
    for j in range(11):
        lateral=(j-5)*.37
        couleur=['ff7418','ffab24','ffcb42','ff881e'][j%4]
        trajet=[(x-sens*2,z+lateral,10.6),(x-sens*4.4,z+lateral,9.7),
                (x-sens*5,z+lateral*1.04,3.8),(x-sens*5.7,z+lateral*1.14,-2.08)]
        for a,b in zip(trajet,trajet[1:]): poutre(a,b,.43,couleur,.18)
piece = "galerie"
debut_stocks = len(sommets)
for x in [-14,-4,6,16]:
    x *= 1.65*GX
    for dx in [-1.4,1.4]:
        for dz in [-.91,.91]: roche(x+dx,-19.85+dz,4.04,.43,.65,'382e36',8)
    for j in range(3):
        boite(x,-19.85,4.49+j*.3,3.8+j*.25,2.1+j*.16,.30,['84563d','ae794a','583e38'][j])
    for j in range(16):
        roche(x+random.uniform(-1.65,1.65),-19.85+random.uniform(-.7,.7),5.38,
              random.uniform(.40,.68),random.uniform(.55,1.18),random.choice(['ffa52a','ff7922','ffcd55']),5)
dilater(debut_stocks, lambda x: x, lambda z: galerie(-19.85) + z + 19.85)
# Éboulis au pied des falaises et colonnes jointives ferment l'horizon.
piece = "cuvette"
debut_falaises = len(sommets)
for i in range(176):
    a=i*math.tau/176
    x,z=78*math.cos(a),60*math.sin(a)
    roche(x,z,-2.5,random.uniform(2,3.8),random.uniform(8,15),'513951',6)
for i in range(120):
    a=random.random()*math.tau
    x,z=math.cos(a)*53,math.sin(a)*44
    if abs(x)>42 or abs(z)>33:
        roche(x,z,-2.25,random.uniform(.5,1.8),random.uniform(.5,2.4),'66485c',6)
dilater(debut_falaises, lambda x: x*SX, lambda z: z*SZ)
piece = "galerie"
debut_galerie = len(sommets)
for x in range(-32,33,8):
    for z in [-18.5,-29]:
        poutre((x-.34,z,6.15),(x+.34,z,6.15),.9,'634150',.20)
        boite(x,z+.41,6.35,.49,.5,.75,'ffd163')
        boite(x,z+.41,7.10,.64,.65,.14,'6b4c42')
# La rambarde arrière laisse libres les deux débouchés des rampes.
for x in range(-32,32,8):
    for h in [4.57,5.25]:
        poutre((x,-29,h),(x+8,-29,h),.37,'9f6946')
dilater(debut_galerie, lambda x: x*1.65*GX, galerie)
# Plateau, bords, balises, rails, cascades et falaises ; puis la galerie et ses
# rampes, et les îlots de colonnes, chacun autour de son centre.
exporter('cuvette', volumes=["Sol","Bord","Balise"], etiquette="cuvette")
GALERIE = (0, 0, galerie(-24))
exporter('galerie', GALERIE, ["Galerie","Pilier","FondGalerie","Stock"], "galerie")
for nom, x, volumes in [("rampe_ouest", -50*GX, ["Rampe1","Lisse1","Lisse2"]),
                        ("rampe_est", 50*GX, ["Rampe2","Lisse3","Lisse4"])]:
    exporter(nom, (x, 0, -10*GZ), volumes, nom)
for k,(x,z) in enumerate(ILOTS,1):
    exporter(f'colonnes_{k}', (x*SX, 0, z*SZ), [f"Couvert{k}"], f"colonnes_{k}")
vider()
# Wagon à benne évasée, roues cerclées, chargement de cristaux ardents.
def ellipsoide(x,z,h,rx,rz,rh,c):
    anneaux=[]
    for j in range(9):
        lat=math.pi*(j/8-.5)
        anneaux.append([(x+rx*math.cos(lat)*math.cos(i*math.tau/16),
                         z+rz*math.cos(lat)*math.sin(i*math.tau/16),h+rh*math.sin(lat)) for i in range(16)])
    for bas,haut in zip(anneaux,anneaux[1:]):
        for i in range(16): face([bas[i-1],bas[i],haut[i],haut[i-1]],c)
for rose in [True,False]:
    teinte='d14a84' if rose else '8492aa'
    sens=-1 if rose else 1
    for x in [-1.22,1.22]:
        for z in [-1.19,1.19]:
            for rayon,dep,c in [(.53,.19,'473746'),(.27,.22,'bd8151')]:
                ring=[(x+rayon*math.cos(j*math.tau/12),z+math.copysign(dep,z),.7+rayon*math.sin(j*math.tau/12)) for j in range(12)]
                face(ring,c)
    boite(0,0,.72,3.7,2.4,.4,'533642')
    for i in range(5): boite(0,0,1.1+i*.25,3.3+i*.16,2.05+i*.12,.25,teinte if i%2 else ('ad4274' if rose else '718198'))
    boite(0,0,2.32,4.18,2.73,.19,'d09554')
    for i in range(26): roche(random.uniform(-1.64,1.64),random.uniform(-.91,.91),2.48,random.uniform(.29,.64),random.uniform(.28,.92),random.choice(['ff6420','ffad22','ffcf35']),5)
    # Museau, yeux et gueule se lisent de profil depuis le centre de la cuvette.
    ellipsoide(sens*1.7,.12,1.98,.8,1.29,1.02,teinte)
    for cote in [-1,1]:
        ellipsoide(sens*1.98,cote*.91,2.7,.44,.46,.49,'fff2d6')
        ellipsoide(sens*2.15,cote*1.24,2.72,.20,.16,.24,'241c30')
        ellipsoide(sens*2.17,cote*1.35,2.81,.062,.047,.07,'ffffef')
        if rose:
            ellipsoide(sens*1.95,cote*1.22,1.77,.62,.13,.36,'401b36')
            for j in range(4):
                x=sens*(1.55+j*.22)
                face([(x-.09,cote*1.36,1.96),(x+.09,cote*1.36,1.96),(x,cote*1.37,1.70)],'fff1da')
        for x in [-1.25,0,1.25]:
            ellipsoide(x,cote*1.36,2.13,.1,.065,.1,'ffc463')
    if not rose:
        for i in range(6):
            roche(2.28+i*.10,0,2.35+i*.13,.43*(1-i/7),.20,'ffbf47',7)
    exporter('wagonnet' if rose else 'rhinoceros', propre=False)
    vider()
