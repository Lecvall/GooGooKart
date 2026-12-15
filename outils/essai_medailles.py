"""Mesures locales des fantômes, sans comptes ni serveur distant.

Le mode accéléré compare les pas à 60 Hz. --reel mesure aussi le chrono
monotone normal du serveur, après son décompte complet de trois secondes.
"""
import argparse
from concurrent.futures import ThreadPoolExecutor
import itertools
import json
import os
from pathlib import Path
import subprocess
import tempfile

RACINE = Path(__file__).resolve().parents[1]
PISTES = ["googoo", "hmigo", "blocus_2", "alpinus", "voie_lardon"]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--pistes", nargs="+", choices=PISTES, default=PISTES)
    parser.add_argument("--medailles", nargs="+", choices=["or", "argent", "bronze"], default=["or", "argent", "bronze"])
    parser.add_argument("--cc", nargs="+", type=int, choices=[300, 500, 1000], default=[1000])
    parser.add_argument("--cases", nargs="+", type=int, choices=[1, 2], default=[1, 2])
    parser.add_argument("--modes", nargs="+", choices=["course", "speedrun"], default=["course", "speedrun"])
    parser.add_argument("--departs", nargs="+", choices=["initial", "relance"], default=["initial", "relance"])
    parser.add_argument("--reel", action="store_true")
    parser.add_argument("--trio", action="store_true", help="Parcours natif --solo --fantomes en Speedrun, case de référence commune")
    parser.add_argument("--jobs", type=int, default=3)
    parser.add_argument("--reprendre", action="store_true", help="Réutiliser les journaux valides du même dossier")
    parser.add_argument("--ecrire-table", action="store_true", help="Écrire bots/temps_medailles.gd à partir des premiers départs réels du trio")
    parser.add_argument("--sortie", type=Path, required=True)
    args = parser.parse_args()
    if args.ecrire_table and (not args.trio or not args.reel or set(args.pistes) != set(PISTES) or "initial" not in args.departs):
        parser.error("--ecrire-table exige --trio --reel, les cinq pistes et les départs initiaux")
    args.sortie.mkdir(parents=True, exist_ok=True)
    version = subprocess.check_output(["godot", "--version"], text=True).strip()
    assert version.startswith("4.7.2."), version
    essais = list(itertools.product(args.pistes, args.medailles, args.cc, args.cases, args.modes, args.departs))
    if args.trio:
        essais = [(p, "trio", 1000, 1, "speedrun", d) for p in args.pistes for d in args.departs]

    def mesurer(essai):
        piste, medaille, cc, case, mode, depart = essai
        nom = "-".join(map(str, essai))
        journal = args.sortie / (nom + ".log")
        prefixe = "TRIO " if args.trio else "MÉDAILLE "
        if args.reprendre and journal.exists():
            texte = journal.read_text()
            lignes = [ligne[len(prefixe):] for ligne in texte.splitlines() if ligne.startswith(prefixe)]
            if lignes and "ERROR:" not in texte:
                bilan = json.loads(lignes[-1])
                if bilan.get("valide") and bilan.get("reel") == args.reel:
                    bilan.update(code=0, moteur=version, log=journal.name)
                    return bilan
        commande = ["nice", "-n", "12", "godot", "--headless", "--audio-driver", "Dummy", "--path", str(RACINE / "goo-goo-kart")]
        commande += ["--max-fps", "120"] if args.reel else ["--fixed-fps", "10"]
        if args.trio:
            commande += ["-s", "tests/essai_trio_medailles.gd", "--", "--solo", "--mode", "course", "--piste",
                         f"res://modes/course/{piste}/{piste}.tscn", "--cylindree", "1000", "--fantomes", "--speedrun", "--bots", "0", "--balade", "0", "--joueurs-min", "1"]
            if depart == "relance":
                commande += ["--relance-trio"]
            if args.reel:
                commande += ["--reel-trio"]
        else:
            commande += ["-s", "tests/essai_medailles.gd", "--", piste, medaille, str(cc), str(case), mode]
            if depart == "relance":
                commande += ["relance"]
            if args.reel:
                commande += ["reel"]
        with tempfile.TemporaryDirectory(prefix="ggk-medailles-") as temporaire:
            env = dict(os.environ, XDG_DATA_HOME=temporaire, GOOGOO_PORT_ANNUAIRE="9")
            try:
                resultat = subprocess.run(commande, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=330 if args.reel else 110)
                texte = resultat.stdout
                code = resultat.returncode
            except subprocess.TimeoutExpired as erreur:
                texte = str(erreur.stdout)
                code = 124
        journal.write_text(texte)
        lignes = [ligne[len(prefixe):] for ligne in texte.splitlines() if ligne.startswith(prefixe)]
        bilan = json.loads(lignes[-1]) if lignes else dict(zip(["piste", "medaille", "cc", "case", "mode", "depart"], essai))
        bilan.update(code=code, moteur=version, log=nom + ".log")
        bilan["valide"] = code == 0 and bool(bilan.get("valide")) and "ERROR:" not in texte
        print(f"{nom}: {bilan.get('chronos') if args.trio else bilan.get('simulation_ms')} ms simulées, chrono {bilan.get('ms')} ms, valide={bilan['valide']}", flush=True)
        return bilan

    with ThreadPoolExecutor(max_workers=args.jobs) as pool:
        bilans = list(pool.map(mesurer, essais))
    (args.sortie / "mesures.json").write_text(json.dumps(bilans, ensure_ascii=False, indent=2) + "\n")
    # Ordre vérifié pour chaque configuration où les trois pilotes sont mesurés.
    groupes = {}
    for bilan in bilans:
        if not bilan["valide"] or args.trio:
            continue
        cle = tuple(bilan[k] for k in ("piste", "cc", "case", "mode", "relance"))
        groupes.setdefault(cle, {})[bilan["medaille"]] = bilan["simulation_ms"]
    ordre = True
    for cle, temps in groupes.items():
        if all(m in temps for m in ("or", "argent", "bronze")):
            bon = temps["or"] * 1.08 < temps["argent"] and temps["argent"] * 1.08 < temps["bronze"]
            print(f"Ordre avec marges > 8 % {cle}: {temps} {bon}", flush=True)
            ordre &= bon
    if not all(b["valide"] for b in bilans) or not ordre:
        raise SystemExit(1)
    if args.ecrire_table:
        references = {b["piste"]: b for b in bilans if not b["relance"]}
        contenu = ('extends RefCounted\n'
                   '## Courses complètes du trio avec humain immobile, départ arrêté case 1\n'
                   '## (indice 0), 1000 cc, Speedrun, chrono monotone du serveur.\n'
                   '## Godot 4.7.2, 60 Hz ; voir LISEZMOI_MEDAILLES.md et mesures_medailles/trio_reel.\n'
                   '## Ces références de classement ne sont jamais lues par le pilote.\n'
                   'const TEMPS_MS := {\n')
        for medaille in ["or", "argent", "bronze"]:
            contenu += f'\t"{medaille}": {{\n'
            for piste in PISTES:
                contenu += f'\t\t"{piste}": {references[piste]["chronos"][medaille]["ms"]},\n'
            contenu += '\t},\n'
        contenu += '}\n'
        (RACINE / "goo-goo-kart/bots/temps_medailles.gd").write_text(contenu)


if __name__ == "__main__":
    main()
