"""Outillage des deux pilotes à couleurs de sommets, Margeniol et Vinaigre."""

import sys
from math import cos, pi, radians, sin, tau
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Quaternion
from mathutils import Vector as V

ICI = Path(__file__).resolve().parent
DEPOT = ICI.parents[2]
sys.path.insert(0, str(ICI.parent / "googoo"))
from modele import Piece, angles, atelier, flexion, melange, rotation
from poses import COTES, X, Y, Z, plier

__all__ = ["COTES", "Modele", "Sculpture", "X", "Y", "Z", "angles", "flexion", "melange", "rotation"]


def lier(obj, rig, groupe, poids):
    groupe.objects.link(obj)
    obj.parent = rig
    for i, repartition in enumerate(poids):
        for os, valeur in repartition.items():
            if valeur > 0:
                g = obj.vertex_groups.get(os) or obj.vertex_groups.new(name=os)
                g.add([i], valeur, "REPLACE")
    obj.modifiers.new("Articulations", "ARMATURE").object = rig


class Sculpture(Piece):
    """Les tons sont des couleurs sRGB par coin comme dans les deux portraits."""

    def tige(self, mat, a, b, rayon, fin, n=10):
        direction = V(b) - V(a)
        r = Z.rotation_difference(direction).to_matrix()
        self.profil(mat, [(0, rayon, rayon), (direction.length, fin, fin)], n, r, a)

    def creer(self, modele, collection):
        mesh = bpy.data.meshes.new(self.nom)
        mesh.from_pydata(self.points, [], self.faces)
        bm = bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
        bm.to_mesh(mesh)
        bm.free()
        mesh.materials.append(modele.mat)
        attr = mesh.color_attributes.new(name="Color", type="BYTE_COLOR", domain="CORNER")
        for face, couleur in zip(mesh.polygons, self.teintes, strict=True):
            face.use_smooth = len(face.vertices) <= 4
            rgb = [v / 255 for v in bytes.fromhex(couleur)]
            for i in face.loop_indices:
                attr.data[i].color_srgb = (*rgb, 1)
        mesh.update()
        obj = bpy.data.objects.new(self.nom, mesh)
        lier(obj, modele.rig, modele.groupes[collection], self.poids)


class Modele:
    # Coordonnées en mètres dans le repère du siège. Le bassin est centré en Y.
    def __init__(
        self, nom, *, position, epaule, bras, hanche, jambes, cheville, hauteur_pied, tete, hauteur_tete
    ):
        self.nom = nom
        self.source = DEPOT / f"design/persos/{nom}/{nom}.blend"
        if self.source.exists() and "--remplacer-source" not in sys.argv:
            raise FileExistsError(f"Source préservée : {self.source}. Réexporter avec exporter_rig.py.")
        bpy.ops.wm.read_factory_settings(use_empty=True)
        self.scene = bpy.context.scene
        self.scene.name = nom.capitalize()
        self.actifs = DEPOT / f"goo-goo-kart/assets/pilotes/{nom}"
        self.volant = V((0, -0.15 - position[1], 0.61 - position[0]))
        self.epaule = V(epaule)
        self.bras = bras
        self.hanche = V(hanche)
        self.jambes = jambes
        self.cheville = V(cheville)
        self.tete = V(tete)
        self.decalage = sum(jambes) + hauteur_pied - hanche[2]
        self.groupes = {}
        for nom_groupe in ("Visage", "Buste", "Bras", "Jambes"):
            groupe = bpy.data.collections.new(nom_groupe)
            self.scene.collection.children.link(groupe)
            self.groupes[nom_groupe] = groupe
        self.rig = self.armature(hauteur_tete)

    def armature(self, hauteur):
        data = bpy.data.armatures.new(self.scene.name)
        rig = bpy.data.objects.new(self.scene.name, data)
        self.scene.collection.objects.link(rig)
        bpy.context.view_layer.objects.active = rig
        bpy.ops.object.mode_set(mode="EDIT")

        def os(nom, parent, a, b, connecte=False):
            joint = data.edit_bones.new(nom)
            joint.head, joint.tail = a, b
            if parent:
                joint.parent = data.edit_bones[parent]
                joint.use_connect = connecte

        bassin = (self.hanche.z + self.decalage) * Z
        tete = self.tete + self.decalage * Z
        os("Racine", None, (0, 0, 0), (0, 0.18, 0))
        os("Bassin", "Racine", bassin, bassin + 0.06 * Z)
        os("Colonne", "Bassin", bassin, tete - 0.09 * Z)
        os("Cou", "Colonne", tete - 0.09 * Z, tete, True)
        os("Tete", "Cou", tete, tete + hauteur * Z, True)
        for cote, s in COTES:
            a = self.epaule + (s - 1) * self.epaule.x * X + self.decalage * Z
            b = a + s * self.bras[0] * X
            c = b + s * self.bras[1] * X
            hanche = self.hanche + (s - 1) * self.hanche.x * X + self.decalage * Z
            genou = hanche - self.jambes[0] * Z
            pied = genou - self.jambes[1] * Z
            os("Bras" + cote, "Colonne", a, b)
            os("AvantBras" + cote, "Bras" + cote, b, c, True)
            os("Main" + cote, "AvantBras" + cote, c, c + s * 0.09 * X, True)
            os("Cuisse" + cote, "Bassin", hanche, genou)
            os("Tibia" + cote, "Cuisse" + cote, genou, pied, True)
            os("Pied" + cote, "Tibia" + cote, pied, pied - 0.124 * Y - 0.043 * Z, True)
            os("Coude" + cote, "Bras" + cote, b, b + 0.035 * s * X, True)
            os("Genou" + cote, "Cuisse" + cote, genou, genou - 0.045 * Z, True)
        bpy.ops.object.mode_set(mode="OBJECT")
        tronc, gauche, droite, plis = [
            data.collections.new(n) for n in ("Tronc", "Gauche", "Droite", "Plis automatiques")
        ]
        for os in data.bones:
            if os.name.startswith(("Coude", "Genou")):
                plis.assign(os)
                cible = "AvantBras" if os.name.startswith("Coude") else "Tibia"
                copie = rig.pose.bones[os.name].constraints.new("COPY_ROTATION")
                copie.target = rig
                copie.subtarget = cible + os.name[-2:]
                copie.influence = 0.5
                copie.name = "Demi-flexion"
            else:
                (gauche if os.name.endswith(".L") else droite if os.name.endswith(".R") else tronc).assign(os)
        plis.is_visible = False
        return rig

    def portrait(self, fichier, echelle=1):
        """Conserver les détails du portrait dessiné, les couleurs de sommets et les UV."""
        bpy.ops.import_scene.gltf(filepath=str(self.actifs / fichier))
        for obj in list(bpy.context.selected_objects):
            if obj.name == "Uniforme":
                bpy.data.objects.remove(obj, do_unlink=True)
                continue
            obj.select_set(False)
            obj.parent = None
            obj.location = (0, 0, 0)
            for groupe in list(obj.users_collection):
                groupe.objects.unlink(obj)
            m = obj.data
            # Les anciens portraits regardent +Y.
            m.transform(
                Matrix.Translation(self.tete + self.decalage * Z)
                @ Matrix.Rotation(pi, 4, "Z")
                @ Matrix.Scale(echelle, 4)
            )
            obj.name = {"Head": "Crâne et képi", "visage": "Museau et chapka", "Bouteilles": "Verre soufflé"}[
                obj.name
            ]
            lier(obj, self.rig, self.groupes["Visage"], [{"Tete": 1}] * len(m.vertices))
            if obj.name != "Verre soufflé":
                self.mat = m.materials[0]

    def conduite(self, t, roulis, angle, prise, pole, pole_jambe, pied):
        inclinaison = Quaternion(X, radians(22))
        roue = inclinaison @ Quaternion(Y, radians(t * angle)) @ inclinaison.inverted()
        torse = Quaternion(Y, radians(t * roulis))
        poses = {"Colonne": torse, "Cou": torse, "Tete": torse @ Quaternion(Z, radians(t * 35))}
        for cote, s in COTES:
            base = self.hanche.z * Z
            epaule = base + torse @ (self.epaule + (s - 1) * self.epaule.x * X - base)
            poignet = self.volant + roue @ V((s * prise[0], prise[1], prise[2]))
            bras, avant = plier(s * X, poignet - epaule, V((s * pole[0], pole[1], pole[2])), *self.bras)
            poses["Bras" + cote], poses["AvantBras" + cote] = bras, avant
            poses["Main" + cote] = roue @ inclinaison @ Quaternion(Z, -s * radians(140))
            delta = self.cheville - self.hanche
            delta.x *= s
            poses["Cuisse" + cote], poses["Tibia" + cote] = plier(
                -Z, delta, V((s * pole_jambe, 0, 1)), *self.jambes
            )
            poses["Pied" + cote] = Quaternion(X, radians(pied))
        return -self.decalage * Z, poses

    def marche(self, t, pas, levee, bascule, lacet, dehanche, amplitude, ouverture):
        phase = tau * t
        # Pied d'appui immobile latéralement malgré le transfert de poids.
        decalage = X * dehanche * sin(phase) - Z * (0.027 + 0.011 * cos(2 * phase))
        tronc = Quaternion(Z, lacet * sin(phase)) @ Quaternion(Y, bascule * sin(phase))
        poses = {
            "Colonne": tronc,
            "Cou": tronc,
            "Tete": Quaternion(X, 0.045 * sin(phase * 2)) @ Quaternion(Z, 0.04 * sin(phase)),
        }
        for cote, s in COTES:
            p = (t + (0.5 if s < 0 else 0)) % 1
            r = max(0, (p - 0.5) * 2)
            y = pas * (4 * p - 1) if p < 0.5 else pas * cos(pi * r)
            arc = sin(pi * r) ** 2
            cible = V((s * 0.009, y, -sum(self.jambes) + levee * arc)) - decalage
            poses["Cuisse" + cote], poses["Tibia" + cote] = plier(
                -Z, cible, V((s * 0.28, -1, 0)), *self.jambes
            )
            poses["Pied" + cote] = Quaternion(X, 0.31 * arc)
            balancement = cos(tau * p)
            bras = Quaternion(X, amplitude * balancement) @ Quaternion(Y, s * radians(ouverture))
            avant = Quaternion(X, -0.39 + 0.10 * balancement) @ bras
            poses["Bras" + cote], poses["AvantBras" + cote] = bras, avant
            poses["Main" + cote] = avant @ Quaternion(X, -s * 0.2)
        return decalage, poses

    def enregistrer(self, conduite, marche):
        rig, scene = self.rig, self.scene
        atelier(scene, rig)
        for ecran in bpy.data.screens:
            for zone in ecran.areas:
                if zone.type == "VIEW_3D":
                    vue = zone.spaces.active
                    vue.shading.color_type = "VERTEX"
                    vue.region_3d.view_distance = 3.2 if self.nom == "margeniol" else 2.85
                    vue.region_3d.view_location = (0, 0, 0.70)
        rig.animation_data_create()
        for nom, mouvement, pas in [
            ("Conduite", lambda t: conduite(0), 24),
            ("Gauche", conduite, 3),
            ("Droite", lambda t: conduite(-t), 3),
            ("Marche-loop", marche, 1),
        ]:
            action = bpy.data.actions.new(nom)
            action.use_fake_user = True
            rig.animation_data.action = action
            dernier = {}
            for i in range(0, 25, pas):
                translation, rotations = mouvement(i / 24)
                bassin = rig.pose.bones["Bassin"]
                bassin.location = bassin.bone.matrix_local.to_quaternion().inverted() @ translation
                bassin.keyframe_insert("location", frame=i + 1, group="Bassin")
                for nom_os, absolue in rotations.items():
                    os = rig.pose.bones[nom_os]
                    repos = os.bone.matrix_local.to_quaternion()
                    parent = rotations.get(os.parent.name, Quaternion())
                    locale = repos.inverted() @ parent.inverted() @ absolue @ repos
                    if nom_os in dernier and dernier[nom_os].dot(locale) < 0:
                        locale.negate()
                    dernier[nom_os] = locale
                    os.rotation_quaternion = locale
                    os.keyframe_insert("rotation_quaternion", frame=i + 1, group=nom_os)
            rig.animation_data.action = None
        for os in rig.pose.bones:
            os.matrix_basis = Matrix.Identity(4)
        scene.frame_set(1)
        bpy.context.preferences.filepaths.save_version = 0
        bpy.ops.wm.save_as_mainfile(filepath=str(self.source), compress=True)
