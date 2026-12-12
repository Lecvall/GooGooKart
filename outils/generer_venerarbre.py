"""Reconstruit les modèles avec blender -b -P outils/generer_venerarbre.py.

Les cotes sont exprimées en mètres dans le repère Godot. Chaque pièce mobile
porte ses couleurs aux sommets et partage un matériau avec les autres pièces.
"""
import math
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector


DOSSIER = Path(__file__).resolve().parents[1] / "goo-goo-kart/assets/venerarbre"
ENCRE, ARDOISE = "20333D", "405462"
ECORCE, BOIS, CUIR = "653D35", "BD7752", "89513C"
POMME, MENTHE, CITRON = "249681", "7FE7AF", "E3F7A6"
OR, LAITON, CREME = "F3BC60", "BF7949", "FFE6AE"
TENUE = "Tenue"


def repere(p):
    return Vector((p[0], -p[2], p[1]))


def lineaire(c):
    v = int(c, 16) / 255
    return v / 12.92 if v <= .04045 else ((v + .055) / 1.055) ** 2.4


def materiau(nom):
    mat = bpy.data.materials.new(nom)
    mat.use_nodes = True
    couleur = mat.node_tree.nodes.new("ShaderNodeVertexColor")
    couleur.layer_name = "Palette"
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    mat.node_tree.links.new(couleur.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = .68
    return mat


class Piece:
    def __init__(self):
        self.points, self.faces, self.couleurs = [], [], []

    def sections(self, anneaux, teintes):
        n = len(anneaux[0])
        debut = len(self.points)
        for anneau in anneaux:
            self.points.extend(repere(p) for p in anneau)
        self.faces.append(tuple(debut + j for j in reversed(range(n))))
        self.couleurs.append(teintes[0])
        for i, teinte in enumerate(teintes):
            for j in range(n):
                a = debut + i * n + j
                b = debut + i * n + (j + 1) % n
                self.faces.append((a, b, b + n, a + n))
                self.couleurs.append(teinte)
        self.faces.append(tuple(debut + (len(anneaux) - 1) * n + j for j in range(n)))
        self.couleurs.append(teintes[-1])

    def fuseau(self, axe, profil, teintes, n=10):
        """Profil de sections elliptiques (centre, deux rayons)."""
        anneaux = []
        for (x, y, z), r, s in profil:
            anneau = []
            for j in range(n):
                a = math.tau * (j + .5) / n
                u, v = r * math.cos(a), s * math.sin(a)
                anneau.append({"y": (x + u, y, z + v), "z": (x + u, y + v, z),
                               "x": (x, y + u, z + v)}[axe])
            anneaux.append(anneau)
        self.sections(anneaux, teintes)

    def flanc(self, yz, largeur, couleurs, centre_x=0):
        """Profil latéral avec chanfreins sur les deux joues."""
        cy, cz = (sum(p[k] for p in yz) / len(yz) for k in (0, 1))
        anneaux = [[(centre_x + largeur * t, cy + (y - cy) * e, cz + (z - cz) * e)
                    for y, z in yz] for t, e in [(-1, .84), (-.8, 1), (.8, 1), (1, .84)]]
        self.sections(anneaux, couleurs)

    def tube(self, a, b, r, s, teinte, n=8):
        a, b = Vector(a), Vector(b)
        axe = (b - a).normalized()
        u = axe.cross(Vector((1, 0, 0)) if abs(axe.x) < .8 else Vector((0, 0, 1))).normalized()
        v = axe.cross(u)
        self.sections([[p + rayon * (u * math.cos(j * math.tau / n) +
                                     v * math.sin(j * math.tau / n)) for j in range(n)]
                       for p, rayon in [(a, r), (b, s)]], [teinte])

    def objet(self, nom, position=(0, 0, 0), parent=None):
        mesh = bpy.data.meshes.new(nom)
        mesh.from_pydata(self.points, [], self.faces)
        mesh.materials.append(PALETTE)
        if TENUE in self.couleurs:
            mesh.materials.append(TISSU)
        couche = mesh.color_attributes.new(name="Palette", type="BYTE_COLOR", domain="CORNER")
        for face, teinte in zip(mesh.polygons, self.couleurs):
            face.material_index = int(teinte == TENUE)
            code = "FFFFFF" if teinte == TENUE else teinte
            rgba = [lineaire(code[i:i + 2]) for i in (0, 2, 4)] + [1]
            for boucle in face.loop_indices:
                couche.data[boucle].color = rgba
        # Chaque volume fermé peut avoir son propre axe de construction.
        bm = bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
        bm.to_mesh(mesh)
        bm.free()
        obj = bpy.data.objects.new(nom, mesh)
        bpy.context.collection.objects.link(obj)
        obj.parent = parent
        obj.location = repere(position)
        return obj


def gland(piece, x, y, z, taille):
    profil = [(0, .04), (.16, .51), (.53, .78), (.72, .79),
              (.76, .93), (.93, .93), (1.08, .55), (1.10, .15), (1.27, .09)]
    piece.fuseau("y", [((x, y + h * taille, z), r * taille, r * taille)
                       for h, r in profil],
                 [BOIS, OR, OR, ECORCE, BOIS, ECORCE, CUIR, MENTHE], 10)


def tenue():
    p = Piece()
    p.fuseau("y", [((0, y, z), x, profondeur) for y, z, x, profondeur in [
        (.565, .015, .185, .129), (.665, .01, .202, .157), (.717, 0, .19, .145),
        (.762, 0, .195, .15), (.805, 0, .202, .153), (1.13, 0, .248, .16),
        (1.225, .005, .227, .137), (1.285, 0, .131, .103), (1.31, 0, .114, .093)]],
        [ARDOISE, ENCRE, CUIR, LAITON, TENUE, TENUE, TENUE, ENCRE], 12)
    # Baudrier oblique, boucle et besace dorsale.
    p.tube((.156, 1.227, -.074), (-.135, .797, -.094), .034, .032, ECORCE)
    p.tube((.107, 1.156, -.118), (-.104, .843, -.123), .034, .032, CUIR)
    p.tube((.034, 1.056, -.147), (.005, 1.013, -.150), .039, .039, OR)
    p.fuseau("y", [((0, y, .155), x, z) for y, x, z in [
        (.826, .144, .066), (.876, .165, .084), (1.096, .156, .089),
        (1.105, .17, .094), (1.181, .159, .093), (1.208, .126, .065)]],
        [ECORCE, CUIR, LAITON, BOIS, CUIR], 8)
    gland(p, .117, .797, -.125, .046)
    p.objet("Buste")

    bras = Piece()
    for epaule, coude, main in [
            ((.207, 0, 0), (.315, -.206, .001), (.155, -.133, -.219)),
            ((-.207, 0, 0), (-.237, -.194, -.217), (.104, -.085, -.465))]:
        bras.tube(epaule, coude, .090, .073, TENUE)
        a, b = Vector(coude), Vector(main)
        bras.tube(a, a.lerp(b, .57), .078, .060, ARDOISE)
        bras.tube(a.lerp(b, .55), a.lerp(b, .82), .066, .053, CUIR)
        bras.tube(a.lerp(b, .78), a.lerp(b, .85), .057, .055, OR)
        bras.tube(a.lerp(b, .81), b, .050, .056, ECORCE)
        bras.fuseau("y", [((b.x, b.y + h, b.z), x, z) for h, x, z in
                         [(-.046, .044, .044), (-.023, .06, .056), (.045, .05, .046)]],
                    [ECORCE, CUIR], 8)
    bras.objet("Manches", (0, 1.191, -.004))
    for signe, suffixe in [(-1, "G"), (1, "D")]:
        cuisse = Piece()
        cuisse.fuseau("y", [((0, y, .0), x, z) for y, x, z in [
            (-.334, .073, .077), (-.268, .090, .096), (-.07, .109, .114),
            (.012, .101, .097)]], [ENCRE, ARDOISE, ARDOISE], 9)
        jambe = cuisse.objet("Cuisse" + suffixe, (signe * .107, .655, 0))
        botte = Piece()
        botte.fuseau("y", [((0, y, z), x, r) for y, z, x, r in [
            (-.325, -.050, .096, .151), (-.291, -.051, .10, .156),
            (-.252, -.068, .101, .15), (-.199, -.029, .085, .102),
            (-.118, .008, .076, .083), (-.10, .008, .086, .088),
            (-.072, .008, .086, .088), (-.065, .008, .077, .082), (.034, 0, .076, .079)]],
            [ENCRE, ECORCE, CUIR, CUIR, BOIS, OR, ECORCE, ARDOISE], 10)
        botte.objet("Botte" + suffixe, (0, -.33, 0), jambe)


def balise():
    sol = Piece()
    for i in range(24):
        debut = math.tau * i / 24
        angles = [debut + math.radians(a) for a in (1, 5, 10, 14)]
        cardinal = i % 6 == 0
        for rayon, largeur, code in [(2.25, .038, OR), (2.12, .09, MENTHE if cardinal else POMME)]:
            anneaux = []
            for a in angles:
                anneaux.append([(r * math.cos(a), y, r * math.sin(a))
                                for r, y in [(rayon, .021), (rayon + largeur, .021),
                                             (rayon + largeur, .043), (rayon, .043)]])
            sol.sections(anneaux, [code] * 3)
    sol.objet("Sceau")
    graine = Piece()
    gland(graine, 0, -.36, 0, .56)
    # Halo ajouré incliné, dans la même surface que la graine.
    for i in range(4):
        anneaux = []
        for j in range(9):
            a = math.tau * i / 4 + math.radians(9 + j * 9)
            anneaux.append([(r * math.cos(a), -.20 + .24 * math.cos(a) + y, r * math.sin(a))
                            for r, y in [(.85, 0), (.9, 0), (.9, .034), (.85, .034)]])
        graine.sections(anneaux, [CREME if i % 2 else OR] * 8)
    # Deux feuilles nervurées prolongent la silhouette du gland dans le ciel.
    for signe, h in [(-1, .52), (1, .72)]:
        depart = (.015 * signe, .31, 0)
        pointe = (.52 * signe, h, -.008)
        bas = (.30 * signe, .36, .016)
        haut = (.25 * signe, h + .038, .016)
        debut = len(graine.points)
        graine.points.extend(repere(p) for p in [depart, bas, pointe, haut,
                             (.24 * signe, (h + .35) / 2, -.09),
                             (.24 * signe, (h + .35) / 2, .07)])
        for i in range(4):
            for sommet in (4, 5):
                graine.faces.append((debut + i, debut + (i + 1) % 4, debut + sommet))
                graine.couleurs.append(POMME if i < 2 else MENTHE)
    graine.objet("Graine")


def exporter(nom, construire):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete()
    construire()
    bpy.ops.export_scene.gltf(filepath=str(DOSSIER / (nom + ".glb")),
                              export_format="GLB", export_yup=True, export_animations=False,
                              export_vertex_color="ACTIVE", export_normals=True)


bpy.ops.wm.read_factory_settings(use_empty=True)
PALETTE, TISSU = materiau("Palette"), materiau(TENUE)
if __name__ == "__main__":
    import runpy
    exporter("tenue", tenue)
    exporter("balise", balise)
    runpy.run_path(str(Path(__file__).parent / "blender/venerarbre/lance_glands.py"), run_name="__main__")
