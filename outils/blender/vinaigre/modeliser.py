"""Depuis la racine du dépôt : blender -b --python outils/blender/vinaigre/modeliser.py."""

import math
import random
from pathlib import Path

import bpy
from mathutils import Vector, noise

OUT = Path(__file__).resolve().parents[3] / "goo-goo-kart/assets/pilotes/vinaigre"
rng = random.Random(1812)
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete()
material = bpy.data.materials.new("Couleurs de Vinaigre")
material.use_nodes = True
nodes = material.node_tree.nodes
paint = nodes.new("ShaderNodeVertexColor")
paint.layer_name = "Palette"
shader = nodes.get("Principled BSDF")
material.node_tree.links.new(paint.outputs["Color"], shader.inputs["Base Color"])
shader.inputs["Roughness"].default_value = 0.78
# Tuile de microrelief pour le poil ras : couleurs de sommets pour la teinte,
# normale tangentielle pour les mèches. Périodique sur les deux axes.
fur_material = material.copy()
fur_material.name = "Peau lainée"
fur_nodes = fur_material.node_tree.nodes
fur_links = fur_material.node_tree.links
side = 128
heights = []
for y in range(side):
    for x in range(side):
        u, v = x * math.tau / side, y * math.tau / side
        p = Vector(
            (math.cos(u) * 9, math.sin(u) * 9 + math.cos(v) * 5, math.sin(v) * 5)
        )
        heights.append(noise.noise(p) + 0.25 * noise.noise(p * 2.7))
pixels = []
for y in range(side):
    for x in range(side):
        dx = heights[y * side + (x + 1) % side] - heights[y * side + (x - 1) % side]
        dy = heights[((y + 1) % side) * side + x] - heights[((y - 1) % side) * side + x]
        normal = Vector((-dx * 0.65, -dy * 0.65, 1)).normalized()
        pixels.extend([*(0.5 + 0.5 * c for c in normal), 1])
relief = bpy.data.images.new("Laine", width=side, height=side)
relief.colorspace_settings.name = "Non-Color"
relief.pixels.foreach_set(pixels)
relief.pack()
texture = fur_nodes.new("ShaderNodeTexImage")
texture.image = relief
normal_map = fur_nodes.new("ShaderNodeNormalMap")
fur_links.new(texture.outputs["Color"], normal_map.inputs["Color"])
fur_links.new(
    normal_map.outputs["Normal"], fur_nodes.get("Principled BSDF").inputs["Normal"]
)

skin, belly, shell = "60c939", "f7df82", "399c37"
cream, fur, shear, leather = "e8dbab", "4c3b32", "bfaa8b", "574030"
ochre, green, steel = "d9993b", "69d844", "777a80"


# Coordonnées de la scène Godot : x transversal, y vertical, -z vers le volant.
def xyz(p):
    return Vector((p[0], -p[2], p[1]))


def finish(obj, color, fuzz=0, smooth=True):
    rgb = [int(color[k : k + 2], 16) / 255 for k in (0, 2, 4)]
    attr = obj.data.color_attributes.new(
        name="Palette", type="BYTE_COLOR", domain="POINT"
    )
    for v in obj.data.vertices:
        shade = 1 + rng.uniform(-fuzz, fuzz)
        attr.data[v.index].color_srgb = [min(1, x * shade) for x in rgb] + [1]
    obj.data.materials.append(fur_material if fuzz > 0.12 else material)
    for poly in obj.data.polygons:
        poly.use_smooth = smooth
    return obj


def ball(pos, radii, color, n=14, rings=8, power=1, fuzz=0):
    bpy.ops.mesh.primitive_uv_sphere_add(
        segments=max(8, round(n * 0.88)),
        ring_count=max(4, round(rings * 0.85)),
        location=xyz(pos),
    )
    obj = bpy.context.object
    for v in obj.data.vertices:
        d = 1 + rng.uniform(-fuzz, fuzz) * 0.13
        v.co = [
            math.copysign(abs(t) ** power, t) * r * d
            for t, r in zip(v.co, (radii[0], radii[2], radii[1]))
        ]
    return finish(obj, color, fuzz)


def link(a, b, ra, rb, color, n=12):
    delta = xyz(b) - xyz(a)
    bpy.ops.mesh.primitive_cone_add(
        vertices=n,
        radius1=ra,
        radius2=rb,
        depth=delta.length,
        location=(xyz(a) + xyz(b)) / 2,
    )
    obj = bpy.context.object
    obj.rotation_euler = delta.to_track_quat("Z", "Y").to_euler()
    return finish(obj, color)


def limb(a, b, r, color):
    obj = ball((0, 0, 0), (r, (xyz(a) - xyz(b)).length / 2 + r * 0.45, r), color)
    obj.location = (xyz(a) + xyz(b)) / 2
    obj.rotation_euler = (xyz(b) - xyz(a)).to_track_quat("Z", "Y").to_euler()


def box(p, r, color, bevel=0.012):
    bpy.ops.mesh.primitive_cube_add(size=2, location=xyz(p))
    obj = bpy.context.object
    for v in obj.data.vertices:
        v.co.x *= r[0]
        v.co.y *= r[2]
        v.co.z *= r[1]
    mod = obj.modifiers.new("Arêtes adoucies", "BEVEL")
    mod.width = bevel
    mod.segments = 1
    bpy.ops.object.modifier_apply(modifier=mod.name)
    return finish(obj, color, smooth=False)


# Un seul morph déplace tous les patins jusqu’à la position du patin suivant.
# Les galets, le volant et la caisse gardent les mêmes sommets aux deux poses.
next_cleat = {}


def cleat(x, y, z, angle, next_y, next_z, next_angle):
    section = [
        (-0.032, -0.015),
        (0.032, -0.015),
        (0.032, 0.009),
        (0.025, 0.020),
        (-0.025, 0.020),
        (-0.032, 0.009),
    ]
    verts = []
    for side in (-0.148, 0.148):
        for dz, dy in section:
            verts.append(
                (
                    x + side,
                    y + dy * math.cos(angle) - dz * math.sin(angle),
                    z + dz * math.cos(angle) + dy * math.sin(angle),
                )
            )
    faces = [tuple(range(6)), tuple(range(6, 12))]
    faces.extend((i, (i + 1) % 6, (i + 1) % 6 + 6, i + 6) for i in range(6))
    solid("Patin", verts, faces, "777679")
    for p, (dz, dy) in zip(verts, section * 2):
        destination = (
            p[0],
            next_y + dy * math.cos(next_angle) - dz * math.sin(next_angle),
            next_z + dz * math.cos(next_angle) + dy * math.sin(next_angle),
        )
        next_cleat[tuple(round(v, 5) for v in xyz(p))] = xyz(destination)


def solid(name, verts, faces, color):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([xyz(p) for p in verts], [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    import bmesh

    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    return finish(obj, color, smooth=False)


def export(name):
    bpy.ops.object.select_all(action="SELECT")
    bpy.context.view_layer.objects.active = bpy.context.selected_objects[0]
    bpy.ops.object.join()
    obj = bpy.context.object
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if next_cleat:
        obj.shape_key_add(name="Repos")
        pose = obj.shape_key_add(name="Avance")
        for vertex in obj.data.vertices:
            key = tuple(round(v, 5) for v in vertex.co)
            if key in next_cleat:
                pose.data[vertex.index].co = next_cleat[key]
    obj.name = name
    obj.data.calc_loop_triangles()
    print(name, len(obj.data.loop_triangles), "triangles")
    bpy.ops.export_scene.gltf(
        filepath=str(OUT / (name + ".glb")), export_yup=True, export_animations=False
    )
    bpy.ops.object.delete()


# Tête pivotante, gros museau, yeux et chapka à revers rectangulaire.
ball((0, 0.086, -0.035), (0.224, 0.211, 0.201), skin, 22, 12)
ball((0, 0.065, -0.157), (0.213, 0.126, 0.159), skin, 18, 9)
for s in (-1, 1):
    ball((s * 0.092, 0.165, -0.201), (0.091, 0.099, 0.071), "fffbee", 16, 9)
    ball((s * 0.092, 0.165, -0.267), (0.027, 0.043, 0.017), "242121", 12, 7)
    ball((s * 0.092 - 0.008, 0.183, -0.279), (0.006, 0.007, 0.004), "f7f0dc", 8, 4)
ball((0, 0.056, -0.301), (0.162, 0.034, 0.028), "42352c", 20, 7, 0.28, 0.09)
ball((0, 0.264, -0.026), (0.245, 0.148, 0.213), fur, 26, 12, 0.72, 0.16)
ball((0, 0.295, -0.214), (0.19, 0.084, 0.047), shear, 26, 10, 0.39, 0.18)
for s in (-1, 1):
    for x, r, c in [
        (0.214, (0.057, 0.145, 0.14), shear),
        (0.236, (0.045, 0.133, 0.123), fur),
    ]:
        flap = ball((s * x, 0.158, -0.016), r, c, 16, 8, 0.50, 0.14)
        flap.rotation_euler.y = -s * 0.18
    ball((s * 0.234, 0.002, -0.006), (0.019, 0.055, 0.036), leather, 12, 6, 0.5)
    ball((s * 0.252, -0.014, -0.006), (0.008, 0.015, 0.015), "ad8e66", 10, 6)
star = []
for i in range(10):
    t = i * math.pi / 5
    r = 0.053 if i % 2 == 0 else 0.024
    star.append((r * math.sin(t), 0.299 + r * math.cos(t), -0.263))
solid(
    "Étoile émaillée",
    star + [(0, 0.299, -0.28)],
    [(i, (i + 1) % 10, 10) for i in range(10)] + [tuple(reversed(range(10)))],
    "bb3027",
)
export("visage")

# Buste assis et écailles horizontales du plastron.
ball((0, 0.215, 0.005), (0.236, 0.265, 0.194), skin, 18, 10)
ball((0, 0.205, -0.082), (0.225, 0.247, 0.165), "c9af58", 18, 9)
for y, rx, ry, z, rz in [
    (0.10, 0.211, 0.101, -0.103, 0.142),
    (0.216, 0.223, 0.097, -0.105, 0.157),
    (0.325, 0.202, 0.089, -0.088, 0.151),
]:
    ball((0, y, z), (rx, ry, rz), belly, 18, 8, 0.82)
ball((0, 0.224, 0.098), (0.27, 0.302, 0.109), cream, 20, 11)
ball((0, 0.231, 0.144), (0.256, 0.284, 0.166), shell, 20, 11)
# La calotte centrale et les deux écailles latérales restent lisibles en poursuite.
ball((0, 0.252, 0.281), (0.125, 0.169, 0.034), "51ac3e", 14, 8, 0.8)
for s in (-1, 1):
    ball((s * 0.15, 0.22, 0.251), (0.072, 0.129, 0.036), "439e38", 12, 7)
    limb((s * 0.199, 0.30, -0.04), (s * 0.284, 0.21, -0.117), 0.077, skin)
    limb((s * 0.284, 0.21, -0.117), (s * 0.177, 0.225, -0.287), 0.066, skin)
    ball((s * 0.162, 0.234, -0.305), (0.067, 0.058, 0.068), skin, 12, 7)
    for i in range(3):
        ball(
            (s * (0.13 + i * 0.027), 0.23 - i * 0.007, -0.354),
            (0.018, 0.021, 0.027),
            skin,
            8,
            4,
        )
    ball((s * 0.175, 0.065, -0.226), (0.09, 0.091, 0.13), skin)
    ball((s * 0.179, 0.064, -0.352), (0.093, 0.062, 0.105), "f4d875", 14, 6, 0.72)
    ball((s * 0.179, 0.085, -0.36), (0.092, 0.077, 0.105), ochre, 14, 7, 0.74)
export("buste")

# Châssis en coin, médaille inclinée et volant à trois branches.
box((0, 0.238, -0.01), (0.49, 0.059, 0.80), green)
verts = [
    (s * x, y, z)
    for s in (-1, 1)
    for x, y, z in [(0.168, 0.29, -0.80), (0.168, 0.29, -0.47), (0.135, 0.475, -0.54)]
]
solid(
    "Capot",
    verts,
    [(0, 1, 2), (3, 4, 5), (0, 1, 4, 3), (1, 2, 5, 4), (2, 0, 3, 5)],
    green,
)
badge = ball((0, 0.38, -0.682), (0.074, 0.013, 0.067), "ffeb78", 16, 6)
badge.rotation_euler.x = -0.62
# Position du volant et des mains en coordonnées du châssis.
hub = (0, 0.582, -0.151)
link((0, 0.315, -0.325), hub, 0.026, 0.027, leather)


def rim(t):
    return (
        0.171 * math.cos(t),
        hub[1] + 0.125 * math.sin(t),
        hub[2] + 0.086 * math.sin(t),
    )


for i in range(24):
    link(
        rim(i * math.tau / 24), rim((i + 1) * math.tau / 24), 0.018, 0.018, "272625", 8
    )
for t in (0, math.pi, math.pi * 1.5):
    link(hub, rim(t), 0.012, 0.013, "302e2c", 8)
for s in (-1, 1):
    a = (s * 0.248, 0.319, 0.43)
    b = (s * 0.40, 0.706, 0.68)
    link(a, b, 0.054, 0.084, steel)
    link((s * 0.383, 0.665, 0.653), b, 0.092, 0.092, "52545a")
    link(b, (s * 0.4, 0.80, 0.69), 0.011, 0.052, green)
    ball((s * 0.4, 0.818, 0.69), (0.062, 0.066, 0.059), green, 12, 7)
    # Patins autour de deux demi-cercles reliés par deux brins droits.
    x = s * 0.5
    dark = "3e4044"
    radius = 0.17
    span = 0.535
    box((x, 0.198, 0), (0.137, 0.159, span), dark)
    for z in (-span, span):
        link((x - 0.133, 0.198, z), (x + 0.133, 0.198, z), radius, radius, dark, 20)
    path = []
    for i in range(16):
        path.append((0.198 + radius, -span + (i + 0.5) * 2 * span / 16, 0))
    for i in range(8):
        t = (i + 0.5) * math.pi / 8
        path.append((0.198 + radius * math.cos(t), span + radius * math.sin(t), t))
    for i in range(16):
        path.append((0.198 - radius, span - (i + 0.5) * 2 * span / 16, math.pi))
    for i in range(8):
        t = math.pi + (i + 0.5) * math.pi / 8
        path.append((0.198 + radius * math.cos(t), -span + radius * math.sin(t), t))
    for index, current in enumerate(path):
        cleat(x, *current, *path[(index + 1) % len(path)])
    for z, r, c in [
        (-span, 0.133, ochre),
        (span, 0.133, ochre),
        (-0.28, 0.074, steel),
        (0, 0.074, steel),
        (0.28, 0.074, steel),
    ]:
        link((s * 0.62, 0.181, z), (s * 0.646, 0.181, z), r, r, c, 16)
        link(
            (s * 0.646, 0.181, z),
            (s * 0.654, 0.181, z),
            r * 0.45,
            r * 0.45,
            "74593b" if r > 0.1 else dark,
            10,
        )
export("chenilles")
