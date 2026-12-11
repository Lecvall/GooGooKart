"""Depuis la racine : blender -b --python outils/blender/lac/modeliser.py

Génère les GLB du Lac dans goo-goo-kart/assets/arenes/lac, chacun avec ses
volumes de collision : le cirque (paysage, patinoire et berges), les quatre blocs
de glace et les deux tremplins. La disposition vit dans lac.tscn : relancer ce
script remplace les modèles, jamais leur placement. Les sols de glace et de neige,
l'eau et les déclencheurs des blocs restent des nœuds de lac.tscn.
"""
import math
import random
import sys
from pathlib import Path

import bpy
from mathutils import Matrix

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import pieces

racine = Path(__file__).resolve().parents[3] / "goo-goo-kart"
hasard = random.Random(1837)
uniforme = hasard.uniform
tau = math.tau
cos, sin = math.cos, math.sin
bpy.ops.wm.read_factory_settings(use_empty=True)
sommets, faces, couleurs = [], [], []
# Volumes de collision de la pièce en cours : (nom, points du repère Godot).
volumes = []
sortie = racine / "assets/arenes/lac"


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
    volumes.append((nom, points))


def objet(nom, materiau="Palette"):
    mesh = bpy.data.meshes.new(nom)
    mesh.from_pydata(sommets, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(nom, mesh)
    bpy.context.collection.objects.link(obj)
    attr = mesh.color_attributes.new(name="Palette", type="BYTE_COLOR", domain="POINT")
    for entree, couleur in zip(attr.data, couleurs):
        entree.color_srgb = tuple(int(couleur[i:i+2],16)/255 for i in (0,2,4))+(1,)
    # Godot remplace ces matériaux par palette.tres et glace.tres (voir lac.tscn).
    mat = bpy.data.materials.get(materiau)
    if mat is None:
        mat = bpy.data.materials.new(materiau)
        mat.use_nodes = True
        noeud = mat.node_tree.nodes.new('ShaderNodeVertexColor')
        noeud.layer_name = "Palette"
        mat.node_tree.links.new(noeud.outputs['Color'], mat.node_tree.nodes.get('Principled BSDF').inputs['Base Color'])
    mesh.materials.append(mat)
    sommets.clear()
    faces.clear()
    couleurs.clear()
    return obj


def piece(nom, origine):
    """Exporte les faces en cours comme une pièce centrée sur son origine
    (repère Godot), avec les volumes accumulés depuis la pièce précédente."""
    ox, oy, oz = origine
    obj = objet(nom)
    obj.data.transform(Matrix.Translation((-ox, oz, -oy)))
    formes = [pieces.volume(n, pieces.decaler(p, origine)) for n, p in volumes]
    volumes.clear()
    pieces.exporter(sortie / f"{nom.lower()}.glb", [obj] + formes)


neige = ["ecf5ff","e3efff","f6faff","cfddf8"]
pierre = ["7986aa","8299b6","657e98","9fa6b6"]
bleus = ["38aeed","238bcc","71d4fb","56b7ed"]
n = 40
trou, glace, bord, dehors = [], [], [], []
for i in range(n):
    a = tau*i/n
    r = uniforme(.87,1.12)
    trou.append((13*r*cos(a),0,8.8*r*sin(a)))
    glace.append((43.8*cos(a),0,34.9*sin(a)))
    bord.append((48*cos(a),0,39*sin(a)))
    dehors.append((52*cos(a),uniforme(.9,1.7),43*sin(a)))
# Les sols de glace (groupe « sol_glace ») et de neige sont des collisions
# concaves de lac.tscn, entre « trou », « glace » et « bord ».
ceinture(trou, glace, ["90caff"])
objet("Patinoire", "Glace")

# La hauteur visible de la lèvre épouse le garde périphérique continu.
levre = [(x, 1.22, z) for x, _, z in bord]
ceinture(glace, bord, neige)
ceinture(bord, levre, neige)
ceinture(levre, dehors, neige)
for i in range(n):
    j = (i + 1) % n
    mur = [bord[i], bord[j], dehors[j], dehors[i]]
    convexe("Berge", [(x, -.2, z) for x, _, z in mur] + [(x, 4, z) for x, _, z in mur])
berges = volumes[:]
volumes.clear()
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
for indice, (x, z) in enumerate([(-23, -10), (23, -11), (-23, 10), (23, 12)], 1):
    relief = sommets[:], faces[:], couleurs[:]
    sommets.clear()
    faces.clear()
    couleurs.clear()
    dx,dz=4.2,2.1
    contour=[(-dx+.65,-dz),(dx-.8,-dz),(dx,-dz+.55),(dx,dz-.55),(dx-.6,dz),(-dx+.7,dz),(-dx,dz-.55),(-dx,-dz+.7)]
    anneaux=[[(x+a*s,y,z+b*s) for a,b in contour] for s,y in [(.94,0),(1,.27),(.96,2.35),(.89,2.66)]]
    convexe("Volume", [point for anneau_bloc in anneaux for point in anneau_bloc])
    for k in range(3):
        ceinture(anneaux[k],anneaux[k+1],bleus if k!=2 else ["b9f4ff","97e7ff"])
    disque(anneaux[-1],"abe6ff")
    for k in range(10):
        # Répartit les dix veines sans superposer leurs pointes.
        xx=x-3.3+k*.64+uniforme(0,.1)
        face([(xx,2.695,z+1.55),(xx+.07,2.695,z+1.55),(xx+.47,2.695,z-.9)],"defbff")
        zz=z+dz-.02
        face([(xx,2.28,zz),(xx+.14,2.28,zz),(xx-.35,1.05,zz+.05)],"a6edff")

    piece(f"Bloc_{indice}", (x, 0, z))
    sommets[:], faces[:], couleurs[:] = relief

# Deux bourrelets de neige : l'approche monte vers la berge, puis redescend.
for signe in [-1, 1]:
    relief = sommets[:], faces[:], couleurs[:]
    sommets.clear()
    faces.clear()
    couleurs.clear()

    def rampe(x, t, h=0):
        return (x, 1.2 * t + h, signe * (27.5 + 7 * t))

    haut = [rampe(-4.65, 0), rampe(4.65, 0), rampe(4.65, 1), rampe(-4.65, 1)]
    retour = [haut[3], haut[2], (4.65, 0, signe * 38.4), (-4.65, 0, signe * 38.4)]
    for tablier in (haut, retour):
        convexe("Tremplin", tablier + [(x, -.12, z) for x, _, z in tablier])
        for i, a in enumerate(tablier):
            b = tablier[(i + 1) % len(tablier)]
            teinte = hasard.choice(["acc7e7"])
            if abs(a[1]-1.2) > 1e-6 or abs(b[1]-1.2) > 1e-6:
                face([(a[0], -.03, a[2]), a, b, (b[0], -.03, b[2])], teinte)
        face(tablier, "f3f6ff")
    for x in [-3, -2.8, -1.1, 1.1, 2.8, 3]:
        face([rampe(x,.05,.035),rampe(x+.09,.08,.035),rampe(x+.09,.96,.035),rampe(x,.97,.035)],"bed9f2")
    for t in [.36, .55]:
        for cote in [-1, 1]:
            face([rampe(0,t+.17,.04),rampe(cote*1.45,t,.04),rampe(cote*1.45,t-.06,.04),rampe(0,t+.11,.04)],"89b8db")
    for x in [-4.6, 4.6]:
        x, y, z = rampe(x, 1)
        pied = anneau(x, y - .12, z, .25, .25, 6)
        sommet = anneau(x, y + 1.6, z, .25, .25, 6)
        convexe("Fanion", pied + sommet)
        ceinture(anneau(x,y,z,.09,.09,5),anneau(x,y+1.6,z,.09,.09,5),["bc8652"])
        face([(x,y+1.57,z),(x+1.25,y+1.34,z+.23),(x,y+.98,z)],"ff6e2d")
    piece("Tremplin_nord" if signe < 0 else "Tremplin_sud", (0, 0, signe * 31))
    sommets[:], faces[:], couleurs[:] = relief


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
    x,z=49*cos(a),40*sin(a)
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
    x,z=(55+d)*cos(a),(46+d)*sin(a)
    rocher(x,-.1,z,uniforme(1.4,4.7),uniforme(1.7,4.1),uniforme(1.3,3.6),pierre)
    if i%2==0:
        sapin(x,1.5,z,uniforme(3.2,9))
for i in range(55):
    a=uniforme(0,tau)
    d=uniforme(13,42)
    sapin((48+d)*cos(a),-.5,(39+d)*sin(a),uniforme(7,16))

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
# Le cirque réunit le paysage, la patinoire et les berges (et leurs collisions).
for nom, points in berges:
    pieces.volume(nom, points)
pieces.exporter(sortie / "cirque.glb", list(bpy.data.objects))
