"""Depuis la racine : blender -b --python outils/blender/lac/modeliser.py."""
import math
import random
from pathlib import Path

import bpy

racine = Path(__file__).resolve().parents[3] / "goo-goo-kart"
hasard = random.Random(1837)
uniforme = hasard.uniform
tau = math.tau
cos, sin = math.cos, math.sin
bpy.ops.wm.read_factory_settings(use_empty=True)
sommets, faces, couleurs = [], [], []
collisions = []
ressources = []
noeuds = []


def face(points, teinte):
    debut = len(sommets)
    sommets.extend((x, -z, y) for x, y, z in points)
    faces.append(tuple(range(debut, len(sommets))))
    couleurs.extend([teinte] * len(points))


def ceinture(bas, haut, palette):
    for i in range(len(bas)):
        j = (i + 1) % len(bas)
        face([bas[i], haut[i], haut[j], bas[j]], hasard.choice(palette))


def disque(anneau, couleur):
    face(list(reversed(anneau)), couleur)


def anneau(x, y, z, rx, rz, n, angle=0):
    return [(x+rx*cos(angle+i*tau/n), y, z+rz*sin(angle+i*tau/n)) for i in range(n)]


def convexe(nom, points):
    indice = len(collisions)
    valeurs = ", ".join(f"{v:.4f}" for p in points for v in p)
    ressources.append(f'[sub_resource type="ConvexPolygonShape3D" id="forme{indice}"]\npoints = PackedVector3Array({valeurs})')
    collisions.append(f'[node name="{nom}{indice}" type="CollisionShape3D" parent="Relief"]\nshape = SubResource("forme{indice}")')


def objet(nom):
    mesh = bpy.data.meshes.new(nom)
    mesh.from_pydata(sommets, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(nom, mesh)
    bpy.context.collection.objects.link(obj)
    attr = mesh.color_attributes.new(name="Palette", type="BYTE_COLOR", domain="POINT")
    for entree, couleur in zip(attr.data, couleurs):
        entree.color_srgb = tuple(int(couleur[i:i+2],16)/255 for i in (0,2,4))+(1,)
    mat = bpy.data.materials.new(nom)
    mat.use_nodes = True
    noeud = mat.node_tree.nodes.new('ShaderNodeVertexColor')
    noeud.layer_name = "Palette"
    mat.node_tree.links.new(noeud.outputs['Color'], mat.node_tree.nodes.get('Principled BSDF').inputs['Base Color'])
    mesh.materials.append(mat)
    sommets.clear()
    faces.clear()
    couleurs.clear()


neige = ["ecf5ff","e3efff","f6faff","cfddf8"]
pierre = ["7986aa","8299b6","657e98","9fa6b6"]
bleus = ["38aeed","238bcc","71d4fb","56b7ed"]
n = 40
trou, glace, bord, dehors = [], [], [], []
for i in range(n):
    a = tau*i/n
    r = uniforme(.87,1.12)
    trou.append((13*r*cos(a),0,8.8*r*sin(a)))
    glace.append((35.8*cos(a),0,25.9*sin(a)))
    bord.append((40*cos(a),0,30*sin(a)))
    dehors.append((44*cos(a),uniforme(.7,1.7),34*sin(a)))
for i in range(n):
    j = (i+1)%n
    dessus = [trou[i],trou[j],bord[j],bord[i]]
    convexe("Dalle", dessus+[(x,-1,z) for x,y,z in dessus])
    face([trou[i],trou[j],glace[j],glace[i]], "90caff")
objet("Patinoire")
ceinture(glace,bord,neige)
ceinture(bord,dehors,neige)
for i in range(n):
    j=(i+1)%n
    mur=[bord[i],bord[j],dehors[i],dehors[j]]
    convexe("Berge",mur+[(x,4,z) for x,y,z in mur])
bas=[(x,-1.25,z) for x,y,z in trou]
ceinture(bas,trou,bleus)
disque([(x*1.1,-.92,z*1.1) for x,y,z in trou],"063c77")


def rocher(x,y,z,rx,h,rz,palette,capuchon=True):
    a=uniforme(0,1)
    pied=anneau(x,y,z,rx*.83,rz*.83,7,a)
    milieu=anneau(x,y+.55*h,z,rx,rz,7,a+.08)
    haut=anneau(x+.12*rx,y+h,z,rx*.64,rz*.64,7,a)
    ceinture(pied,milieu,palette)
    ceinture(milieu,haut,neige if capuchon else palette)
    disque(haut,neige[0] if capuchon else palette[0])


# Fond enneigé continu qui relie les berges au pied des montagnes.
ceinture(dehors,anneau(0,-2,0,220,220,n),neige)
# Reflets courts et mobiles en apparence sur les eaux sombres.
for i in range(85):
    a=uniforme(0,tau)
    r=uniforme(.1,.98)
    x,z=11.2*r*cos(a),7.8*r*sin(a)
    largeur=uniforme(.12,.85)
    face([(x-largeur,-.895,z),(x,-.895,z-.055),(x+largeur,-.895,z),(x,-.895,z+.035)],hasard.choice(["318ebb","146098","226eaa"]))
# Glace flottante au-dessous de la lèvre, sans collision.
for i in range(32):
    a=uniforme(0,tau)
    r=uniforme(.4,.96)
    rocher(11*r*cos(a),-.91,7.6*r*sin(a),uniforme(.3,1.3),uniforme(.07,.22),uniforme(.3,.95),bleus)

# Quatre blocs stratifiés à coins cassés.
for x,z in [(-20,-8),(19,-10),(-20,10),(19,12)]:
    dx,dz=4.2,2.1
    contour=[(-dx+.65,-dz),(dx-.8,-dz),(dx,-dz+.55),(dx,dz-.55),(dx-.6,dz),(-dx+.7,dz),(-dx,dz-.55),(-dx,-dz+.7)]
    anneaux=[[(x+a*s,y,z+b*s) for a,b in contour] for s,y in [(.94,0),(1,.27),(.96,2.35),(.89,2.66)]]
    convexe("Bloc",anneaux[0]+anneaux[-1])
    for k in range(3):
        ceinture(anneaux[k],anneaux[k+1],bleus if k!=2 else ["b9f4ff","97e7ff"])
    disque(anneaux[-1],"abe6ff")
    for k in range(10):
        xx=x+uniforme(-3.3,3.3)
        face([(xx,2.67,z+1.55),(xx+.07,2.67,z+1.55),(xx+.7,2.67,z-.9)],"defbff")
        zz=z+dz-.055
        face([(xx,2.28,zz),(xx+.14,2.28,zz),(xx-.35,1.05,zz+.05)],"a6edff")

# Rampes vers l'intérieur, fanions en haut et stries dans la neige.
for signe in [-1,1]:
    def rampe(x,t,h=0):
        return (x,1.45*t+h,signe*(28-7*t))
    haut=[rampe(-4.3,0),rampe(4.3,0),rampe(4.3,1),rampe(-4.3,1)]
    convexe("Tremplin",haut+[(x,-.1,z) for x,y,z in haut])
    ceinture([(x,-.03,z) for x,y,z in haut],haut,["acc7e7"])
    face(haut,"f3f6ff")
    for x in [-3,-2.8,-1.1,1.1,2.8,3]:
        face([rampe(x,.05,.02),rampe(x+.09,.08,.02),rampe(x+.09,.96,.02),rampe(x,.97,.02)],"bed9f2")
    for t in [.36,.55]:
        for cote in [-1,1]:
            face([rampe(0,t+.17,.03),rampe(cote*1.45,t,.03),rampe(cote*1.45,t-.06,.03),rampe(0,t+.11,.03)],"89b8db")
    for x in [-4.25,4.25]:
        xx,y,z=rampe(x,1)
        ceinture(anneau(x,y,z,.07,.07,5),anneau(x,y+1.6,z,.07,.07,5),["bc8652"])
        face([(x,y+1.57,z),(x+1.25,y+1.34,z+.23),(x,y+.98,z)],"ff6e2d")


def sapin(x,y,z,h):
    a=uniforme(0,tau)
    ceinture(anneau(x,y,z,h*.045,h*.045,4,a),anneau(x,y+h*.45,z,h*.035,h*.035,4,a),["846154"])
    for base,large,pointe in [(.16,.27,.68),(.39,.21,.84),(.62,.15,1)]:
        bas=anneau(x,y+h*base,z,h*large,h*large,5,a)
        sommet=(x,y+h*pointe,z)
        for k in range(5):
            p,q=bas[k],bas[(k+1)%5]
            # Deux triangles par pan : la neige retombe en pointes inégales.
            t=uniforme(.21,.56)
            manteau=tuple(v+(w-v)*t for v,w in zip(p,sommet))
            face([p,manteau,q],hasard.choice(["287259","217356","389165"]))
            face([manteau,sommet,q],hasard.choice(["d5eff6","edf8fa","c1e3e9"]))
        a+=.37


# Clôture de rondins reliés par une corde fléchie.
def lien(p,q,rayon,palette):
    def section(point):
        x,y,z=point
        a=math.atan2(q[2]-p[2],q[0]-p[0])+math.pi/2
        return [(x+rayon*cos(t*tau/5)*cos(a),y+rayon*sin(t*tau/5),z+rayon*cos(t*tau/5)*sin(a)) for t in range(5)]
    ceinture(section(p),section(q),palette)


pieux=[]
for i in range(54):
    a=tau*i/54
    x,z=41*cos(a),31*sin(a)
    h=uniforme(1.7,2.05)
    pied=anneau(x,.18,z,.23,.23,7)
    haut=anneau(x,h,z,.19,.19,7)
    ceinture(pied,haut,["996e52","a97d5a","7d594a"])
    disque(haut,"fff7ed")
    pieux.append((x,h-.4,z))
for i,p in enumerate(pieux):
    q=pieux[(i+1)%len(pieux)]
    m=((p[0]+q[0])/2,(p[1]+q[1])/2-.35,(p[2]+q[2])/2)
    lien(p,m,.07,["947456"])
    lien(m,q,.07,["947456"])

for i in range(123):
    a=uniforme(0,tau)
    d=uniforme(0,14)
    x,z=(42+d)*cos(a),(32+d)*sin(a)
    rocher(x,-.1,z,uniforme(1.4,4.7),uniforme(1.7,4.1),uniforme(1.3,3.6),pierre)
    if i%2==0:
        sapin(x,1.5,z,uniforme(3.2,9))
for i in range(55):
    a=uniforme(0,tau)
    d=uniforme(13,42)
    sapin((40+d)*cos(a),-.5,(30+d)*sin(a),uniforme(7,16))

# Cirque alpin avec crêtes décentrées, couloirs rocheux et névés.
for i in range(34):
    a=tau*i/34
    d=uniforme(140,193)
    x,z=d*cos(a),d*sin(a)
    h=uniforme(17,44)
    r=uniforme(25,49)
    pied=anneau(x,-4,z,r,r,13,a)
    milieu=[(x+(xx-x)*.48,uniforme(.32,.68)*h,z+(zz-z)*.48) for xx,_,zz in pied]
    ceinture(pied,milieu,["7f9cbb","8ca8c6","7892af","aec8de"])
    for k,p in enumerate(milieu):
        q=milieu[(k+1)%len(milieu)]
        arete = ((p[0]+x)*.5+(q[0]-p[0])*.25, h*.81, (p[2]+z)*.5+(q[2]-p[2])*.25)
        face([p,arete,q],hasard.choice(["98a9c5","7189ad","d8e5f4"]))
        face([p,(x+3,h,z-1),arete],hasard.choice(neige))
        face([arete,(x+3,h,z-1),q],hasard.choice(neige+["8fa6c3"]))
objet("CirqueAlpin")
bpy.ops.export_scene.gltf(filepath=str(racine/"assets/arenes/lac/cirque.glb"),export_format='GLB',export_yup=True)

for groupe,nom,positions,y in [
    ("points_reapparition","Depart",[(-26,-13),(-11,-22),(11,-22),(28,-12),(31,9),(12,22),(-12,22),(-31,8)],.12),
    ("points_cubes","Cube",[(-14,-14),(7,-16),(27,0),(4,16),(-14,16),(-27,0)],.6),
    ("emplacements_venerarbre","Souche",[(-30,-9),(30,-9),(22,18),(-21,19)],0)]:
    for i,(x,z) in enumerate(positions,1):
        noeuds.append(f'[node name="{nom}{i}" type="Marker3D" parent="." groups=["{groupe}"]]\nposition = Vector3({x}, {y}, {z})\nrotation = Vector3(0, {math.atan2(x,z):.6f}, 0)')

entete=(Path(__file__).parent/"scene.txt").read_text()
(racine/"arenes/lac/lac.tscn").write_text(entete.replace("%ZONE%", ", ".join(f"{v:.4f}" for h in [-1, 2] for x,_,z in glace for v in (x,h,z))).replace("%FORMES%","\n\n".join(ressources))+"\n\n"+"\n\n".join(collisions+noeuds)+"\n")
