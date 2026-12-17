"""Capture les références physiques dans une copie, vérifie puis installe sur demande.

Par défaut : les 48 historiques ; --pistes aleatoire sélectionne les 12 du Grand Tirage.

Godot muet et séquentiel ; aucun temps_medailles.gd n'est écrit. Les erreurs ou une
inversion empêchent toute installation, sans modifier les ressources existantes.
"""
import argparse
from datetime import datetime, timezone
import hashlib
import itertools
import json
from pathlib import Path
import shutil
import sys

import essai_quatuor_medailles as banc

PISTES = ("hmigo", "blocus_2", "alpinus", "voie_lardon")
MEDAILLES = ("diamant", "or", "argent", "bronze")
RACINE = Path(__file__).resolve().parents[1]


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--sortie", type=Path, required=True)
    p.add_argument("--projet", type=Path, default=RACINE / "goo-goo-kart")
    p.add_argument("--godot", default="godot")
    p.add_argument("--pistes", nargs="+", choices=(*PISTES, "aleatoire"), default=PISTES)
    p.add_argument("--cc", nargs="+", type=int, choices=(300, 500, 1000), default=(300, 500, 1000))
    p.add_argument("--reprendre", action="store_true", help="Reprendre les captures valides de la copie existante")
    p.add_argument("--installer", action="store_true", help="Installer uniquement le lot complet validé")
    args = p.parse_args()
    sortie = args.sortie.resolve()
    source = args.projet.resolve()
    if sortie == source or source in sortie.parents:
        p.error("La copie doit être hors du projet source")
    sortie.mkdir(parents=True, exist_ok=True)
    copie = sortie / "projet"
    if copie.exists() and not args.reprendre:
        p.error("Le dossier de copie existe déjà, choisir un nouveau dossier ou --reprendre")
    with banc.verrou_mesure():
        if args.reprendre:
            if not copie.exists():
                p.error("Copie existante requise pour --reprendre")
            for relatif in ("bots/trajectoire.gd", "tests/capturer_trajectoires.gd"):
                shutil.copy(source / relatif, copie / relatif)
            hashes = banc.empreintes(copie)
        else:
            avant = banc.empreintes(source)
            shutil.copytree(source, copie, ignore=shutil.ignore_patterns(".godot"))
            hashes = banc.empreintes(copie)
            if avant != hashes or banc.empreintes(source) != hashes:
                raise RuntimeError("Des fichiers ont changé pendant la copie ; relancer")
        source_traces = copie / "bots/trajectoires"
        if source_traces.exists() and not args.reprendre:
            shutil.rmtree(source_traces)
        source_traces.mkdir(exist_ok=True)
        code, version = banc.executer([args.godot, "--headless", "--audio-driver", "Dummy", "--version"], sortie / "profils/version", 30)
        if code or not version.strip().startswith("4.7.2."):
            raise RuntimeError("Godot 4.7.2 requis : " + version)
        manifeste = {"date_utc": datetime.now(timezone.utc).isoformat(), "source": str(source), "copie": str(copie),
                     "moteur": version.strip(), "sha256": hashes, "commandes": []}
        banc.ecrire_json(sortie / "manifeste.json", manifeste)
        for i in range(2):
            code, texte = banc.executer(["nice", "-n", "15", args.godot, "--headless", "--audio-driver", "Dummy", "--path", str(copie),
                                         "--editor", "--import", "--quit"], sortie / "profils/import", 300)
            (sortie / f"imports-{i}.log").write_text(texte)
            if code or not ("ERROR:" in texte or "SCRIPT ERROR" in texte):
                break
        if code or "ERROR:" in texte or "SCRIPT ERROR" in texte:
            raise RuntimeError("Import isolé invalide : voir imports.log")
        provenance = {"date_utc": manifeste["date_utc"], "godot": version.strip(), "pas_hz": 60,
                      "depart": "initial commun case 1, humain immobile, Speedrun natif", "sauvegarde_desactivee": True,
                      "source_sha256": {k: v for k, v in hashes.items() if k.startswith(("bots/", "karts/", "modes/course/"))
                                        and not k.startswith("bots/trajectoires/") and not k.endswith((".import", ".uid"))}}
        banc.ecrire_json(sortie / "provenance-source.json", provenance)
        # Le banc propage cette variable à ses enfants, sans aucun compte ni secret.
        import os
        os.environ["GGK_TRAJECTOIRE_PROVENANCE"] = str(sortie / "provenance-source.json")
        precedents = json.loads((sortie / "mesures.json").read_text()) if args.reprendre and (sortie / "mesures.json").exists() else []
        bilans = []
        for piste, cc in itertools.product(args.pistes, args.cc):
            ancien = next((b for b in precedents if b.get("circuit") == piste and b.get("cc") == cc and b.get("valide")
                           and all((source_traces / f"{piste}_{cc}_{m}.res").exists() for m in MEDAILLES)), None)
            if ancien:
                bilans.append(ancien)
                print(piste, cc, "capture valide conservée", flush=True)
                continue
            commande = banc.commande_mesure(args.godot, copie, piste, cc, "initial", False)
            commande[commande.index("tests/essai_quatuor_medailles.gd")] = "tests/capturer_trajectoires.gd"
            commande += ["--fantomes-physiques"]
            manifeste["commandes"].append(commande)
            banc.ecrire_json(sortie / "manifeste.json", manifeste)
            code, texte = banc.executer(commande, sortie / "profils" / f"{piste}-{cc}", 200)
            journal = f"{piste}-{cc}.log"
            (sortie / journal).write_text(texte)
            lignes = [l.removeprefix("CAPTURE_TRAJECTOIRES ") for l in texte.splitlines() if l.startswith("CAPTURE_TRAJECTOIRES ")]
            bilan = json.loads(lignes[-1]) if lignes else {"circuit": piste, "cc": cc, "valide": False, "erreurs": ["bilan absent"]}
            bilan.update(code=code, journal=journal)
            if code or "ERROR:" in texte or "SCRIPT ERROR" in texte:
                bilan["valide"] = False
            bilans.append(bilan)
            banc.ecrire_json(sortie / "mesures.json", bilans)
            print(piste, cc, bilan["valide"], bilan.get("arrivees_pas"), bilan.get("erreurs"), flush=True)
        valide = len(bilans) == len(args.pistes) * len(args.cc) and all(b["valide"] for b in bilans)
        attendus = {f"{piste}_{cc}_{m}.res" for piste, cc, m in itertools.product(args.pistes, args.cc, MEDAILLES)}
        presents = {f.name for f in source_traces.glob("*.res")}
        valide = valide and presents == attendus
        catalogue = {"version_format": 1, "hz": 60, "date_utc": manifeste["date_utc"], "moteur": version.strip(),
                     "captures": bilans, "valide": valide,
                     "ressources": {f.name: {"octets": f.stat().st_size, "sha256": hashlib.sha256(f.read_bytes()).hexdigest()}
                                    for f in sorted(source_traces.glob("*.res"))}}
        banc.ecrire_json(sortie / "catalogue.json", catalogue)
        if not valide:
            return 1
        if args.installer:
            if (source / "bots/trajectoire.gd").read_bytes() != (copie / "bots/trajectoire.gd").read_bytes():
                raise RuntimeError("Le lecteur a changé : revalider avant installation")
            destination = source / "bots/trajectoires"
            destination.mkdir(exist_ok=True)
            precedent = destination / "provenance.json"
            if precedent.exists():
                ancien = json.loads(precedent.read_text())
                if not ancien.get("valide"):
                    raise RuntimeError("Le catalogue existant n'est pas homologué")
                for nom, info in ancien.get("ressources", {}).items():
                    if nom not in catalogue["ressources"]:
                        if hashlib.sha256((destination / nom).read_bytes()).hexdigest() != info["sha256"]:
                            raise RuntimeError("Référence existante modifiée : " + nom)
                captures = {(c["circuit"], c["cc"]): c for c in ancien.get("captures", [])}
                captures.update({(c["circuit"], c["cc"]): c for c in catalogue["captures"]})
                ressources = dict(ancien.get("ressources", {}))
                ressources.update(catalogue["ressources"])
                catalogue["captures"] = list(captures.values())
                catalogue["ressources"] = ressources
            for fichier in sorted(source_traces.glob("*.res")):
                shutil.copy2(fichier, destination / fichier.name)
            banc.ecrire_json(destination / "provenance.json", catalogue)
            print(f"{len(attendus)} ressources validées installées, catalogue de {len(catalogue['ressources'])} références, aucun temps de classement écrit", flush=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
