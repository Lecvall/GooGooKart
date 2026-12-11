"""blender -b --python outils/blender/palais/modeliser.py

Maillages en couleurs de sommets. Le plan emploie les axes de Godot (x, y, z).
Le marteau et le fléau ont chacun leur origine sur le pivot d'animation.
"""
from pathlib import Path
from math import cos, sin, tau, pi
import sys
import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from plan import volumes, sommets, ecrire_collisions
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from faces_coplanaires import nettoyer

DOSSIER = Path(__file__).resolve().parents[3] / "goo-goo-kart/assets/arenes/palais"
ACAJOU, NOYER, MIEL = "85442e", "452334", "b56839"
CREME, OR, LAITON = "f1dec0", "efb95b", "b17a40"
ROUGE, GRENAT, VERT = "b52643", "701d39", "206554"
IVOIRE, FER = "fff0cf", "37404b"
sommets_mesh, faces, couleurs = [], [], []


def face(points, couleur):
    debut = len(sommets_mesh)
    sommets_mesh.extend((x, -z, y) for x,y,z in points)
    faces.append(tuple(range(debut, debut + len(points))))
    teinte = tuple(int(couleur[i:i+2],16)/255 for i in (0,2,4)) + (1,)
    couleurs.append(teinte)


def enveloppe(bas, haut, flanc, dessus, contre_mur=False):
    face(haut[::-1], dessus)
    for i in range(len(bas)):
        # Les joues accolées aux lambris restent intégralement à l'intérieur du bois.
        if contre_mur and ((bas[i-1][0] == bas[i][0] == 48) or (bas[i-1][2] == bas[i][2] == -39)):
            continue
        face([bas[i-1],haut[i-1],haut[i],bas[i]], flanc)


def boite(x,y,z, largeur,hauteur,profondeur, couleur, dessus=None):
    base = [(x+dx*largeur/2,y-hauteur/2,z+dz*profondeur/2)
            for dx,dz in [(-1,-1),(1,-1),(1,1),(-1,1)]]
    enveloppe(base,[(a,b+hauteur,c) for a,b,c in base],couleur,dessus or couleur)


def cyl(x,y,z, rb,rh,h,c,n=16):
    bas=[(x+rb*cos(i*tau/n),y,z+rb*sin(i*tau/n)) for i in range(n)]
    haut=[(x+rh*cos(i*tau/n),y+h,z+rh*sin(i*tau/n)) for i in range(n)]
    enveloppe(bas,haut,c,c)
    face(bas,c)


def tige(a,b,ra,rb,c,n=10):
    a,b=Vector(a),Vector(b)
    axe=(b-a).normalized()
    u=axe.cross(Vector((0,1,0)))
    if u.length < .01:
        u=Vector((1,0,0))
    u.normalize()
    v=axe.cross(u)
    cercle=[u*cos(i*tau/n)+v*sin(i*tau/n) for i in range(n)]
    bas=[a+ra*d for d in cercle]
    haut=[b+rb*d for d in cercle]
    face(bas[::-1],c)
    face(haut,c)
    for i in range(n):
        face([bas[i-1],bas[i],haut[i],haut[i-1]],c)


def ovale(x,y,z,rx,ry,rz,c,n=10):
    for j in range(5):
        a,b = pi*(j/5-.5), pi*((j+1)/5-.5)
        for i in range(n):
            pts=[(x+rx*cos(t)*cos(k*tau/n),y+ry*sin(t),z+rz*cos(t)*sin(k*tau/n))
                 for k,t in [(i,a),(i,b),(i+1,b),(i+1,a)]]
            if j==0: pts.pop()
            if j==4: pts.pop(1)
            face(pts,c)


def disque(x,y,z,r,c,n=64):
    face([(x+r*cos(-i*tau/n),y,z+r*sin(-i*tau/n)) for i in range(n)],c)


def exporter(nom):
    bpy.ops.object.select_all(action="DESELECT")
    nettoyer(sommets_mesh, faces, couleurs)
    maillage=bpy.data.meshes.new(nom)
    maillage.from_pydata(sommets_mesh,[],faces)
    maillage.update()
    teinte=maillage.color_attributes.new(name="Couleurs",type="BYTE_COLOR",domain="CORNER")
    for polygone, valeur in zip(maillage.polygons,couleurs):
        for indice in polygone.loop_indices:
            teinte.data[indice].color_srgb=valeur
    objet=bpy.data.objects.new(nom,maillage)
    bpy.context.collection.objects.link(objet)
    objet.select_set(True)
    bpy.context.view_layer.objects.active=objet
    bpy.ops.export_scene.gltf(filepath=str(DOSSIER/(nom+".glb")),use_selection=True,
                              export_materials="NONE",export_vertex_color="ACTIVE",
                              export_all_vertex_colors=True,export_normals=True)
    sommets_mesh.clear()
    faces.clear()
    couleurs.clear()


bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete()
# Le cyan identifie les sommets du marbre dans le matériau commun de la salle.
for nom,poly,h in volumes():
    pts=sommets(poly,h)
    if nom=="Dallage":
        face(pts[len(poly):][::-1], "00ffff")
        continue
    mur=nom.startswith("Lambris")
    haut=VERT if "Jury" in nom or nom=="Tribune" else ROUGE
    if mur or nom.startswith("Banc") or nom=="TableDefense": haut=MIEL
    if not nom.startswith("Banc") and nom != "Pupitre":
        enveloppe(pts[:len(poly)],pts[len(poly):], ACAJOU,haut,contre_mur=not mur)
    if mur:
        a,b=Vector(pts[0]),Vector(pts[1])
        d=(b-a).normalized()
        interieur=Vector((-d.z,0,d.x))
        for hauteur, rayon, teinte in [(4.78,.22,OR),(.40,.16,NOYER),(3.96,.1,LAITON)]:
            p=a+interieur*.03
            q=b+interieur*.03
            p.y=q.y=hauteur
            tige(p,q,rayon,rayon,teinte,6)
        nombre=max(1,round((b-a).length/7))
        for i in range(nombre):
            milieu=a.lerp(b,(i+.5)/nombre)
            largeur=(b-a).length/nombre*.43
            def moulure(w,y,prof):
                p=milieu+d*w+interieur*prof
                return (p.x,y,p.z)
            for w,y0,y1,prof,c in [(largeur,.75,3.55,.026,LAITON),
                                     (largeur-.18,.93,3.37,.050,NOYER),
                                     (largeur-.52,1.22,3.08,.075,ACAJOU)]:
                face([moulure(-w,y0,prof),moulure(w,y0,prof),
                      moulure(w,y1,prof),moulure(-w,y1,prof)],c)
    elif nom.startswith("Rampe") or nom.startswith("Descente") or nom=="AccesJury":
        x=sum(p[0] for p in poly)/len(poly)
        z=sum(p[1] for p in poly)/len(poly)
        dx=h(x+1,z)-h(x,z)
        dz=h(x,z+1)-h(x,z)
        sens=Vector((dx,0,dz)).normalized()
        travers=Vector((-sens.z,0,sens.x))
        for k in (-2.3,1.8):
            p=Vector((x,0,z))+sens*k
            for signe in (-1,1):
                coins=[p+travers*signe*u+sens*v for u,v in [(0,.72),(2.6,-.6),(2.6,-1.03),(0,.29)]]
                face([(q.x,h(q.x,q.z)+.035,q.z) for q in coins],OR)
    elif nom.startswith("Banc"):
        x=sum(p[0] for p in poly)/len(poly)
        z=sum(p[1] for p in poly)/len(poly)
        largeur = max(p[0] for p in poly) - min(p[0] for p in poly)
        boite(x,.62,z,largeur-.8,.36,1.65,MIEL)
        boite(x,1.14,z+.77,largeur-.8,.80,.36,ACAJOU)
        boite(x,1.54,z+.77,largeur-.72,.12,.48,LAITON)
        for cote in (-1,1):
            pied = x+cote*(largeur/2-.8)
            boite(pied,.45,z,.57,.9,2.04,NOYER)
            boite(pied,.94,z,.44,.17,1.72,MIEL)
        panneaux = round((largeur-1)/2.4)
        pas = (largeur-1.6)/panneaux
        for i in range(panneaux):
            boite(x+(i+.5-panneaux/2)*pas,1.14,z+.55,pas-.29,.46,.09,MIEL)
    elif nom=="Pupitre":
        # Socle et corniches suivent la même courbe que la collision.
        def profil(niveau, echelle):
            return [(x*echelle,niveau,10+(z-10)*echelle) for x,z in poly]

        for bas,haut,echelle,teinte in [
            (.06,.26,1,NOYER), (.26,1.39,.94,ACAJOU),
            (1.39,1.48,.98,LAITON), (1.48,1.65,1,MIEL),
        ]:
            enveloppe(profil(bas,echelle),profil(haut,echelle),teinte,teinte)
        # Baguettes verticales sur les panneaux et registre ouvert face au public.
        for x,z in poly[3:-1]:
            x,z = x*.948,10+(z-10)*.948
            tige((x,.28,z),(x,1.38,z),.055,.055,MIEL,6)
        boite(0,1.68,9.9,2.7,.06,1.54,GRENAT)
        for cote in (-1,1):
            face([(.03*cote,1.72,10.6),(1.24*cote,1.79,10.6),
                  (1.24*cote,1.9,9.2),(.03*cote,1.83,9.2)],IVOIRE)
            for i in range(3):
                z=9.55+i*.24
                y=1.83+(9.2-z)*.079
                face([(.20*cote,y+.015,z),(1.0*cote,y+.061,z),
                      (1.0*cote,y+.058,z+.035),(.20*cote,y+.012,z+.035)],LAITON)
    elif nom=="TableDefense":
        for z in [-4,-1]:
            boite(-23.5,1.68,z,1.3,.14,1.9,CREME)
# Tapis et galons affleurants, incrustation de la rosace sous le marteau.
def bande(x0,x1,z0,z1,y,c):
    face([(x0,y,z0),(x0,y,z1),(x1,y,z1),(x1,y,z0)],c)


bande(-5.36,5.36,3,39,.033,ROUGE)
for a,b,c in [(5.36,5.74,GRENAT),(5.74,6,OR)]:
    bande(a,b,3,39,.033,c)
    bande(-b,-a,3,39,.033,c)
for x in (-5.06,5.06):
    bande(x-.04,x+.04,3.55,38.45,.061,"e8a96b")
for r,y,c in [(6.33,.038,NOYER),(6.16,.061,OR),(5.9,.084,ACAJOU),(5.54,.107,MIEL),
              (3.53,.129,OR),(3.34,.150,NOYER)]:
    disque(0,y,-6,r,c)
for i in range(16):
    a=tau*i/16
    face([(r*cos(a+k),.133,-6+r*sin(a+k)) for r,k in [(3.88,0),(4.94,-.032),(5.34,0),(4.94,.032)]],OR)
# Losanges tissés en bordure, avec le milieu dégagé pour suivre les karts.
for s in (-1,1):
    for k in range(8):
        x,z=s*4.65,4.7+k*4.4
        face([(x,.074,z-.75),(x+.23,.074,z),(x,.074,z+.75),(x-.23,.074,z)],"e4a462")
# Baie de la défense, pavage sombre encadré par deux filets de cuivre.
for k in range(7):
    boite(-43,.022,-10.7+3.65*k,8.0,.019,.32,"967c6f")
for x in (-47,-39):
    boite(x,.046,.2,.17,.018,23.5,LAITON)
# Estrade, lampes, boiseries, grand sceau.
for x in [-4.8,-2.4,0,2.4,4.8]:
    boite(x,1.5,-26.96,2.08,1.92,.1,MIEL)
    boite(x,1.5,-26.88,1.66,1.5,.1,NOYER)
for x in [-18,-11,11,18]:
    cyl(x,4.8,-39.55,.48,.28,.42,OR)
    cyl(x,5.22,-39.55,.115,.115,1.2,LAITON)
    ovale(x,6.52,-39.55,1.12,.47,.59,"298760",12)
# La cage et les ouvrages occupent les galeries au-delà des murs.
for z in range(-12,15,2):
    cyl(-49.3,4.74,z,.16,.16,3.57,FER,8)
    cyl(-49.3,8.35,z,.25,.07,.45,OR,8)
boite(-49.3,8.22,1,.6,.36,27,LAITON)
for j,(x,z) in enumerate([(-38,-43),(37,-43),(-52,21)]):
    for k in range(4):
        y=2.8+k*1.04
        c=[VERT,GRENAT,"335c7a",NOYER][(j+k)%4]
        boite(x+.23*(k%2),y,z,5.6,.79,4.5,CREME)
        for off in (-.43,.43): boite(x+.23*(k%2),y+off,z,5.85,.13,4.75,c)
        boite(x+.23*(k%2),y,z+2.31,5.85,.92,.17,c)
        boite(x,y,z+2.42,2.8,.28,.08,OR)
# Tribune double, les jurés sortent la tête par-dessus le pupitre.
for rang in range(2):
    x=51.5+rang*3.8
    sol=4.8+rang*2.7
    boite(x,sol/2,3,3.8,sol,25,NOYER)
    boite(x-1.6,sol+.2,3,.44,.58,25,OR)
    for i in range(6):
        z=-7+i*3.85+.9*rang
        y=sol+2.35
        # Perruque poudrée, yeux décalés et minuscule bouche.
        ovale(x,y+1.42,z,.68,.44,.78,IVOIRE,8)
        for signe in (-1,1):
            ovale(x-.22,y+1.12,z+signe*.61,.39,.39,.34,CREME,8)
            ovale(x-.57,y+.55,z+signe*.29,.22,.24,.21,IVOIRE,8)
            ovale(x-.78,y+.57,z+signe*.29+.05,.075,.10,.08,FER,6)
        boite(x-.58,y-.06,z,.13,.09,.35,NOYER)
# Architecture hors piste. Des baies alternent avec les pilastres.
boite(0,-.8,0,124,.76,118,NOYER)
boite(0,12,-59,127,27,2,"703744")
for s in (-1,1):
    boite(s*60,10,0,2,23,118,"703744")
    boite(s*58.9,23,0,2.6,1.1,118,OR)
    boite(s*58.9,5.2,0,2.6,.65,118,MIEL)
boite(0,24,-57.7,120,1.28,3,OR)
# Mur sud bas pour permettre de cadrer la salle depuis les tribunes.
boite(0,3.4,47,119,6.8,1.7,ACAJOU)
boite(0,6.86,47,119,.44,2,OR)
def colonne(x,z):
    for y,rb,rh,h,c in [(0,2.1,2.1,1.3,NOYER),(1.3,2,1.75,1,LAITON),
                         (2.3,1.56,1.17,18.55,CREME),(20.85,1.5,1.85,.9,IVOIRE),
                         (21.75,2,2,1,OR)]:
        cyl(x,y,z,rb,rh,h,c,12)
for x in [-54,-40,-26,-13,13,26,40,54]: colonne(x,-55.4)
for s in (-1,1):
    for z in [-43,-24,-5,14,33]: colonne(s*57.2,z)
# Encadrements de vitraux (le verre est instancié par Godot).
for x in [-47,-33,33,47]:
    boite(x,13.4,-57.7,9.1,13.65,.75,LAITON)
for s in (-1,1):
    for z in [-33.5,-14.5,4.5,23.5]:
        boite(s*58.7,13,z,.8,13.65,10.4,LAITON)
# Baldaquin et fronton triangulaire.
for x in [-12,-10.7,-9.4,9.4,10.7,12]:
    cyl(x,3,-54.4,.95,1.08,20,GRENAT if int(abs(x)*10)%2 else ROUGE,12)
face([(-24,23,-54),(24,23,-54),(0,31,-54)],OR)
face([(-20,23.6,-53.93),(20,23.6,-53.93),(0,30.2,-53.93)],CREME)
boite(0,24.0,-52.9,35,3.28,1.1,NOYER)
boite(0,24.0,-52.28,34.45,2.78,.22,OR)
# Robe et perruque du Vénérarbre. Son visage est le modèle du jeu.
cyl(-1,1.7,-49,8.6,5.9,5.1,"332c40",18)
for s in (-1,1):
    boite(-1+s*.88,4.95,-42.25,1.42,3.6,.35,IVOIRE)
    for i in range(5):
        ovale(-1+s*(5.2+.11*i),16.1-i*1.65,-46.1,1.65,.9,1.05,CREME)
for i in range(-3,4):
    ovale(-1+i*1.5,17.05-abs(i)*.19,-45.0-abs(i)*.26,1.02,1.03,1.15,IVOIRE)
# Bras noueux, joint au pivot.
for a,b,ra,rb in [((3,12,-49),(12,15,-48),1.6,1.27),
                    ((12,15,-48),(20,13,-46),1.35,1.0),((20,13,-46),(24,8.5,-42),1.04,.83)]:
    tige(a,b,ra,rb,MIEL)
# Pied de la balance. Son fléau est un maillage animé séparé.
cyl(-32,0,-49,3.2,2.65,1.65,LAITON)
cyl(-32,1.65,-49,.79,.43,14.4,OR)
ovale(-32,16.3,-49,1.15,1.15,1.15,OR)
# Lettres du fronton incluses dans le même lot que les dorures.
lettres = bpy.data.curves.new("Titre", "FONT")
lettres.body = "PALAIS D’INJUSTICE"
lettres.align_x = "CENTER"
lettres.align_y = "CENTER"
lettres.resolution_u = 3
texte = bpy.data.objects.new("Titre", lettres)
bpy.context.collection.objects.link(texte)
bpy.context.view_layer.update()
facteur = 27.0 / texte.dimensions.x
inscription = texte.to_mesh()
for polygone in inscription.polygons:
    points = [inscription.vertices[i].co for i in polygone.vertices]
    face([(p.x*facteur,24+p.y*facteur,-52.10) for p in points],NOYER)
texte.to_mesh_clear()
bpy.data.objects.remove(texte,do_unlink=True)
exporter("salle")

tige((-8.6,0,0),(8.6,0,0),.32,.32,OR)
for s in (-1,1):
    x=s*8.15
    for k in range(3):
        a=tau*k/3
        tige((x,0,0),(x+2.55*cos(a),-5.8,2.55*sin(a)),.085,.085,OR,6)
    cyl(x,-6.56,0,1.2,2.75,.8,LAITON)
    cyl(x,-5.78,0,2.75,2.75,.13,OR)
exporter("balance")

# À l'impact, l'axe du marteau passe par le milieu du disque.
longueur=(24**2+36**2)**.5
tige((-2.0,.2,0),(longueur,-4.5,0),.91,.73,MIEL,16)
for k in range(4):
    tige((k*.91,-k*.08,0),(k*.91+.5,-k*.08,0),1.18,1.18,ACAJOU,12)
for y,rb,rh,h,c in [(-8.48,3.28,3.72,.44,NOYER),(-8.04,3.72,3.72,.77,ACAJOU),
                     (-7.27,3.64,3.43,.42,OR),(-6.85,3.39,3.13,1.1,MIEL),
                     (-5.75,3.13,3.13,2.5,ACAJOU),(-3.25,3.13,3.39,1.1,MIEL),
                     (-2.15,3.43,3.64,.42,OR),(-1.73,3.72,3.72,.77,ACAJOU),
                     (-.96,3.72,3.28,.44,NOYER)]:
    cyl(longueur,y,0,rb,rh,h,c,32)
exporter("marteau")


# Le juré reprend la knacki du jeu. À cette distance, une seule silhouette
# allégée et instanciée douze fois suffit aux deux rangs de la galerie.
bpy.ops.object.select_all(action="DESELECT")
bpy.ops.import_scene.gltf(filepath=str(DOSSIER.parents[1]/"effets/knacki/knacki.glb"))
jure = next(objet for objet in bpy.context.selected_objects if objet.type=="MESH")
bpy.context.view_layer.objects.active = jure
jure.name = "Jure"
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.mesh.remove_doubles(threshold=.00001)
bpy.ops.object.mode_set(mode="OBJECT")
reduction = jure.modifiers.new("Silhouette", "DECIMATE")
reduction.ratio = .27
bpy.ops.object.modifier_apply(modifier=reduction.name)
jure.data.validate()
bpy.ops.object.select_all(action="DESELECT")
jure.select_set(True)
bpy.ops.export_scene.gltf(filepath=str(DOSSIER/"jure.glb"),use_selection=True,
                          export_materials="EXPORT",export_vertex_color="ACTIVE",
                          export_all_vertex_colors=True)

ecrire_collisions(DOSSIER.parents[2] / "arenes/palais/volumes.tscn")
