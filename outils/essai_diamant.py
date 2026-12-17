"""Mesure les commandes Diamant dans une copie importée, sans compte ni publication.

Exemple : python3 outils/essai_diamant.py --sortie /tmp/mesures-diamant
Le chrono officiel est contrôlé en cadence réelle par défaut. --accelere compare
uniquement les pas physiques : les millisecondes d'horloge de ce mode ne sont pas
des temps de course. Les scripts ne créent aucun joueur humain ni ticket réseau.
"""

import argparse
import concurrent.futures
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile


CIRCUITS = ("googoo", "alpinus", "blocus_2", "voie_lardon", "hmigo")
RACINE = Path(__file__).resolve().parents[1]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--projet", type=Path, default=RACINE / "goo-goo-kart")
    parser.add_argument("--sortie", type=Path, required=True)
    parser.add_argument("--pistes", nargs="+", choices=CIRCUITS, default=CIRCUITS)
    parser.add_argument("--cc", nargs="+", type=int, choices=(300, 500, 1000), default=(300, 500, 1000))
    parser.add_argument("--godot", default="godot")
    parser.add_argument("--workers", type=int, default=4)
    parser.add_argument("--accelere", action="store_true")
    parser.add_argument("--natif", action="store_true", help="Un humain immobile et les quatre fantômes, avec leur création native")
    parser.add_argument("--avec-or", action="store_true")
    parser.add_argument("--individuel", action="store_true", help="Diamant seul, sans les trois témoins")
    parser.add_argument("--case", type=int, choices=(1, 2), default=1)
    parser.add_argument("--modes", nargs="+", choices=("depart", "relance"), default=("depart", "relance"))
    args = parser.parse_args()
    if args.natif and (args.case != 1 or args.individuel):
        parser.error("Le quatuor natif utilise sa grille commune de première case")
    args.sortie.mkdir(parents=True, exist_ok=True)
    resultats = []
    with tempfile.TemporaryDirectory(prefix="ggk-diamant-verification-") as temporaire:
        copie = Path(temporaire) / "projet"
        shutil.copytree(args.projet, copie, ignore=shutil.ignore_patterns(".godot"))
        profil = Path(temporaire) / "profils"
        environnement = dict(os.environ, XDG_DATA_HOME=str(profil),
                             XDG_CONFIG_HOME=str(profil / "config"), XDG_CACHE_HOME=str(profil / "cache"))
        with (args.sortie / "imports.log").open("w") as journal:
            subprocess.run([args.godot, "--headless", "--audio-driver", "Dummy", "--path", str(copie), "--editor", "--import", "--quit"],
                           stdout=journal, stderr=subprocess.STDOUT, env=environnement, check=True, timeout=240)

        def mesurer(cas):
            piste, cc, medaille, mode = cas
            nom = f"{piste}_{cc}_{medaille}_{mode}_case{args.case}"
            commande = [args.godot, "--headless", "--audio-driver", "Dummy", "--path", str(copie)]
            commande += ["--fixed-fps", "10"] if args.accelere else ["--max-fps", "120"]
            if args.natif:
                commande += ["-s", "tests/essai_quatuor_medailles.gd", "--", "--solo", "--mode", "course",
                             "--piste", f"res://modes/course/{piste}/{piste}.tscn", "--cylindree", str(cc),
                             "--fantomes", "--fantomes-physiques", "--speedrun", "--bots", "0", "--balade", "0", "--joueurs-min", "1"]
                if not args.accelere:
                    commande.append("--reel-quatuor")
                if mode == "relance":
                    commande.append("--relance-quatuor")
            else:
                commande += ["-s", "tests/essai_diamant.gd", "--", piste, medaille, str(cc), str(args.case), "speedrun"]
                commande.append("--fantomes-physiques")
                if not args.accelere:
                    commande.append("reel")
                if mode == "relance":
                    commande.append("relance")
                if medaille == "diamant" and not args.individuel:
                    commande.append("quatuor")
            local = dict(environnement, XDG_DATA_HOME=str(profil / nom),
                         XDG_CONFIG_HOME=str(profil / nom / "config"), XDG_CACHE_HOME=str(profil / nom / "cache"))
            resultat = subprocess.run(commande, capture_output=True, text=True, env=local, timeout=330)
            texte = resultat.stdout + resultat.stderr
            (args.sortie / (nom + ".log")).write_text(texte)
            prefixe = "QUATUOR " if args.natif else "MÉDAILLE "
            lignes = [ligne.removeprefix(prefixe) for ligne in texte.splitlines() if ligne.startswith(prefixe)]
            bilan = json.loads(lignes[-1]) if lignes else {"piste": piste, "cc": cc, "medaille": medaille,
                                                         "relance": mode == "relance", "valide": False}
            bilan["code_sortie"] = resultat.returncode
            bilan["journal"] = nom + ".log"
            if args.natif:
                bilan["medaille"] = "quatuor"
            return bilan

        cas = [(piste, cc, medaille, mode) for piste in args.pistes for cc in args.cc
               for medaille in (("quatuor",) if args.natif else ("diamant", "or") if args.avec_or else ("diamant",))
               for mode in args.modes]
        travailleurs = 1 if args.natif and not args.accelere else max(1, args.workers)
        with concurrent.futures.ThreadPoolExecutor(max_workers=travailleurs) as executant:
            for bilan in executant.map(mesurer, cas):
                resultats.append(bilan)
                temps = bilan.get("simulation_ms") if args.accelere else bilan.get("ms")
                if args.natif:
                    temps = {m: c.get("simulation_ms" if args.accelere else "ms")
                             for m, c in bilan.get("chronos", {}).items()}
                print(bilan["piste"], bilan["cc"], bilan["medaille"],
                      "relance" if bilan["relance"] else "depart", temps, bilan["valide"], flush=True)
                (args.sortie / "mesures.json").write_text(json.dumps(resultats, ensure_ascii=False, indent=2))
    return 0 if all(b.get("valide") and b.get("code_sortie") == 0 for b in resultats) else 1


if __name__ == "__main__":
    raise SystemExit(main())
