"""Depuis la racine du dépôt : blender -b --python outils/blender/docks/modeliser.py."""
import math
import random
from pathlib import Path
import bpy
from mathutils import Vector

racine = Path(__file__).resolve().parents[3]
sortie = racine / "goo-goo-kart/assets/arenes/docks"
random.seed(73)
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete()
sommets, faces, teintes = [], [], []
or_ = "ffb517"
soleil = "ffcf52"
acier = "354853"
rouille = "9c563c"
rouge = "e04021"
bleu = "087e9d"
craie = "f1dbc0"


def face(points, couleur):
    debut = len(sommets)
    sommets.extend((x, -z, y) for x, y, z in points)
    faces.append(tuple(range(debut, debut + len(points))))
    teintes.append(couleur)


def boite(x, y, z, l, h, p, couleur, pente=0):
    coins = [(x+i*l/2, y+j*h/2+k*p*pente/2, z+k*p/2)
             for i, j, k in [(-1,-1,-1),(1,-1,-1),(1,-1,1),(-1,-1,1),
                             (-1,1,-1),(1,1,-1),(1,1,1),(-1,1,1)]]
    for indices in [(0,1,2,3),(7,6,5,4),(1,0,4,5),(2,1,5,6),(3,2,6,7),(0,3,7,4)]:
        face([coins[i] for i in indices], couleur)


def tige(a, b, rayon, couleur, n=8, fin=None):
    a, b = Vector(a), Vector(b)
    axe = (b-a).normalized()
    u = axe.orthogonal().normalized()
    v = axe.cross(u)
    cercle = [u*math.cos(i*math.tau/n)+v*math.sin(i*math.tau/n) for i in range(n)]
    bas = [a+r*rayon for r in cercle]
    haut = [b+r*(rayon if fin is None else fin) for r in cercle]
    face(bas[::-1], couleur)
    face(haut, couleur)
    for i in range(n):
        face([bas[i-1],bas[i],haut[i],haut[i-1]], couleur)


peinture = bpy.data.materials.new("Peinture mate")
peinture.use_nodes = True
palette = peinture.node_tree.nodes.new("ShaderNodeVertexColor")
palette.layer_name = "Palette"
surface = peinture.node_tree.nodes.get("Principled BSDF")
peinture.node_tree.links.new(palette.outputs["Color"], surface.inputs["Base Color"])
surface.inputs["Roughness"].default_value = 0.9


def exporter(nom):
    maillage = bpy.data.meshes.new(nom)
    maillage.from_pydata(sommets, [], faces)
    couleurs = maillage.color_attributes.new(name="Palette", type="BYTE_COLOR", domain="CORNER")
    for polygone, couleur in zip(maillage.polygons, teintes):
        rgba = tuple(int(couleur[i:i+2],16)/255 for i in (0,2,4))+(1,)
        for i in polygone.loop_indices:
            couleurs.data[i].color_srgb = rgba
    maillage.materials.append(peinture)
    objet = bpy.data.objects.new(nom,maillage)
    bpy.context.collection.objects.link(objet)
    objet.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(sortie / (nom+".glb")),use_selection=True,
                              export_vertex_color="ACTIVE",export_materials="EXPORT")
    objet.select_set(False)
    sommets.clear()
    faces.clear()
    teintes.clear()


def conteneur(x,y,z,l,p,c):
    h = 2.85
    boite(x,y+h/2,z,l,h,p,c)
    for signe in (-1,1):
        for i in range(round(l/.64)):
            xx=x-l/2+.38+i*.64
            teinte={"087e9d":"3993a1","e04021":"dc6348","ffb517":"f6bf50"}.get(c,"bc7651")
            # Nervure trapézoïdale, ouverte sur ses faces cachées.
            profil=[(xx-.13,z+signe*p/2),(xx-.065,z+signe*(p/2+.11)),
                    (xx+.065,z+signe*(p/2+.11)),(xx+.13,z+signe*p/2)]
            for (a,b),(d,e) in zip(profil,profil[1:]):
                points=[(a,y+.13,b),(d,y+.13,e),(d,y+h-.13,e),(a,y+h-.13,b)]
                face(points if signe>0 else points[::-1],teinte)
            if signe==1:
                face([(xx-.06,y+h+.01,z+p/2-.15),(xx+.06,y+h+.01,z+p/2-.15),
                      (xx+.06,y+h+.01,z-p/2+.15),(xx-.06,y+h+.01,z-p/2+.15)],teinte)
        for xx in (x-l/2+.13,x+l/2-.13):
            boite(xx,y+h/2,z+signe*p/2,.23,h,.19,c)
            for yy in (y+.15,y+h-.15):
                boite(xx,yy,z+signe*(p/2+.1),.14,.12,.02,acier)
        for yy in (y+.12,y+h-.12):
            boite(x,yy,z+signe*p/2,l,.18,.16,c)
        for zz in (-.32,.32):
            boite(x+signe*l/2,y+h/2,z+zz*p,.12,h-.25,.07,"abb1a6")
        boite(x-l*.35,y+2,z+signe*(p/2+.1),.85,.32,.02,craie)


# Dalles jointoyées et bord du quai.
boite(0,-1.7,0,88,3.34,64,"766f68")
for ligne in range(8):
    for colonne in range(11):
        x,z = -40+8*colonne,-28+8*ligne
        boite(x,-.027,z,7.96,.054,7.96,random.choice(["adb1a6","b6b9aa","aaac9e","b6b5a5"]))
        for _ in range(4):
            xx,zz=x+random.uniform(-3,3),z+random.uniform(-3,3)
            face([(xx,.004,zz),(xx+.14,.004,zz+.12),(xx+.42,.004,zz+.035)],"a59487")
for z in (-32,32):
    for x in range(-42,44,4):
        boite(x,-1.1,z,3.93,2.2,.45,"ac9982")
        boite(x,.014,z*.98,3.35,.025,.31,or_)
        tige((x,.03,z),(x,1.15,z),.14,soleil)
        # Main courante périphérique ; le côté sud reste franchissable en jeu.
        tige((x-2,.94,z),(x+2,.94,z),.11,soleil,8)
        if x%8==2:
            for i in range(12):
                a,b=i*math.tau/12,(i+1)*math.tau/12
                tige((x+1.04*math.cos(a),-1+1.04*math.sin(a),z*1.012),
                     (x+1.04*math.cos(b),-1+1.04*math.sin(b),z*1.012),.38,"292c3a")
# Fissures fines et reprises de béton entre les dalles.
for _ in range(90):
    x,z=random.uniform(-42,42),random.uniform(-30,30)
    direction=random.uniform(0,math.tau)
    for j in range(random.randint(2,5)):
        direction+=random.uniform(-.6,.6)
        dx,dz=math.cos(direction)*.72,math.sin(direction)*.72
        face([(x,.011,z),(x+dx,.011,z+dz),(x+dx+.035,.011,z+dz-.036),(x+.035,.011,z-.036)],"968b83")
        x,z=x+dx,z+dz
# Deux rangs de pierres en quinconce, faces maritimes.
for z in (-32.25,32.25):
    for rang in range(2):
        for i in range(25):
            x=-43+i*3.58+rang*.75
            # Face maritime taillée, lit de joint sombre entre les pierres.
            signe = 1 if z>0 else -1
            y=-.86-rang*1.52
            teinte=random.choice(["989fa0","a8aba5","92999e","b1b2a9"])
            boite(x,y,z,3.54,1.48,.65,"575e63")
            contour=[(-1.73,-.47),(-1.53,-.71),(1.54,-.71),(1.73,-.48),
                     (1.73,.46),(1.52,.70),(-1.50,.70),(-1.73,.49)]
            bord=[(x+u,y+v,z+signe*.34) for u,v in contour]
            avant=[(x+.94*u,y+.89*v,z+signe*random.uniform(.43,.48)) for u,v in contour]
            def parement(points,c):
                face(points if signe>0 else points[::-1],c)
            parement(avant,teinte)
            for k in range(8):
                parement([bord[k-1],bord[k],avant[k],avant[k-1]],
                         "c2c3b9" if k in (6,7) else "777f82")
for x in (-44,44):
    for z in range(-32,32,4):
        tige((x,0,z),(x,1.1,z),.15,or_)
        tige((x,.94,z),(x,.94,z+4),.11,soleil)
for x,z,l,p,c in [(-17,-14,18,5,bleu),(-18,-8,15,4.6,rouille),(11,-18,14,5,or_),
                    (15,8,16,5.6,bleu),(17,14,13,4.8,bleu),(-36,14,7,4,rouille)]:
    conteneur(x,0,z,l,p,c)
conteneur(-16,2.85,-14,14,4.8,rouge)
conteneur(-21,2.85,-8,8,4.5,or_)
conteneur(16,2.85,8,12,5,or_)
conteneur(17,2.85,14,10,4.5,rouge)
# Plateau ouest et chevrons peints sur le tablier incliné.
boite(-35,1,-14,9,2,16,bleu)
boite(-35,.94,-1,9,.12,10,"566371",-.2)
for x in (-39.25,-30.75):
    boite(x,1.02,-1,.3,.06,10,or_,-.2)
for z in (-4,-1,2):
    for s in (-1,1):
        pts=[(-35, z-1),(-35+s*2,z+.5),(-35+s*2,z+1.4),(-35,z-.1)]
        coords=[(x,1.02-(zz+1)*.2,zz) for x,zz in pts]
        face(coords if s<0 else coords[::-1],soleil)
# Cuves, bornes d'amarrage et accessoires de manutention.
for x in range(-40,44,10):
    for z in (-30,30):
        tige((x,0,z),(x,.24,z),.95,acier)
        tige((x,.24,z),(x,.85,z),.48,or_)
        tige((x,.85,z),(x,1.08,z),.73,soleil,14,.82)
        tige((x,1.08,z),(x,1.28,z),.82,soleil,14,.64)
        tige((x,1.28,z),(x,1.38,z),.64,soleil,14,.36)
# Défenses mobiles bicolores devant les piles et légère usure circulaire du béton.
for rayon in (13.7,14.05,15.2,15.55):
    for i in range(52):
        a,b=-1.85+i*.084,-1.85+(i+1)*.084
        face([(-2+r*math.cos(t),.009,3+.70*r*math.sin(t))
              for r,t in [(rayon,a),(rayon,b),(rayon+.09,b),(rayon+.09,a)]],"94867d")
# Baraque de manutention derrière le plateau.
boite(-35,3.55,-20,8.35,3.1,3.7,"247f9e")
boite(-35,5.16,-20,9.15,.42,4.52,"dec68f")
for xx in (-37.6,-35.7,-32.6):
    for zz,rayon,c in [(-18.10,.60,acier),(-17.96,.49,"c0ad7d"),(-17.86,.39,"75c1cc")]:
        tige((xx,4.11,zz-.13),(xx,4.11,zz),rayon,c,16)
tige((-37,5.25,-20),(-37,6.65,-20),.23,rouille)
tige((-37,6.55,-20),(-37,6.79,-20),.36,or_)
# Flaques aux contours irréguliers et reflets du ciel.
for x,z,rx,rz in [(-23,17,6,3.4),(4,21,5.1,2.7)]:
    bord=[]
    for i in range(36):
        a=-i*math.tau/36
        r=random.uniform(.89,1.04)
        bord.append((x+rx*r*math.cos(a),.018,z+rz*r*math.sin(a)))
    for i in range(36):
        face([(x,.018,z),bord[i-1],bord[i]],"6199a9")
    for _ in range(18):
        xx,zz=x+random.uniform(-.6,.6)*rx,z+random.uniform(-.65,.65)*rz
        boite(xx,.026,zz,random.uniform(.25,1.2),.01,.07,"c5c6b6")
# Couronne de sécurité, socle et tour de grue.
for i in range(36):
    a,b=i*math.tau/36,(i+.72)*math.tau/36
    face([(33+r*math.cos(t),.012,-15+r*math.sin(t)) for r,t in
          [(7,a),(7,b),(8.2,b),(8.2,a)]],or_)
for y,h,r,c in [(0,.75,3.8,"566f80"),(.75,.55,3.5,"8296a0"),(1.3,.5,2.8,"445965")]:
    tige((33,y,-15),(33,y+h,-15),r,c,20)
for s in (-1,1):
    for t in (-1,1):
        tige((33+s*1.9,1.7,-15+t*1.9),(33+s*1.05,9,-15+t*1.05),.37,"dfcb35")
    for y in (2,5):
        e=1.6-(y-2)*.1
        tige((33-e,y,-15+s*e),(33+e-.3,y+3,-15+s*(e-.3)),.19,"e6d54d")
        tige((33+s*e,y,-15-e),(33+s*(e-.3),y+3,-15+e-.3),.19,"dfcb35")
boite(33,8.85,-15,4.3,.7,4.3,acier)
# Contrepoids de quai, glissières rayées et peinture au sol.
for i in range(24):
    a=i*math.tau/24
    for inner,outer,c in [(8.2,9.3,soleil),(9.3,9.6,acier)]:
        face([(33+r*math.cos(t),.028,-15+r*math.sin(t)) for r,t in
              [(inner,a),(inner,a+.20),(outer,a+.25),(outer,a+.05)]],c)
# Îlot affleurant : la tondeuse et les karts peuvent traverser la pelouse.
for rayon,y,c in [(4.25,.04,"d4ac7d"),(3.92,.055,"698834"),(3.35,.067,"7f9e3f")]:
    tige((-31,y-.012,22),(-31,y,22),rayon,c,26)
for _ in range(115):
    a=random.random()*math.tau
    r=3.8*math.sqrt(random.random())
    x,z=-31+r*math.cos(a),22+r*math.sin(a)
    face([(x-.09,.074,z),(x,.16,z+.035),(x+.09,.074,z)],random.choice(["a9b94e","647c31"]))
# Réseau de tuyaux de la capitainerie, avec coudes et colliers.
for yy in (3.4,3.85):
    tige((-39.25,yy,-17.98),(-34.2,yy,-17.98),.16,or_)
    tige((-34.2,yy,-17.98),(-34.2,yy+1.25,-17.98),.16,or_)
    for xx in (-38.7,-36.5,-34.5):
        tige((xx,yy,-17.98),(xx+.12,yy,-17.98),.21,acier)
# Un troisième conteneur sur la pile du fond.
conteneur(-16,5.7,-14,8,4.35,or_)
exporter("quai")
# Mer, crêtes et îlots de l'horizon.

for _ in range(1300):
    x,z=random.uniform(-290,290),random.uniform(-290,290)
    if abs(x)<44 and abs(z)<32: continue
    l=random.uniform(.7,6)
    face([(x-l,-3.63,z),(x,-3.63,z+.3),(x+l,-3.63,z),(x+.3,-3.63,z-.25)],
         random.choice(["5897ae","74b1bc","438ba6","3c84a1","468cab"]))
for x,z in [(-8,-60),(-107,-83),(141,48),(-96,94)]:
    for _ in range(48):
        xx,zz=x+random.gauss(0,8),z+random.gauss(0,3)
        tige((xx,-4,zz),(xx,random.uniform(-1,2),zz),random.uniform(2,5),
             random.choice(["88858c","a79991","747b83"]),7,random.uniform(.5,2))
for y,h,r,fin,c in [(0,3.4,2.4,2.1,craie),(3.4,2.1,2.1,1.9,rouge),(5.5,1.5,1.9,1.7,craie),(7,3,1.7,1.45,rouge),(10,1,1.6,1.55,craie),
                    (11,.4,2,2,acier),(11.4,1.7,1.3,1.3,soleil),(13.1,1.2,1.9,.15,rouge)]:
    tige((-8,y,-60),(-8,y+h,-60),r,c,12,fin)
for _ in range(33):
    x,z=random.uniform(-155,155),random.choice((-1,1))*random.uniform(58,160)
    boite(x,-3.15,z,2.9,.7,1.15,acier)
    face([(x,-2.8,z),(x+.05,.9,z),(x+1.2,-2.6,z)],craie)
    face([(x+1.2,-2.6,z),(x+.05,.9,z),(x,-2.8,z)],craie)
for i in range(1100):
    x=random.uniform(-46,46)
    z=random.choice((-1,1))*random.uniform(32.35,35.6)
    l=random.uniform(.25,1.8)
    face([(x-l,-3.60,z),(x,-3.60,z+.25),(x+l,-3.60,z),(x,-3.60,z-.11)],
         random.choice(["f2fcff","f9fbef","e1f3eb","a4dada"]))
# Rubans d’écume cassés au contact des pierres.
for cote in (-1,1):
    for i in range(180):
        x=-45+i*.5
        zz=cote*(33.2+.49*math.sin(x*.72)+.26*math.sin(x*1.71))
        face([(x,-3.55,zz),(x+.7,-3.55,zz+.12),(x+1.05,-3.55,zz+.33),(x+.1,-3.55,zz+.18)],"f1eee0")
exporter("rade")
# Partie tournante en coordonnées locales.
boite(1.1,1.85,0,4.8,3.3,3.7,"dfcb35")
for s in (-1,1):
    for x in (-.25,1.1,2.45):
        boite(x,2.25,s*1.86,1.1,1.5,.1,"6ea7b8")
    for i in range(3):
        boite(2.6,.64+i*.16,s*1.87,.85,.07,.08,acier)
    tige((1,3,s*1.4),(-1,8,s*.85),.25,"dfcb35")
    tige((-1,8,s*.85),(-15,5.6,s*.55),.09,acier)
    for y in (0,1.15):
        tige((0,1+y,s*1.15),(-15,4.5+y,s*.55),.19,"dfcb35")
    for i in range(10):
        x=-i*1.5
        tige((x,1+i*.35+(i%2)*1.15,s*(1.15-i*.06)),
             (x-1.5,1+(i+1)*.35+((i+1)%2)*1.15,s*(1.09-i*.06)),.14,"f1d74d")
    tige((-15,4.6,s*.43),(-15,-2,s*.43),.07,acier)
    for x in (-17.9,-12.1):
        tige((-15,-2,s*.4),(x,-4,s*1.1),.075,acier)
conteneur(-15,-6.85,0,6.4,2.6,rouge)
boite(3.9,1.45,0,2.1,2.35,3.45,"c6af30")
for yy in (1,1.6,2.2):
    boite(4.99,yy,0,.1,.095,3.22,acier)
boite(1.05,3.57,0,5.45,.29,4.28,"f1d74d")
for xx in (-9,-6,-3):
    tige((xx,2-xx*.23,-.8),(xx,2-xx*.23,.8),.14,acier)
# Poulie rayée et crochet ouvert sous le moufle.
tige((-15,-1.62,-.54),(-15,-1.62,.54),.63,acier,12)
for i in range(3):
    boite(-15.53+i*.4,-1.62,.55,.17,.7,.045,"f4ce41")
for a,b in [((-15,-2.14,0),(-15,-2.67,0)),((-15,-2.67,0),(-14.67,-2.85,0)),
            ((-14.67,-2.85,0),(-14.41,-2.53,0))]:
    tige(a,b,.12,acier)
exporter("fleche")

# Un seul maillage par accessoire, réutilisé en MultiMesh dans Godot.
for y,h,ra,rb,c in [(0,.13,.8,.86,acier),(.13,1.66,.84,.84,"dc3628"),
                     (.58,.61,.86,.86,"fff3d4"),(1.77,.12,.87,.82,acier),
                     (1.89,.025,.79,.79,"de4432")]:
    tige((0,y,0),(0,y+h,0),ra,c,16,rb)
tige((.38,1.915,.22),(.38,1.95,.22),.12,acier,10)
exporter("baril")
# Profil Jersey, base large et face inclinée.
for y,h,l,p,c in [(0,.22,4.7,.82,"aaa99b"),(.22,.96,4.6,.47,"e7ba40")]:
    boite(0,y+h/2,0,l,h,p,c)
for signe in (-1,1):
    for i in range(7):
        x=-2.3+i*.65
        pts=[(x,.24,signe*.412),(x+.34,.24,signe*.412),(x+.60,1.18,signe*.248),(x+.26,1.18,signe*.248)]
        face(pts if signe>0 else pts[::-1],"222d34")
    pts=[(-2.3,.22,signe*.4),(2.3,.22,signe*.4),(2.3,1.18,signe*.236),(-2.3,1.18,signe*.236)]
    face(pts if signe>0 else pts[::-1],"f7cc37")
exporter("jersey")
boite(0,.08,0,.78,.16,.78,"384048")
for y,h,a,b,c in [(.15,.43,.33,.23,"ff702b"),(.58,.24,.23,.17,"fff1cb"),(.82,.43,.17,.06,"ff702b")]:
    tige((0,y,0),(0,y+h,0),a,c,10,b)
exporter("plot")
