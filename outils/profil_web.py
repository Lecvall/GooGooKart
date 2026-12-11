#!/usr/bin/env python3
"""Résume un profil CPU Chromium (.cpuprofile).
Les parts WebGL et audio incluent les appels natifs sous leurs points d'entrée JS.
Usage : python3 outils/profil_web.py profil.cpuprofile [nombre]"""
import collections, json, sys

profil = json.load(open(sys.argv[1]))
nombre = int(sys.argv[2]) if len(sys.argv) > 2 else 40
noeuds = {n["id"]: n for n in profil["nodes"]}
parents = {}
for n in profil["nodes"]:
    for enfant in n.get("children", []):
        parents[enfant] = n["id"]
propre = collections.Counter()
ponts_js = collections.Counter()
total = 0
for echantillon, delta in zip(profil["samples"], profil["timeDeltas"]):
    total += delta
    noeud = noeuds[echantillon]
    nom = noeud["callFrame"]["functionName"] or "(anonyme)"
    propre[nom] += delta
    courant = echantillon
    while courant is not None:
        f = noeuds[courant]["callFrame"]["functionName"] or "(anonyme)"
        if f.startswith(("_gl", "_emscripten_gl", "_emscripten_webgl")):
            ponts_js["WebGL"] += delta
            break
        if f.startswith("_godot_audio_"):
            ponts_js["audio"] += delta
            break
        courant = parents.get(courant)
print("total %.0f ms" % (total / 1000))
for cle in ["(idle)", "(program)", "(garbage collector)"]:
    print("  %-30s %6.1f %%" % (cle, 100 * propre[cle] / total))
for nom in ("WebGL", "audio"):
    print("  %-30s %6.1f %%" % ("pont JS " + nom, 100 * ponts_js[nom] / total))
print("temps propre :")
for f, t in propre.most_common(nombre):
    print("  %6.2f %%  %s" % (100 * t / total, f[:100]))
