"""Armature et poses FK. Les cibles en mètres servent uniquement à écrire les clés."""
from math import cos, sin, tau, pi, sqrt, radians

import bpy
from mathutils import Quaternion, Vector as V

BASSIN, JAMBE = .634, .266
TETE = BASSIN + .377
EPAULE, COUDE, POIGNET = .14, .318, .485
COTES = [(".L", 1), (".R", -1)]
X, Y, Z = V((1, 0, 0)), V((0, 1, 0)), V((0, 0, 1))
ID = Quaternion()


def squelette(scene):
    armature = bpy.data.armatures.new("GooGoo")
    rig = bpy.data.objects.new("GooGoo", armature)
    collection = bpy.data.collections.new("00 • Armature")
    scene.collection.children.link(collection)
    collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode='EDIT')

    def os(nom, parent, a, b, connecte=False):
        joint = armature.edit_bones.new(nom)
        joint.head, joint.tail = a, b
        if parent:
            joint.parent = armature.edit_bones[parent]
            joint.use_connect = connecte

    os("Racine", None, (0,0,0), (0,.18,0))
    os("Bassin", "Racine", BASSIN*Z, (BASSIN+.065)*Z)
    os("Ourlet", "Bassin", (0,-.157,BASSIN+.01), (0,-.157,BASSIN+.085))
    os("Colonne", "Bassin", BASSIN*Z, (TETE-.064)*Z)
    os("Cou", "Colonne", (TETE-.064)*Z, TETE*Z, True)
    os("Tete", "Cou", TETE*Z, (TETE+.48)*Z, True)
    for cote, s in COTES:
        haut = Z*(BASSIN+.272)
        bras = [haut + s*d*X for d in (EPAULE, COUDE, POIGNET, POIGNET+.09)]
        jambes = [s*.105*X + (BASSIN-d*JAMBE)*Z for d in range(3)]
        os("Bras"+cote, "Colonne", bras[0], bras[1])
        os("AvantBras"+cote, "Bras"+cote, bras[1], bras[2], True)
        os("Main"+cote, "AvantBras"+cote, bras[2], bras[3], True)
        os("Cuisse"+cote, "Bassin", jambes[0], jambes[1])
        os("Tibia"+cote, "Cuisse"+cote, jambes[1], jambes[2], True)
        os("Pied"+cote, "Tibia"+cote, jambes[2], jambes[2]-.15*Y-.057*Z, True)
        os("Coude"+cote, "Bras"+cote, bras[1], bras[1]+.045*s*X, True)
        os("Genou"+cote, "Cuisse"+cote, jambes[1], jambes[1]-.06*Z, True)
    bpy.ops.object.mode_set(mode='OBJECT')
    central = armature.collections.new("Tronc")
    gauche = armature.collections.new("Gauche")
    droite = armature.collections.new("Droite")
    plis = armature.collections.new("Plis automatiques")
    for bone in armature.bones:
        if bone.name.startswith(("Coude", "Genou")):
            plis.assign(bone)
            cible = "AvantBras" if bone.name.startswith("Coude") else "Tibia"
            copie = rig.pose.bones[bone.name].constraints.new('COPY_ROTATION')
            copie.target = rig
            copie.subtarget = cible + bone.name[-2:]
            copie.influence = .5
            copie.name = "Demi-flexion"
        elif bone.name.endswith(".L"):
            gauche.assign(bone)
        elif bone.name.endswith(".R"):
            droite.assign(bone)
        else:
            central.assign(bone)
    plis.is_visible = False
    return rig


def plier(axe, vecteur, pole, a, b):
    """Résolution à deux segments sans étirement ni torsion relative du coude."""
    d = vecteur.length
    assert abs(a-b) < d <= a+b+.00001, d
    u = vecteur.normalized()
    t = (a*a - b*b + d*d)/(2*d)
    milieu = t*u + sqrt(max(0, a*a-t*t))*(pole-pole.dot(u)*u).normalized()
    haut = axe.rotation_difference(milieu)
    bas = milieu.rotation_difference(vecteur-milieu) @ haut
    return haut, bas


def volant(t):
    # Le maillage de la jante est centré à 61 cm du sol, incliné de 22°.
    centre = V((0, -.23, .22))
    inclinaison = Quaternion(X, radians(22))
    rotation = inclinaison @ Quaternion(Y, radians(t*17)) @ inclinaison.inverted()
    torse = Quaternion(Y, radians(t*10))
    poses = {"Colonne": torse, "Cou": torse, "Tete": torse @ Quaternion(Z, radians(t*35))}
    for cote,s in COTES:
        epaule = Z*.043 + torse @ V((s*EPAULE,0,.272))
        poignet = centre + rotation @ V((s*.139,.061,.041))
        bras, avant = plier(s*X, poignet-epaule, V((s*.87,0,-.45)), COUDE-EPAULE, POIGNET-COUDE)
        poses["Bras"+cote], poses["AvantBras"+cote] = bras, avant
        poses["Main"+cote] = rotation @ inclinaison @ Quaternion(Z, -s*pi/2)
        hanche = V((s*.105,0,.043))
        pied = V((s*.314,-.476,.067))
        poses["Cuisse"+cote], poses["Tibia"+cote] = plier(-Z, pied-hanche, V((s*.83,0,1)), JAMBE, JAMBE)
        poses["Pied"+cote] = Quaternion(X, radians(-78))
    return .043-BASSIN, poses


def marche(t):
    # En appui, le pied à plat recule à vitesse constante. Le retour dessine un arc.
    phase = tau*t
    h = -.029-.012*cos(phase*2)
    roulis = sin(phase)
    tronc = Quaternion(Z, .10*roulis) @ Quaternion(Y, .055*roulis)
    poses = {"Colonne": tronc, "Cou": tronc, "Tete": Quaternion(X, .032*sin(phase*2))}
    for cote,s in COTES:
        p = (t + (.5 if s < 0 else 0)) % 1
        retour = max(0, (p-.5)*2)
        y = .32*(p*2-.5) if p < .5 else .16*cos(pi*retour)
        hauteur = .105*sin(pi*retour)**2
        pied = V((s*.014,y,-2*JAMBE-h+hauteur))
        poses["Cuisse"+cote], poses["Tibia"+cote] = plier(-Z, pied, -Y, JAMBE, JAMBE)
        poses["Pied"+cote] = Quaternion(X, .40*sin(pi*retour)**2)
        angle = cos(tau*p)
        bras = Quaternion(X, .46*angle) @ Quaternion(Y, s*radians(60))
        avant = Quaternion(X, -.32+.16*angle) @ bras
        poses["Bras"+cote], poses["AvantBras"+cote] = bras, avant
        poses["Main"+cote] = avant @ Quaternion(X, -s*.12)
    return h, poses


def animer(scene, rig):
    rig.animation_data_create()
    for nom, mouvement, pas in [
        ("Conduite", lambda t: volant(0), 24),
        ("Gauche", lambda t: volant(t), 4),
        ("Droite", lambda t: volant(-t), 4),
        ("Marche-loop", marche, 2),
    ]:
        action = bpy.data.actions.new(nom)
        action.use_fake_user = True
        rig.animation_data.action = action
        dernier = {}
        for i in range(0,25,pas):
            h, rotations = mouvement(i/24)
            bassin = rig.pose.bones["Bassin"]
            bassin.location = bassin.bone.matrix_local.to_quaternion().inverted() @ (h*Z)
            bassin.keyframe_insert("location", frame=i+1, group="Bassin")
            ourlet = rig.pose.bones["Ourlet"]
            levee = .019 + .006*sin(tau*i/12) if mouvement == marche else .122
            ourlet.location = ourlet.bone.matrix_local.to_quaternion().inverted() @ (levee*Z)
            ourlet.keyframe_insert("location", frame=i+1, group="Ourlet")
            for nom_os, absolue in rotations.items():
                os = rig.pose.bones[nom_os]
                repos = os.bone.matrix_local.to_quaternion()
                parent = rotations.get(os.parent.name, ID)
                locale = repos.inverted() @ parent.inverted() @ absolue @ repos
                if nom_os in dernier and dernier[nom_os].dot(locale) < 0:
                    locale.negate()
                dernier[nom_os] = locale
                os.rotation_quaternion = locale
                os.keyframe_insert("rotation_quaternion", frame=i+1, group=nom_os)
        rig.animation_data.action = None
    for os in rig.pose.bones:
        os.location = (0,0,0)
        os.rotation_quaternion = ID
    scene.frame_set(1)
