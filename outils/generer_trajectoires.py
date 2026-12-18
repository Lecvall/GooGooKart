"""Capture les références physiques dans une copie, vérifie puis installe sur demande.

Par défaut : les 48 historiques ; --pistes aleatoire sélectionne les 12 du Grand Tirage.

Un Godot muet par couple piste/cylindrée ; aucun temps_medailles.gd n'est écrit. Les erreurs ou une
inversion empêchent toute installation, sans modifier les ressources existantes.
"""
import argparse
from concurrent.futures import ThreadPoolExecutor, as_completed
from datetime import datetime, timezone
import hashlib
import itertools
import json
import os
from pathlib import Path
import shutil
import sys

import essai_quatuor_medailles as banc

PISTES = ("hmigo", "blocus_2", "alpinus", "voie_lardon")
MEDAILLES = ("diamant", "or", "argent", "bronze")
RACINE = Path(__file__).resolve().parents[1]
JOBS = min(16, os.cpu_count() or 1)


def cache_pret(copie):
    cache = copie / ".godot"
    index = cache / "uid_cache.bin"
    if not (index.is_file() and (cache / "global_script_class_cache.cfg").is_file() and (cache / "imported").is_dir()):
        return False
    date = index.stat().st_mtime_ns
    return all(f.stat().st_mtime_ns <= date and f.with_suffix("").is_file()
               and f.with_suffix("").stat().st_mtime_ns <= date for f in copie.rglob("*.import"))


def preparer(godot, source, sortie, reprendre=False):
    copie = sortie / "projet"
    if reprendre:
        for relatif in ("bots/trajectoire.gd", "tests/capturer_trajectoires.gd"):
            shutil.copy(source / relatif, copie / relatif)
        hashes = banc.empreintes(copie)
    else:
        avant = banc.empreintes(source)
        shutil.copytree(source, copie, ignore=shutil.ignore_patterns(".godot"))
        hashes = banc.empreintes(copie)
        if avant != hashes or banc.empreintes(source) != hashes:
            raise RuntimeError("Des fichiers ont changé pendant la copie ; relancer")
        # Amorcer l'import isolé sans partager de fichiers modifiables avec l'éditeur.
        cache = source / ".godot"
        if (cache / "imported").is_dir():
            shutil.copytree(cache / "imported", copie / ".godot/imported")
            for nom in ("uid_cache.bin", "global_script_class_cache.cfg"):
                if (cache / nom).is_file():
                    shutil.copy2(cache / nom, copie / ".godot" / nom)
    code, version = banc.executer([godot, "--headless", "--audio-driver", "Dummy", "--version"], sortie / "profils/version", 30)
    if code or not version.strip().startswith("4.7.2."):
        raise RuntimeError("Godot 4.7.2 requis : " + version)
    if not cache_pret(copie):
        for i in range(2):
            code, texte = banc.executer(["nice", "-n", "15", godot, "--headless", "--audio-driver", "Dummy", "--path", str(copie),
                                         "--editor", "--import", "--quit"], sortie / "profils/import", 300)
            (sortie / f"imports-{i}.log").write_text(texte)
            if code or not ("ERROR:" in texte or "SCRIPT ERROR" in texte):
                break
        if code or "ERROR:" in texte or "SCRIPT ERROR" in texte:
            raise RuntimeError(f"Import isolé invalide : voir imports-{i}.log")
    # Éviter que chaque processus Godot démarre une équipe de la taille du poste.
    configuration = copie / "override.cfg"
    if not configuration.exists():
        configuration.write_text("[threading]\nworker_pool/max_threads=1\n")
    return hashes, version.strip()


def commande(godot, copie, piste, cc, script="tests/capturer_trajectoires.gd"):
    cmd = banc.commande_mesure(godot, copie, piste, cc, "initial", False)
    cmd[cmd.index("tests/essai_quatuor_medailles.gd")] = str(script)
    return cmd + ["--fantomes-physiques"]


def provenance(sortie, hashes, version):
    # Garder les horloges murales hors des .res reproductibles.
    provenance = {"godot": version, "pas_hz": 60,
                  "depart": "initial commun case 1, humain immobile, Speedrun natif", "sauvegarde_desactivee": True,
                  "source_sha256": {k: v for k, v in hashes.items() if k.startswith(("bots/", "karts/", "modes/course/"))
                                    and not k.startswith("bots/trajectoires/") and not k.endswith((".import", ".uid"))}}
    banc.ecrire_json(sortie / "provenance-source.json", provenance)
    # Le banc propage cette variable à ses enfants, sans aucun compte ni secret.
    os.environ["GGK_TRAJECTOIRE_PROVENANCE"] = str(sortie / "provenance-source.json")


def empreintes_traces(dossier, piste, cc):
    fichiers = [dossier / f"{piste}_{cc}_{m}.res" for m in MEDAILLES]
    return {f.name: hashlib.sha256(f.read_bytes()).hexdigest() for f in fichiers if f.is_file()}


def capturer(sortie, piste, cc, cmd):
    code, texte = banc.executer(cmd, sortie / "profils" / f"{piste}-{cc}", 200)
    journal = f"{piste}-{cc}.log"
    (sortie / journal).write_text(texte)
    lignes = [l.removeprefix("CAPTURE_TRAJECTOIRES ") for l in texte.splitlines() if l.startswith("CAPTURE_TRAJECTOIRES ")]
    bilan = json.loads(lignes[-1]) if lignes else {"circuit": piste, "cc": cc, "valide": False, "erreurs": ["bilan absent"]}
    bilan.update(code=code, journal=journal)
    if code or "ERROR:" in texte or "SCRIPT ERROR" in texte:
        bilan["valide"] = False
    if bilan["valide"]:
        bilan["sha256_fichiers"] = empreintes_traces(sortie / "projet/bots/trajectoires", piste, cc)
        bilan["valide"] = len(bilan["sha256_fichiers"]) == len(MEDAILLES)
    return bilan


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--sortie", type=Path, required=True)
    p.add_argument("--projet", type=Path, default=RACINE / "goo-goo-kart")
    p.add_argument("--godot", default="godot")
    p.add_argument("--pistes", nargs="+", choices=(*PISTES, "aleatoire", "empire"), default=PISTES)
    p.add_argument("--cc", nargs="+", type=int, choices=(300, 500, 1000), default=(300, 500, 1000))
    p.add_argument("--jobs", type=int, default=JOBS, help="Nombre maximal de Godot simultanés (1 pour le témoin séquentiel)")
    p.add_argument("--reprendre", action="store_true", help="Reprendre les captures valides de la copie existante")
    p.add_argument("--installer", action="store_true", help="Installer uniquement le lot complet validé")
    args = p.parse_args()
    if "empire" in args.pistes and args.cc != [1000]:
        p.error("Empire Balzamik est homologué à 1000 cc uniquement")
    if args.jobs < 1:
        p.error("--jobs doit être positif")
    if len(set(args.pistes)) != len(args.pistes) or len(set(args.cc)) != len(args.cc):
        p.error("Une même capture ne peut être demandée deux fois")
    sortie = args.sortie.resolve()
    source = args.projet.resolve()
    if sortie == source or source in sortie.parents:
        p.error("La copie doit être hors du projet source")
    sortie.mkdir(parents=True, exist_ok=True)
    copie = sortie / "projet"
    if copie.exists() and not args.reprendre:
        p.error("Le dossier de copie existe déjà, choisir un nouveau dossier ou --reprendre")
    with banc.verrou_mesure():
        if args.reprendre and not copie.exists():
            p.error("Copie existante requise pour --reprendre")
        hashes, version = preparer(args.godot, source, sortie, args.reprendre)
        source_traces = copie / "bots/trajectoires"
        if source_traces.exists() and not args.reprendre:
            shutil.rmtree(source_traces)
        source_traces.mkdir(exist_ok=True)
        manifeste = {"date_utc": datetime.now(timezone.utc).isoformat(), "source": str(source), "copie": str(copie),
                     "moteur": version.strip(), "sha256": hashes, "commandes": []}
        provenance(sortie, hashes, version)
        precedents = json.loads((sortie / "mesures.json").read_text()) if args.reprendre and (sortie / "mesures.json").exists() else []
        couples = list(itertools.product(args.pistes, args.cc))
        captures = {}
        travaux = {}
        for piste, cc in couples:
            ancien = next((b for b in precedents if b.get("circuit") == piste and b.get("cc") == cc and b.get("valide")
                           and b.get("sha256_fichiers") == empreintes_traces(source_traces, piste, cc)), None)
            if ancien:
                captures[piste, cc] = ancien
                print(piste, cc, "capture valide conservée", flush=True)
                continue
            cmd = commande(args.godot, copie, piste, cc)
            manifeste["commandes"].append(cmd)
            travaux[piste, cc] = cmd
        banc.ecrire_json(sortie / "manifeste.json", manifeste)
        with ThreadPoolExecutor(max_workers=args.jobs) as pool:
            attentes = {pool.submit(capturer, sortie, *cle, cmd): cle for cle, cmd in travaux.items()}
            for futur in as_completed(attentes):
                cle = attentes[futur]
                bilan = captures[cle] = futur.result()
                banc.ecrire_json(sortie / "mesures.json", [captures[c] for c in couples if c in captures])
                print(*cle, bilan["valide"], bilan.get("arrivees_pas"), bilan.get("erreurs"), flush=True)
        bilans = [captures[c] for c in couples]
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
