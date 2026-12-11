#!/usr/bin/env python3
"""Résume un profil CPU Chromium (.cpuprofile) : temps propre par fonction, et part des
appels WebGL (fonctions JS de index.js préfixées _gl / _emscripten_gl).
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
inclusif = collections.Counter()
total = 0
for echantillon, delta in zip(profil["samples"], profil["timeDeltas"]):
    total += delta
    noeud = noeuds[echantillon]
    nom = noeud["callFrame"]["functionName"] or "(anonyme)"
    propre[nom] += delta
    vus = set()
    courant = echantillon
    while courant is not None:
        f = noeuds[courant]["callFrame"]["functionName"] or "(anonyme)"
        if f not in vus:
            inclusif[f] += delta
            vus.add(f)
        courant = parents.get(courant)
print("total %.0f ms" % (total / 1000))
for cle in ["(idle)", "(program)", "(garbage collector)"]:
    print("  %-30s %6.1f %%" % (cle, 100 * propre[cle] / total))
gl = sum(t for f, t in propre.items() if f.startswith(("_gl", "_emscripten_gl", "gl")))
print("  %-30s %6.1f %%" % ("propre WebGL (JS)", 100 * gl / total))
print("temps propre :")
for f, t in propre.most_common(nombre):
    print("  %6.2f %%  %s" % (100 * t / total, f[:100]))
