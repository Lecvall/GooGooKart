"""Squelettes et cibles de mouvement des deux animaux. Z vertical, avant vers -Y."""

from dataclasses import dataclass
from math import cos, pi, radians, sin, sqrt, tau

import bpy
from mathutils import Quaternion as Q
from mathutils import Vector as V

X, Y, Z = V((1, 0, 0)), V((0, 1, 0)), V((0, 0, 1))
COTES = [(".L", 1), (".R", -1)]


@dataclass(frozen=True)
class Gabarit:
    nom: str
    hanche: float  # demi-écart des jambes
    jambe: float  # longueur d'un segment
    cheville: float
    epaule: float  # demi-écart des épaules
    coude: float
    poignet: float
    hauteur: float  # hauteur de l'épaule au-dessus du bassin
    cou: float
    siege: float  # hauteur du bassin assis en repère Driver
    recul: float  # position Z de Driver dans le kart
    appui: tuple
    prise: tuple
    queue: tuple = ()

    @property
    def bassin(self):
        return 2 * self.jambe + self.cheville

    @property
    def dj(self):
        return self.nom == "Alpinus"


def squelette(g):
    armature = bpy.data.armatures.new(g.nom)
    rig = bpy.data.objects.new(g.nom, armature)
    bpy.context.scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")

    def os(nom, parent, a, b, connecte=False):
        joint = armature.edit_bones.new(nom)
        joint.head, joint.tail = a, b
        if parent:
            joint.parent = armature.edit_bones[parent]
            joint.use_connect = connecte

    base = g.bassin * Z
    tete = base + g.cou * Z
    os("Racine", None, (0, 0, 0), 0.15 * Y)
    os("Bassin", "Racine", base, base + 0.07 * Z)
    os("Colonne", "Bassin", base, tete - 0.08 * Z)
    os("Cou", "Colonne", tete - 0.08 * Z, tete, True)
    os("Tete", "Cou", tete, tete + (0.31 if g.dj else 0.54) * Z, True)
    for i, (a, b) in enumerate(zip(g.queue, g.queue[1:])):
        os(f"Queue{i + 1}", f"Queue{i}" if i else "Bassin", base + V(a), base + V(b), i > 0)
    for cote, s in COTES:
        bras = [
            base + Z * g.hauteur + s * d * X
            for d in (g.epaule, g.coude, g.poignet, g.poignet + (0.115 if g.dj else 0.078))
        ]
        jambes = [s * g.hanche * X + base - d * g.jambe * Z for d in range(3)]
        os("Bras" + cote, "Colonne", bras[0], bras[1])
        os("AvantBras" + cote, "Bras" + cote, bras[1], bras[2], True)
        os("Main" + cote, "AvantBras" + cote, bras[2], bras[3], True)
        os("Cuisse" + cote, "Bassin", jambes[0], jambes[1])
        os("Tibia" + cote, "Cuisse" + cote, jambes[1], jambes[2], True)
        os("Pied" + cote, "Tibia" + cote, jambes[2], jambes[2] - 0.14 * Y - 0.033 * Z, True)
        os("Coude" + cote, "Bras" + cote, bras[1], bras[1] + 0.045 * s * X, True)
        os("Genou" + cote, "Cuisse" + cote, jambes[1], jambes[1] - 0.06 * Z, True)
    bpy.ops.object.mode_set(mode="OBJECT")
    groupes = {k: armature.collections.new(k) for k in ["Axe", "Gauche", "Droite", "Plis", "Queue"]}
    for bone in armature.bones:
        if bone.name.startswith(("Coude", "Genou")):
            groupes["Plis"].assign(bone)
            cible = "AvantBras" if bone.name.startswith("Coude") else "Tibia"
            copie = rig.pose.bones[bone.name].constraints.new("COPY_ROTATION")
            copie.target = rig
            copie.subtarget = cible + bone.name[-2:]
            copie.influence = 0.5
            copie.name = "Demi-flexion"
        elif bone.name.endswith((".L", ".R")):
            groupes["Gauche" if bone.name.endswith(".L") else "Droite"].assign(bone)
        else:
            groupes["Queue" if bone.name.startswith("Queue") else "Axe"].assign(bone)
    groupes["Plis"].is_visible = False
    return rig


def plier(axe, vecteur, pole, a, b):
    # Même solveur à deux segments que GooGoo, sans étirement du membre.
    d = vecteur.length
    assert abs(a - b) < d <= a + b + 0.00001, (a, b, d)
    u = vecteur.normalized()
    t = (a * a - b * b + d * d) / (2 * d)
    milieu = t * u + sqrt(max(0, a * a - t * t)) * (pole - pole.dot(u) * u).normalized()
    haut = axe.rotation_difference(milieu)
    return haut, milieu.rotation_difference(vecteur - milieu) @ haut


def volant(g, t):
    # La jante du maillage Skart est à 0,61 m et inclinée de 22°.
    centre = V((0, -0.15 - g.recul, 0.22))
    inclinaison = Q(X, radians(22))
    rotation = inclinaison @ Q(Y, radians(t * (12 if g.dj else 18))) @ inclinaison.inverted()
    torse = Q(Y, radians(t * 10))
    poses = {"Colonne": torse, "Cou": torse, "Tete": torse @ Q(Z, radians(t * 35))}
    for cote, s in COTES:
        epaule = Z * g.siege + torse @ V((s * g.epaule, 0, g.hauteur))
        x, y, z = g.prise
        poignet = centre + rotation @ V((s * x, y, z))
        pole = V((s, 0.25, 0.64)) if g.dj else V((s, 0, -0.52))
        poses["Bras" + cote], poses["AvantBras" + cote] = plier(
            s * X, poignet - epaule, pole, g.coude - g.epaule, g.poignet - g.coude
        )
        poses["Main" + cote] = rotation @ inclinaison @ Q(Z, -s * pi / 2)
        x, y, z = g.appui
        cible = V((s * (x - g.hanche), y, z - g.siege))
        poses["Cuisse" + cote], poses["Tibia" + cote] = plier(
            -Z, cible, V((s * 1.35, 0, 0.18 if g.dj else 1)), g.jambe, g.jambe
        )
        poses["Pied" + cote] = Q(X, radians(-78))
    if g.queue:
        poses.update(Queue1=Q(Z, -0.06 * t) @ Q(X, 0.54), Queue2=Q(Y, -0.16 * t), Queue3=Q(Y, -0.23 * t))
    return g.siege - g.bassin, poses


def marche(g, t):
    phase = tau * t
    amplitude = 0.112 if g.dj else 0.133
    h = (-0.054 if g.dj else -0.034) - 0.012 * cos(phase * 2)
    roulis = sin(phase)
    tronc = Q(Z, (0.14 if g.dj else 0.09) * roulis) @ Q(Y, (0.085 if g.dj else 0.06) * roulis)
    tronc @= Q(X, (0.12 if g.dj else 0.035) + 0.026 * sin(phase * 2))
    poses = {"Colonne": tronc, "Cou": tronc, "Tete": Q(X, 0.04 * sin(phase * 2))}
    for cote, s in COTES:
        p = (t + (0.5 if s < 0 else 0)) % 1
        retour = max(0, (p - 0.5) * 2)
        y = amplitude * (4 * p - 1) if p < 0.5 else amplitude * cos(pi * retour)
        hauteur = (0.062 if g.dj else 0.081) * sin(pi * retour) ** 2
        pied = V((s * (0.038 if g.dj else 0.014), y, -2 * g.jambe - h + hauteur))
        poses["Cuisse" + cote], poses["Tibia" + cote] = plier(-Z, pied, -Y, g.jambe, g.jambe)
        poses["Pied" + cote] = Q(X, 0.27 * sin(pi * retour) ** 2)
        angle = cos(tau * p)
        if g.dj:
            bras = Q(X, 0.39 * angle) @ Q(Y, s * radians(58))
            avant = Q(X, -0.51 + 0.23 * angle) @ bras
        else:
            bras = Q(X, 0.50 * angle) @ Q(Y, s * radians(64))
            avant = Q(X, -0.74 + 0.22 * angle) @ bras
        poses["Bras" + cote], poses["AvantBras" + cote] = bras, avant
        poses["Main" + cote] = avant @ Q(X, -s * 0.16)
    if g.queue:
        poses.update(
            Queue1=Q(Z, 0.095 * roulis),
            Queue2=Q(Y, 0.17 * sin(phase - 0.65)),
            Queue3=Q(Y, 0.30 * sin(phase - 1.1)) @ Q(X, 0.14 * cos(2 * phase)),
        )
    return h, poses


def animer(rig, g):
    rig.animation_data_create()
    for nom, mouvement, pas in [
        ("Conduite", lambda t: volant(g, 0), 24),
        ("Gauche", lambda t: volant(g, t), 4),
        ("Droite", lambda t: volant(g, -t), 4),
        ("Marche-loop", lambda t: marche(g, t), 2),
    ]:
        action = bpy.data.actions.new(nom)
        action.use_fake_user = True
        rig.animation_data.action = action
        dernier = {}
        for i in range(0, 25, pas):
            h, rotations = mouvement(i / 24)
            bassin = rig.pose.bones["Bassin"]
            bassin.location = bassin.bone.matrix_local.to_quaternion().inverted() @ (h * Z)
            bassin.keyframe_insert("location", frame=i + 1, group="Bassin")
            for nom_os, absolue in rotations.items():
                os = rig.pose.bones[nom_os]
                repos = os.bone.matrix_local.to_quaternion()
                locale = repos.inverted() @ rotations.get(os.parent.name, Q()).inverted() @ absolue @ repos
                if nom_os in dernier and dernier[nom_os].dot(locale) < 0:
                    locale.negate()
                dernier[nom_os] = locale
                os.rotation_quaternion = locale
                os.keyframe_insert("rotation_quaternion", frame=i + 1, group=nom_os)
        rig.animation_data.action = None
    for os in rig.pose.bones:
        os.location = (0, 0, 0)
        os.rotation_quaternion = Q()
    bpy.context.scene.frame_set(1)
