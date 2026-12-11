#!/usr/bin/env python3
"""Agrège la sortie du profileur local de Godot (godot -d --profiling ...) : une image
relevée par seconde, temps propre et total par fonction GDScript.
Usage : python3 outils/profil_scripts.py journal.log [nombre]"""
import collections, re, sys

propre, total, appels = collections.Counter(), collections.Counter(), collections.Counter()
images, cumul_scripts, cumul_image = 0, 0.0, 0.0
fonction = None
for ligne in open(sys.argv[1], errors="replace"):
    m = re.match(r"FRAME: total: ([\d.e-]+) script: ([\d.e-]+)", ligne)
    if m:
        images += 1
        cumul_image += float(m.group(1))
        cumul_scripts += float(m.group(2))
        continue
    m = re.match(r"\d+:(res://.*)", ligne.strip())
    if m:
        fonction = m.group(1)
        continue
    m = re.match(r"\s*total: ([\d.e-]+)/\S+ %\s+self: ([\d.e-]+)/\S+ % tcalls: (\d+)", ligne)
    if m and fonction:
        total[fonction] += float(m.group(1))
        propre[fonction] += float(m.group(2))
        appels[fonction] += int(m.group(3))
        fonction = None
n = max(images, 1)
print("%d images relevées, scripts %.3f ms par image relevée (image %.3f ms)" % (
    images, 1000 * cumul_scripts / n, 1000 * cumul_image / n))
somme = sum(propre.values()) or 1
for f, t in propre.most_common(int(sys.argv[2]) if len(sys.argv) > 2 else 30):
    print("  propre %6.3f ms  %5.1f %%  total %6.3f ms  appels %5.1f  %s" % (
        1000 * t / n, 100 * t / somme, 1000 * total[f] / n, appels[f] / n, f))
