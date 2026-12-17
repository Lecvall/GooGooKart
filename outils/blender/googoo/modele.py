"""Source initiale de GooGoo. La réexportation du .blend passe uniquement par exporter.py."""
from math import cos, sin, pi, tau, radians
from pathlib import Path
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector as V

ICI = Path(__file__).resolve().parent
sys.path.insert(0, str(ICI))
from poses import BASSIN, COUDE, EPAULE, JAMBE, POIGNET, TETE, animer, squelette

CIBLE = ICI.parents[2] / "design/persos/googoo/googoo.blend"
# Blender regarde le personnage depuis -Y. Les cotes sont en mètres.
Z = V((0, 0, 1))
X = V((1, 0, 0))
Y = V((0, 1, 0))
ID = Matrix.Identity(3)
PALETTE = {
    "Peau": "c3c5c9", "Corps": "dfe1e6", "Yeux": "f5f5f7", "Encre": "121214",
    "Blanc": "ffffff", "Gorge": "123c24", "Menthe": "4cc93a", "Citron": "f5c518",
    "Bord cote": "db9f0e", "Passepoil": "ffe16a", "Gazon": "35a03c",
    "Couture": "268033", "Sous visiere": "1c702d", "Cuir": "b5702c",
    "Renfort": "905022", "Semelle": "583225", "Crepe": "f9edda",
}
MAT = {}


def materiaux():
    for nom, hexcode in PALETTE.items():
        m = bpy.data.materials.new(nom)
        m.use_nodes = True
        rgb = [v / 12.92 if v <= .04045 else ((v + .055) / 1.055) ** 2.4
               for v in (c / 255 for c in bytes.fromhex(hexcode))]
        m.diffuse_color = (*rgb, 1)
        m.roughness = .24 if nom in ("Menthe", "Encre", "Yeux") else .68
        shader = m.node_tree.nodes.get("Principled BSDF")
        shader.inputs["Base Color"].default_value = m.diffuse_color
        shader.inputs["Roughness"].default_value = m.roughness
        MAT[nom] = m


class Piece:
    """Anneaux en quads, groupes de sommets et matériaux indépendants dans le .blend."""

    def __init__(self, nom, os):
        self.nom, self.os = nom, os
        self.points, self.faces, self.poids, self.teintes = [], [], [], []

    def anneaux(self, lignes, mat, poids=None, ferme=False):
        debut = len(self.points)
        n = len(lignes[0])
        for i, ligne in enumerate(lignes):
            for p in ligne:
                self.points.append(p)
                self.poids.append(poids(i, p) if poids else {self.os: 1})
        for i in range(len(lignes) - (not ferme)):
            a = debut + i * n
            b = debut + ((i + 1) % len(lignes)) * n
            for j in range(n):
                suivant = (j + 1) % n
                self.faces.append((a+j, a+suivant, b+suivant, b+j))
                self.teintes.append(mat if isinstance(mat, str) else mat[i])
        if not ferme:
            self.faces += [tuple(reversed(range(debut, debut+n))),
                           tuple(range(len(self.points)-n, len(self.points)))]
            self.teintes.extend([mat, mat] if isinstance(mat, str) else [mat[0], mat[-1]])

    def profil(self, mat, sections, n=20, repere=ID, origine=(0, 0, 0), poids=None):
        # z, demi-largeur, demi-profondeur et décentrage facultatif en Y.
        lignes = []
        for z, rx, ry, *decalage in sections:
            lignes.append([V(origine) + repere @ V((rx*cos(a), ry*sin(a)+sum(decalage), z))
                           for a in angles(n)])
        self.anneaux(lignes, mat, poids)

    def boule(self, mat, centre, rayons, repere=ID, n=16, r=10, courbe=None):
        lignes = []
        rx, ry, rz = rayons
        for i in range(1, r):
            b = pi * (i / r - .5)
            ligne = []
            for a in angles(n):
                p = V((rx*cos(a)*cos(b), ry*sin(a)*cos(b), rz*sin(b)))
                ligne.append(V(centre) + repere @ (courbe(p) if courbe else p))
            lignes.append(ligne)
        self.anneaux(lignes, mat)

    def tube(self, mat, centres, rayons, n=10, ferme=False, guide=Z):
        lignes = []
        for i, p in enumerate(centres):
            avant = centres[i-1] if i or ferme else p
            apres = centres[(i+1) % len(centres)] if i+1 < len(centres) or ferme else p
            direction = (apres-avant).normalized()
            u = direction.cross(guide).normalized()
            v = direction.cross(u)
            lignes.append([p + rayons[i] * (cos(a)*u + sin(a)*v) for a in angles(n)])
        self.anneaux(lignes, mat, ferme=ferme)

    def creer(self, rig, groupe):
        mesh = bpy.data.meshes.new(self.nom)
        mesh.from_pydata(self.points, [], self.faces)
        noms = list(dict.fromkeys(self.teintes))
        for nom in noms:
            mesh.materials.append(MAT[nom])
        for face, mat in zip(mesh.polygons, self.teintes):
            face.material_index = noms.index(mat)
            face.use_smooth = self.nom != '07 • Écusson L' or mat == 'Blanc'
        bm = bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
        bm.to_mesh(mesh)
        bm.free()
        mesh.update()
        obj = bpy.data.objects.new(self.nom, mesh)
        groupe.objects.link(obj)
        obj.parent = rig
        for i, affectations in enumerate(self.poids):
            for os, poids in affectations.items():
                if poids > 0:
                    g = obj.vertex_groups.get(os) or obj.vertex_groups.new(name=os)
                    g.add([i], poids, 'REPLACE')
        obj.modifiers.new("Articulations", 'ARMATURE').object = rig


def angles(n):
    return [tau*i/n for i in range(n)]


def rotation(degres, axe='X'):
    return Matrix.Rotation(radians(degres), 3, axe)


def melange(a, b, t):
    t = min(1., max(0., t))
    return {a: 1-t, b: t}


def visage(rig, groupe):
    base = TETE*Z
    tete = Piece("01 • Tête", "Tete")
    sections = []
    for i in range(1, 20):
        a = pi*(i/20-.5)
        rayon = cos(a)**.62 * (.222+.010*sin(a))
        sections.append((.24+.265*sin(a), rayon, rayon))
    tete.profil("Peau", sections, 36, origine=base)
    tete.creer(rig, groupe)
    for cote, s in ((".L", 1), (".R", -1)):
        oeil = Piece("02 • Œil"+cote, "Tete")
        centre = base + V((s*.103, -.17, .285))
        oeil.boule("Yeux", centre, (.101, .095, .104), n=28, r=16)
        paupiere = []
        for i in range(9):
            b = i*pi/18
            paupiere.append((.112*sin(b), .109*cos(b), .110*cos(b)))
        oeil.profil("Peau", paupiere, 24, rotation(-62), centre)
        iris = centre + V((-s*.012, -.091, -.002))
        oeil.boule("Encre", iris, (.031, .014, .046), n=18, r=12)
        oeil.boule("Blanc", iris+V((-.009, -.012, .019)), (.007, .004, .009), n=10, r=6)
        oeil.creer(rig, groupe)

    bouche = Piece("03 • Bouche", "Tete")
    centre = base + V((0, -.215, .11))
    bouche.tube("Peau", [centre+V((.085*cos(a), -.01*sin(a), .056*sin(a))) for a in angles(32)],
                [.017]*32, 10, True, Y)
    bouche.boule("Gorge", centre+.008*Y, (.085, .031, .057), rotation(-9), 24, 12)
    bouche.creer(rig, groupe)
    jet = Piece("04 • Jet", "Tete")
    jet.boule("Menthe", base+V((0, -.226, .083)), (.07, .032, .028))
    jet.tube("Menthe", [base+V(p) for p in [(0, -.226, .089), (.03, -.261, .095),
             (.07, -.306, .094), (.14, -.37, .075), (.20, -.41, .059), (.22, -.42, .05)]],
             [.032, .035, .026, .029, .042, .045], 14)
    for x, y, z, rayon in [(.22, -.42, .05, .049), (.081, -.31, .116, .025),
                            (.19, -.36, .16, .013), (.293, -.40, .123, .031)]:
        jet.boule("Menthe", base+V((x, y, z)), (rayon,)*3, n=14, r=10)
    for x, y, z, h, r in [(.08, -.31, .09, .06, .018), (.165, -.385, .065, .09, .022)]:
        jet.profil("Menthe", [(-h-r*.94, r*.35, r*.35), (-h-r*.7, r*.71, r*.71),
                              (-h, r, r), (-h*.4, r*.85, r*.85), (.009, r, r)],
                   12, origine=base+V((x, y, z)))
    jet.creer(rig, groupe)


def casquette(rig, groupe):
    cap = Piece("05 • Casquette", "Tete")
    o = V((0, .005, TETE+.375))
    rot = rotation(-11)
    sections = [(-.026, .242, .255), (-.024, .25, .263), (-.007, .253, .266),
                (-.002, .251, .264), (.002, .252, .265)]
    for i in range(1, 13):
        b = pi*i/26
        sections.append((.25*sin(b), .252*cos(b), .265*cos(b)))
    cap.profil(["Sous visiere", "Couture", "Gazon", "Couture"]+["Gazon"]*12, sections, 36, rot, o)
    cap.boule("Gazon", o+rot@(.251*Z), (.026, .026, .013), rot)
    # Piqûres discrètes sur les quartiers de la calotte.
    for a in angles(6):
        meridien = [o+rot@V((.251*cos(a)*cos(b), .264*sin(a)*cos(b), .249*sin(b)))
                    for b in (pi*i/26 for i in range(13))]
        cap.tube("Couture", meridien, [.0021]*13, 6, guide=V((-sin(a), cos(a), 0)))
    cap.creer(rig, groupe)

    bord = Piece("06 • Visière", "Tete")
    lignes = []
    for k, z in [(.25, -.016), (.94, -.014), (.988, -.012),
                 (1., -.006), (1., .004), (.986, .012), (.94, .016), (.25, .023)]:
        ligne = []
        for a in angles(36):
            x = .262*k*cos(a)
            ligne.append(o+rot@V((0, -.23, .03))+rotation(-2)@V((x, .3*k*sin(a), z-1.10*x*x)))
        lignes.append(ligne)
    bord.anneaux(lignes, ["Sous visiere"]*3+["Couture"]+["Gazon"]*3)
    bord.creer(rig, groupe)

    logo = Piece("07 • Écusson L", "Tete")
    angle = radians(33)
    centre = o+rot@V((0, -.257*cos(angle), .244*sin(angle)))
    r = rot@rotation(-33)
    logo.boule("Blanc", centre, (.101, .028, .084), r, 28, 12)
    # L d'un seul tenant, bords arrondis.
    contour = [(-36,-39), (31,-39), (33,-37), (33,-19), (31,-17), (-10,-17),
               (-10,39), (-12,41), (-34,41), (-36,39)]
    logo.anneaux([[centre+r@V((x*.001, y, z*.001)) for x,z in contour]
                  for y in (-.018, -.030)], "Gazon")
    logo.creer(rig, groupe)

def torse(rig, groupe):
    bassin = Piece("08 • Bassin", "Bassin")
    bassin.boule("Corps", Z*BASSIN, (.174, .137, .088), n=24, r=12)
    bassin.profil("Corps", [(-.02,.148,.118), (.03,.159,.131), (.07,.155,.13),
                             (.12,.146,.124), (.155,.132,.11)], 24, origine=Z*BASSIN,
                  poids=lambda i,p: melange("Bassin", "Colonne", (p.z-BASSIN)/.18))
    bassin.creer(rig, groupe)
    haut = Piece("09 • T-shirt", "Colonne")
    sections = [(.052,.182), (.054,.193), (.06,.195), (.068,.195), (.071,.192), (.085,.191),
                (.16,.178), (.226,.166), (.293,.16), (.321,.159), (.344,.15), (.362,.13), (.374,.09)]
    def ourlet(i,p):
        t = min(1., max(0., (p.z-BASSIN-.03)/.23))
        f = min(1., max(0., (.111-p.y)/.195))
        return {"Colonne":t, "Ourlet":(1-t)*f, "Bassin":(1-t)*(1-f)}
    haut.profil(["Bord cote"]*2+["Citron"]*10,
                [(h,r,.85*r) for h,r in sections], 28, origine=Z*(BASSIN-.043),
                poids=ourlet)
    haut.profil(["Bord cote", "Bord cote", "Passepoil", "Bord cote"],
                [(.355,.108,.092), (.366,.107,.093), (.382,.096,.088),
                 (.386,.093,.086), (.39,.084,.08)], 24, origine=Z*(BASSIN-.043))
    haut.creer(rig, groupe)
    cou = Piece("10 • Cou", "Cou")
    cou.profil("Peau", [(-.06,.075,.075), (-.025,.07,.07), (.033,.068,.068)], 20,
               origine=Z*TETE, poids=lambda i,p: melange("Colonne", "Cou", i*.65))
    cou.creer(rig, groupe)


def flexion(a, pli, b, d, zone):
    # La bague médiane du coude / genou suit la bissectrice pour conserver le volume.
    return melange(pli, a if d < 0 else b, abs(d)/zone)


def bras(rig, groupe, cote, s):
    haut, bas, main = [nom+cote for nom in ("Bras", "AvantBras", "Main")]
    repere = rotation(90*s, 'Y')
    manche = Piece("11 • Manche"+cote, haut)
    sections = [(-.066,.034), (-.043,.061), (-.02,.074), (.008,.077), (.04,.077),
                (.079,.080), (.095,.083), (.099,.085), (.108,.085), (.111,.081),
                (.111,.068), (.099,.066)]
    manche.profil(["Citron"]*6 + ["Passepoil", "Bord cote", "Bord cote", "Citron", "Bord cote"],
                  [(d,r,r) for d,r in sections], 20, repere, V((s*EPAULE, 0, BASSIN+.272)),
                  lambda i,p: melange("Colonne", haut, [.26,.5,.75,.9][i] if i<4 else 1))
    manche.creer(rig, groupe)
    membre = Piece("12 • Bras"+cote, haut)
    sections = [(EPAULE,.048), (EPAULE+.07,.047), (EPAULE+.11,.046),
                (COUDE-.048,.044), (COUDE-.027,.043), (COUDE-.012,.043),
                (COUDE,.043), (COUDE+.012,.043), (COUDE+.027,.043),
                (COUDE+.048,.044), (COUDE+.08,.045), (POIGNET-.036,.04),
                (POIGNET-.012,.039), (POIGNET,.04), (POIGNET+.018,.036)]
    def poids(i,p):
        d = s*p.x
        if d > POIGNET-.035:
            return melange(bas, main, (d-POIGNET+.035)/.06)
        return flexion(haut, "Coude"+cote, bas, d-COUDE, .05)
    membre.profil("Corps", [(d,r,r) for d,r in sections], 16, repere, Z*(BASSIN+.272), poids)
    membre.creer(rig, groupe)
    poing = Piece("13 • Main"+cote, main)
    o = V((s*POIGNET, 0, BASSIN+.272))
    poing.boule("Corps", o+V((s*.038,.002,0)), (.058,.052,.059), n=18)
    for i, taille in enumerate([1., 1.04, .98, .83]):
        poing.boule("Corps", o+V((s*(.077-.005*i), -.029, .040-.026*i)),
                    (.025*taille, .04*taille, .017*taille), rotation(-s*14,'Z'), 12, 8)
    poing.boule("Corps", o+V((s*.027,-.048,.042)), (.034,.021,.024),
                rotation(-s*23, 'Z'), 14, 8)
    poing.creer(rig, groupe)


def jambes(rig, groupe, cote, s):
    a, b, c = [n+cote for n in ("Cuisse","Tibia","Pied")]
    genou = BASSIN-JAMBE
    membre = Piece("14 • Jambe"+cote, a)
    sections = [(.084,.05), (.105,.055), (.145,.054), (.19,.056), (.24,.063),
                (.29,.067), (genou-.054,.066), (genou-.028,.065), (genou,.066),
                (genou+.029,.067), (genou+.054,.068), (.49,.074), (.536,.079),
                (.58,.081), (.612,.082), (.636,.08), (.657,.073), (.68,.052)]
    def poids(i,p):
        if p.z > BASSIN-.063:
            return melange(a, "Bassin", (p.z-BASSIN+.063)/.112)
        if p.z < .15:
            return melange(c, b, (p.z-.084)/.066)
        return flexion(a, "Genou"+cote, b, genou-p.z, .068)
    membre.profil("Corps", [(z,r,r) for z,r in sections], 18, origine=X*(s*.105), poids=poids)
    membre.creer(rig, groupe)
    chaussure = Piece("15 • Basket"+cote, c)
    o = X*(s*.105)
    chaussure.profil(["Semelle"]*3+["Crepe"]*3+["Renfort"]+["Cuir"]*8, [
        (0,.081,.125,-.048), (.004,.09,.133,-.048), (.009,.094,.137,-.048),
        (.019,.094,.137,-.048), (.023,.095,.138,-.048), (.035,.095,.138,-.048),
        (.039,.092,.135,-.048), (.044,.091,.134,-.048), (.062,.091,.134,-.048),
        (.085,.09,.131,-.047), (.101,.087,.124,-.044), (.115,.083,.112,-.035),
        (.128,.08,.096,-.019), (.139,.077,.081,-.009), (.151,.074,.072,0),
        (.158,.066,.065,0)], 24, origine=o)
    chaussure.profil(["Renfort", "Cuir", "Renfort", "Renfort"],
                     [(.141,.073,.071),(.146,.079,.077),(.158,.078,.075),
                      (.164,.073,.07),(.164,.058,.056)], 24, origine=o)
    for y,z in [(-.112,.132),(-.084,.146)]:
        chaussure.tube("Crepe", [o+V((x,y,z-6.8*x*x)) for x in (-.05,-.032,0,.032,.05)],
                       [.006]*5, 8, guide=Y)
    chaussure.creer(rig, groupe)


def atelier(scene, rig):
    bpy.context.view_layer.objects.active = rig
    rig.select_set(True)
    rig.show_in_front = True
    rig.data.display_type = 'STICK'
    scene.render.fps = 24
    scene.frame_start = 1
    scene.frame_end = 25
    scene.view_settings.view_transform = 'Standard'
    for ecran in bpy.data.screens:
        for zone in ecran.areas:
            if ecran.name == "Layout" and zone.type == 'DOPESHEET_EDITOR':
                zone.spaces.active.mode = 'ACTION'
            if zone.type == 'VIEW_3D':
                vue = zone.spaces.active
                vue.region_3d.view_distance = 2.85
                vue.region_3d.view_location = (0, 0, .825)
                vue.region_3d.view_perspective = 'ORTHO'
                vue.region_3d.view_rotation = rotation(90).to_quaternion()
                vue.shading.color_type = 'MATERIAL'
                vue.shading.show_cavity = True
                vue.shading.cavity_type = 'WORLD'
                vue.overlay.show_relationship_lines = False
                vue.overlay.show_cursor = False
                vue.clip_start = .005


def creer():
    if CIBLE.exists() and "--remplacer-source" not in sys.argv:
        raise FileExistsError(f"Source préservée : {CIBLE}. Pour la réexporter, utiliser exporter.py.")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.name = "GooGoo"
    materiaux()
    rig = squelette(scene)
    groupes = []
    for nom in ("Visage", "Casquette", "Buste", "Bras et mains", "Jambes et baskets"):
        groupe = bpy.data.collections.new(nom)
        scene.collection.children.link(groupe)
        groupes.append(groupe)
    visage(rig, groupes[0])
    casquette(rig, groupes[1])
    torse(rig, groupes[2])
    for cote, s in ((".L",1), (".R",-1)):
        bras(rig, groupes[3], cote, s)
        jambes(rig, groupes[4], cote, s)
    atelier(scene, rig)
    animer(scene, rig)
    CIBLE.parent.mkdir(parents=True, exist_ok=True)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(CIBLE), compress=True)


if __name__ == "__main__":
    creer()
