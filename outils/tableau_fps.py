#!/usr/bin/env python3
"""Tableau Markdown des sorties de banc_jeu.cjs (une ligne JSON par arène).
Usage : python3 outils/tableau_fps.py étiquette=fichier.json [étiquette=fichier.json ...]
Les durées décrivent le régime établi (après les 5 premières secondes de partie) ;
« pire » est le maximum sur toute la manche, démarrage compris."""
import json, sys

print("| Arène | Version | FPS moy | Image moy / p50 / p95 / p99 (ms) | Max établi / pire (ms) "
      "| >33 / >50 ms | Scripts (ms) | Physique Jolt (ms) | Rendu CPU / GPU (ms) "
      "| Navigateur actif moy / p95 (ms) | Dessins moy / max | Primitives moy / max |")
print("|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|")
lignes = []
for rang, argument in enumerate(sys.argv[1:]):
    etiquette, fichier = argument.split("=", 1)
    for texte in open(fichier):
        d = json.loads(texte)
        lignes.append((d["arene"], rang, etiquette, d))
ordre = ["palais", "docks", "mine", "toits", "lac"]
lignes.sort(key=lambda l: (ordre.index(l[0]) if l[0] in ordre else 9, l[1]))
for arene, _rang, etiquette, d in lignes:
    e, f = d["etabli_ms"], d["frames_ms"]
    scripts = d["scripts_process_ms"]["moy"] + d["scripts_physique_ms"]["moy"]
    raf = d.get("raf") or {}
    navigateur = "%.1f / %.1f" % (raf["traitement_moy"], raf["traitement_p95"]) if "traitement_moy" in raf else "—"
    gpu = d["rendu_gpu_ms"]["moy"]
    print("| %s | %s | %.1f | %.2f / %.2f / %.2f / %.2f | %.0f / %.0f | %d / %d | %.2f | %.2f | %.2f / %s | %s | %.0f / %.0f | %.0fk / %.0fk |" % (
        arene, etiquette, 1000 / e["moy"], e["moy"], e["p50"], e["p95"], e["p99"], e["max"], f["max"],
        e["sup33"], e["sup50"], scripts, d["moteur_physique_ms"]["moy"], d["rendu_cpu_ms"]["moy"],
        "%.2f" % gpu if d["mode"] == "natif" and gpu > 0 else "—",
        navigateur, d["appels"]["moy"], d["appels"]["max"],
        d["primitives"]["moy"] / 1000, d["primitives"]["max"] / 1000))
