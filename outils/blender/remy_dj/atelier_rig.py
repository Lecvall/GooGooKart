"""Géométrie commune aux deux sources. Les anciens GLB ne sont ouverts qu'en lecture."""

import sys
from math import cos, pi, sin, tau
from pathlib import Path

import bmesh
import bpy
from mathutils import Color, Matrix
from mathutils import Vector as V
from poses_rig import X, Z, animer, squelette

RACINE = Path(__file__).resolve().parents[3]
MAT = {}
PEAU, POIL = "Pelage et peau", "Pelage peigné"
VESTE = "PorcelaineEtFourrure"


def matiere(nom, rugosite, metal=0, pelage=None):
    m = bpy.data.materials.new(nom)
    m.use_nodes = True
    m.use_backface_culling = True
    tree = m.node_tree
    bs = tree.nodes.get("Principled BSDF")
    bs.inputs["Roughness"].default_value = rugosite
    bs.inputs["Metallic"].default_value = metal
    couche = tree.nodes.new("ShaderNodeVertexColor")
    couche.layer_name = "Color"
    couche.location = (-640, 320)
    sortie = couche.outputs["Color"]
    if pelage:
        tex = tree.nodes.new("ShaderNodeTexImage")
        tex.location = (-680, 110)
        tex.image = bpy.data.images.load(str(pelage))
        tex.image.pack()
        uv = tree.nodes.new("ShaderNodeUVMap")
        uv.uv_map = "Pelage"
        uv.location = (-940, 110)
        tree.links.new(uv.outputs["UV"], tex.inputs["Vector"])
        produit = tree.nodes.new("ShaderNodeMixRGB")
        produit.location = (-270, 290)
        produit.blend_type = "MULTIPLY"
        produit.inputs[0].default_value = 1
        tree.links.new(sortie, produit.inputs[1])
        tree.links.new(tex.outputs["Color"], produit.inputs[2])
        sortie = produit.outputs[0]
    tree.links.new(sortie, bs.inputs["Base Color"])
    MAT[nom] = m


def lier(rig, nom, mesh, poids, groupe):
    # La projection en boîte du pelage est embarquée pour Blender et le GLB.
    # Dans Godot le matériau externe reprend sa projection triplanaire.
    if POIL in mesh.materials:
        uv = mesh.uv_layers.new(name="Pelage")
        for f in mesh.polygons:
            axe = max(range(3), key=lambda j: abs(f.normal[j]))
            a, b = [(1, 2), (0, 2), (0, 1)][axe]
            for i in f.loop_indices:
                p = mesh.vertices[mesh.loops[i].vertex_index].co
                uv.data[i].uv = p[a] * 3.2, p[b] * 3.2
    col = bpy.data.collections.get(groupe)
    if not col:
        col = bpy.data.collections.new(groupe)
        bpy.context.scene.collection.children.link(col)
    obj = bpy.data.objects.new(nom, mesh)
    col.objects.link(obj)
    obj.parent = rig
    for v in mesh.vertices:
        for os, w in poids(v).items():
            if w > 0:
                g = obj.vertex_groups.get(os) or obj.vertex_groups.new(name=os)
                g.add([v.index], w, "REPLACE")
    obj.modifiers.new("Articulations", "ARMATURE").object = rig


def rgb(code):
    return (*Color([c / 255 for c in bytes.fromhex(code)]).from_srgb_to_scene_linear(), 1)


def separer_toque(rig, mesh, bassin):
    # Le GLB de Rémy regroupe des îlots disjoints. Les séparer en conservant
    # les couleurs et les normales, sans découper les oreilles au niveau du bandeau.
    bm = bmesh.new()
    bm.from_mesh(mesh)
    restants = set(bm.verts)
    parties = {"Visage": set(), "Toque": set(), "Souris": set()}
    while restants:
        composante = {restants.pop()}
        pile = list(composante)
        while pile:
            v = pile.pop()
            for e in v.link_edges:
                voisin = e.other_vert(v)
                if voisin in restants:
                    restants.remove(voisin)
                    composante.add(voisin)
                    pile.append(voisin)
        z = [v.co.z - bassin for v in composante]
        nom = "Visage"
        if min(z) > 0.665:
            nom = (
                "Souris"
                if min(z) > 0.70 and max(z) < 0.805 and min(v.co.x for v in composante) > 0.03
                else "Toque"
            )
        parties[nom].update(v.index for v in composante)
    bm.free()
    for nom, indices in parties.items():
        bm = bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.index not in indices], context="VERTS")
        partie = mesh.copy()
        partie.name = nom
        bm.to_mesh(partie)
        bm.free()
        lier(rig, nom, partie, lambda v: {"Tete": 1}, "Tête")


def recuperer(rig, g, dossier):
    # Conserver même les petits détails peints, reflets, dents et ombres de contact.
    if g.dj:
        noms = {
            "Head": "Visage",
            "Skateboard": "Skateboard",
            "Lunettes": "Lunettes",
            "Bijou": "Chaîne et banane",
        }
        fichier = "pilote.glb"
    else:
        noms = {"tete": "Visage et toque"}
        fichier = "tete.glb"
    bpy.ops.import_scene.gltf(filepath=str(dossier / fichier))
    anciens = list(bpy.context.selected_objects)
    for o in anciens:
        if o.name not in noms:
            continue
        mesh = o.data
        bijou = o.name == "Bijou"
        niveau = g.bassin + (0 if bijou else g.cou)
        mesh.transform(Matrix.Translation(niveau * Z) @ Matrix.Rotation(pi, 4, "Z"))
        for i, m in enumerate(mesh.materials):
            mesh.materials[i] = MAT[m.name.split(".")[0]]
        if not g.dj:
            separer_toque(rig, mesh, g.bassin)
            continue
        if o.name == "Lunettes":
            # Faire ressortir le reflet de ciel et les pupilles sous les verres fumés.
            for c in mesh.color_attributes["Color"].data:
                r, g_vert, b, _ = c.color
                gain = 3.8 if r > 0.145 else (1.7 if r > 0.07 else 1)
                c.color = (r * gain, g_vert * gain, b * gain, 1)
        os = "Colonne" if bijou else "Tete"
        nom = noms[o.name]
        o.name = "Import " + nom
        lier(rig, nom, mesh, lambda v, os=os: {os: 1}, "Bijou" if bijou else "Tête")
    for o in anciens:
        bpy.data.objects.remove(o, do_unlink=True)


def transition(a, b, t):
    t = min(1.0, max(0.0, t))
    return {a: 1 - t, b: t}


def angles(n):
    return [tau * i / n for i in range(n)]


class Piece:
    def __init__(self, nom, os, mat):
        self.nom, self.os, self.mat = nom, os, mat
        self.points, self.faces, self.couleurs = [], [], []
        self.poids = []

    def anneaux(self, lignes, couleur, poids=None):
        debut, n = len(self.points), len(lignes[0])
        for i, ligne in enumerate(lignes):
            for p in ligne:
                self.points.append(p)
                self.poids.append(poids(i, p) if poids else {self.os: 1})
        couleurs = [couleur] * (len(lignes) - 1) if isinstance(couleur, str) else couleur
        assert len(couleurs) == len(lignes) - 1
        for i, c in enumerate(couleurs):
            for j in range(n):
                a = debut + i * n + j
                b = debut + i * n + (j + 1) % n
                self.faces.append((a, b, b + n, a + n))
                self.couleurs.append(c)
        self.faces += [
            tuple(reversed(range(debut, debut + n))),
            tuple(range(len(self.points) - n, len(self.points))),
        ]
        self.couleurs.extend((couleurs[0], couleurs[-1]))

    def profil(self, origine, sections, couleur, n=16, poids=None, s=0):
        # Profils horizontaux pour les bras et verticaux pour jambes et tronc.
        lignes = []
        for d, r, *reste in sections:
            l = reste[0] if reste else r
            y = reste[1] if len(reste) > 1 else 0
            lignes.append(
                [
                    origine
                    + (V((s * d, y + l * sin(a), r * cos(a))) if s else V((r * cos(a), y + l * sin(a), d)))
                    for a in angles(n)
                ]
            )
        self.anneaux(lignes, couleur, poids)

    def boule(self, centre, rayons, couleur, n=12, m=8, poids=None, rot=None):
        u, v, w = rayons
        lignes = []
        for i in range(m):
            b = pi * ((i + 0.15) / (m - 0.70) - 0.5)
            ligne = []
            for a in angles(n):
                p = V((u * cos(a) * cos(b), v * sin(a) * cos(b), w * sin(b)))
                ligne.append(centre + (rot @ p if rot else p))
            lignes.append(ligne)
        self.anneaux(lignes, couleur, poids)

    def tube(self, centres, rayons, couleur, n=10, poids=None):
        lignes = []
        u = (centres[1] - centres[0]).orthogonal().normalized()
        for i, p in enumerate(centres):
            axe = (centres[min(i + 1, len(centres) - 1)] - centres[max(i - 1, 0)]).normalized()
            u = (u - axe * u.dot(axe)).normalized()
            v = axe.cross(u)
            lignes.append([p + rayons[i] * (cos(a) * u + sin(a) * v) for a in angles(n)])
        self.anneaux(lignes, couleur, poids)

    def creer(self, rig, groupe):
        mesh = bpy.data.meshes.new(self.nom)
        mesh.from_pydata(self.points, [], self.faces)
        mesh.materials.append(MAT[self.mat])
        attr = mesh.color_attributes.new(name="Color", type="BYTE_COLOR", domain="CORNER")
        for f, code in zip(mesh.polygons, self.couleurs):
            f.use_smooth = True
            c = rgb(code)
            for i in f.loop_indices:
                attr.data[i].color = c
        bm = bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
        bm.to_mesh(mesh)
        bm.free()
        mesh.update()
        lier(rig, self.nom, mesh, lambda v: self.poids[v.index], groupe)


def poids_bras(g, cote, s):
    def poids(i, p):
        d = s * p.x
        zone = 0.119 if g.dj else 0.042
        poignet = 0.05 if g.dj else 0.029
        if d < g.epaule + zone * 0.6:
            return transition("Colonne", "Bras" + cote, 0.73 + 0.27 * (d - g.epaule) / (0.6 * zone))
        if d > g.poignet - poignet:
            return transition("AvantBras" + cote, "Main" + cote, (d - g.poignet + poignet) / (1.65 * poignet))
        return transition(
            "Coude" + cote, ("Bras" if d < g.coude else "AvantBras") + cote, abs(d - g.coude) / zone
        )

    return poids


def jambes(rig, g, cote, s, sections, teinte, mat):
    def poids(i, p):
        d = g.bassin - p.z
        zone = 0.089 if g.dj else 0.048
        if d < zone:
            return transition("Cuisse" + cote, "Bassin", 0.58 * (1 - d / zone))
        if p.z < g.cheville + zone * 0.7:
            return transition("Pied" + cote, "Tibia" + cote, (p.z - g.cheville + 0.02) / (0.7 * zone + 0.02))
        return transition(
            "Genou" + cote, ("Cuisse" if d < g.jambe else "Tibia") + cote, abs(d - g.jambe) / zone
        )

    membre = Piece("Jambe" + cote, "Cuisse" + cote, mat)
    membre.profil(s * g.hanche * X, sections, teinte, 18, poids)
    membre.creer(rig, "Jambes et pieds")


def construire(identifiant, g, sculpter):
    cible = RACINE / f"design/persos/{identifiant}/{identifiant}.blend"
    if cible.exists() and "--remplacer-source" not in sys.argv:
        raise FileExistsError(f"Source préservée, utiliser exporter_rig.py pour réexporter {cible}")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.name = g.nom
    dossier = RACINE / "goo-goo-kart/assets/pilotes" / identifiant
    if g.dj:
        matiere(PEAU, 0.78)
        matiere(POIL, 0.87, pelage=dossier / "pelage.png")
        matiere("Monture et verres", 0.24, 0.14)
        matiere("Chaîne et banane", 0.24, 0.55)
    else:
        matiere(VESTE, 0.79)
    rig = squelette(g)
    recuperer(rig, g, dossier)
    sculpter(rig)
    scene.render.fps = 24
    scene.frame_start, scene.frame_end = 1, 25
    scene.view_settings.view_transform = "Standard"
    animer(rig, g)
    bpy.context.view_layer.objects.active = rig
    rig.select_set(True)
    rig.show_in_front = True
    rig.data.display_type = "STICK"
    for ecran in bpy.data.screens:
        for zone in ecran.areas:
            if ecran.name == "Layout" and zone.type == "DOPESHEET_EDITOR":
                zone.spaces.active.mode = "ACTION"
            if zone.type == "VIEW_3D":
                vue = zone.spaces.active
                vue.region_3d.view_distance = 2.65
                vue.region_3d.view_location = (0, 0, 0.72)
                vue.region_3d.view_perspective = "ORTHO"
                vue.region_3d.view_rotation = Matrix.Rotation(pi / 2, 3, "X").to_quaternion()
                vue.shading.color_type = "VERTEX"
                vue.shading.show_cavity = True
                vue.shading.cavity_type = "WORLD"
                vue.overlay.show_relationship_lines = False
                vue.overlay.show_cursor = False
                vue.clip_start = 0.005
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(cible), compress=True)
