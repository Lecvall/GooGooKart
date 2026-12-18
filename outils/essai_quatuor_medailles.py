"""Banc isolé des quatre vrais fantômes, sans publication de temps ni score.

Par défaut : 5 circuits × 300/500/1000 cc × premier départ/relance, accélérés.
--reel --cc 1000 prépare le catalogue final, après stabilisation des pilotes.
--extraire-depuis mesures.json extrait seulement 20 références réelles valides,
vers references_1000cc_initial.json ; aucune table du jeu n'est écrite.
Le banc trio et son interface historique restent indépendants.
"""

import argparse
from contextlib import contextmanager
from datetime import datetime, timezone
import fcntl
import hashlib
import itertools
import json
import os
from pathlib import Path
import shutil
import signal
import subprocess
import tempfile

RACINE = Path(__file__).resolve().parents[1]
PISTES = ("googoo", "hmigo", "blocus_2", "alpinus", "voie_lardon")
MEDAILLES = ("diamant", "or", "argent", "bronze")


def empreintes(projet):
    return {str(p.relative_to(projet)): hashlib.sha256(p.read_bytes()).hexdigest()
            for p in sorted(projet.rglob("*")) if p.is_file()
            and ".godot" not in p.relative_to(projet).parts}


def environnement(profil):
    profil.mkdir(parents=True, exist_ok=True)
    return dict(os.environ, XDG_DATA_HOME=str(profil / "data"),
                XDG_CONFIG_HOME=str(profil / "config"), XDG_CACHE_HOME=str(profil / "cache"),
                GOOGOO_PORT_ANNUAIRE="9", GOOGOO_SPEEDRUN="", GOOGOO_SECRET_CLIENT="",
                GODOT_SILENCE_ROOT_WARNING="1")


@contextmanager
def verrou_mesure():
    # Tous les lancements de ce banc, imports compris, partagent ce verrou.
    with open(Path(tempfile.gettempdir()) / "googookart-quatuor-mesure.lock", "a") as verrou:
        fcntl.flock(verrou, fcntl.LOCK_EX)
        yield


def executer(commande, profil, timeout):
    """Arrêter aussi les éventuels enfants en cas de timeout, audio toujours Dummy."""
    with subprocess.Popen(commande, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                          text=True, env=environnement(profil), start_new_session=True) as processus:
        try:
            texte, _ = processus.communicate(timeout=timeout)
            return processus.returncode, texte
        except subprocess.TimeoutExpired:
            os.killpg(processus.pid, signal.SIGKILL)
            texte, _ = processus.communicate()
            return 124, texte + "\nBANC TIMEOUT\n"


def commande_mesure(godot, projet, piste, cc, depart, reel):
    commande = ["nice", "-n", "15", godot, "--headless", "--audio-driver", "Dummy", "--path", str(projet)]
    commande += ["--max-fps", "120"] if reel else ["--fixed-fps", "10"]
    commande += ["-s", "tests/essai_quatuor_medailles.gd", "--", "--solo", "--mode", "course",
                 "--piste", f"res://modes/course/{piste}/{piste}.tscn", "--cylindree", str(cc),
                 "--fantomes", "--speedrun", "--bots", "0", "--balade", "0", "--joueurs-min", "1"]
    if depart == "relance":
        commande.append("--relance-quatuor")
    if reel:
        commande.append("--reel-quatuor")
    return commande


def lire_bilan(texte, code, piste, cc, depart, reel):
    bilan = {"piste": piste, "cc": cc, "relance": depart == "relance", "reel": reel,
             "valide": False, "erreurs": []}
    lignes = [l.removeprefix("QUATUOR ") for l in texte.splitlines() if l.startswith("QUATUOR ")]
    try:
        if lignes:
            bilan.update(json.loads(lignes[-1]))
        else:
            bilan["erreurs"].append("bilan QUATUOR absent")
    except (ValueError, TypeError):
        bilan["erreurs"].append("bilan QUATUOR illisible")
    if "ERROR:" in texte or "SCRIPT ERROR" in texte:
        bilan["erreurs"].append("erreur Godot : voir journal")
    if code:
        bilan["erreurs"].append(f"code sortie {code}")
    bilan["code"] = code
    bilan["valide"] = bool(bilan["valide"]) and not bilan["erreurs"]
    return bilan


def extraire_references(bilans, pistes=PISTES):
    references = {}
    for piste in pistes:
        candidats = [b for b in bilans if b.get("piste") == piste and b.get("cc") == 1000
                     and b.get("reel") is True and b.get("relance") is False]
        if len(candidats) != 1 or not candidats[0].get("valide") or candidats[0].get("code") != 0:
            raise ValueError(f"Premier départ réel 1000 cc unique et valide manquant : {piste}")
        bilan = candidats[0]
        if set(bilan.get("chronos", {})) != set(MEDAILLES):
            raise ValueError(f"Quatre arrivées requises : {piste}")
        for medaille in MEDAILLES:
            chrono = bilan["chronos"][medaille]["ms"]
            if not isinstance(chrono, int) or isinstance(chrono, bool) or chrono <= 0:
                raise ValueError(f"Chrono invalide : {piste}/{medaille}")
            references.setdefault(medaille, {})[piste] = chrono
        if not all(bilan["chronos"][a]["ms"] < bilan["chronos"][b]["ms"]
                   for a, b in zip(MEDAILLES, MEDAILLES[1:])):
            raise ValueError(f"Ordre inversé : {piste}")
    return {"statut": "candidats à la validation, sans publication", "horloge": "serveur monotone réel",
            "cc": 1000, "depart": "initial", "references_ms": references}


def ecrire_json(chemin, objet):
    chemin.write_text(json.dumps(objet, ensure_ascii=False, indent=2) + "\n")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--projet", type=Path, default=RACINE / "goo-goo-kart")
    parser.add_argument("--sortie", type=Path, required=True)
    parser.add_argument("--pistes", nargs="+", choices=(*PISTES, "aleatoire", "empire"), default=PISTES)
    parser.add_argument("--cc", nargs="+", type=int, choices=(300, 500, 1000), default=(300, 500, 1000))
    parser.add_argument("--departs", nargs="+", choices=("initial", "relance"), default=("initial", "relance"))
    parser.add_argument("--reel", action="store_true", help="Décompte complet et horloge serveur sans accélération")
    parser.add_argument("--jobs", type=int, choices=(1,), default=1, help="Un seul Godot de mesure autorisé")
    parser.add_argument("--godot", default="godot")
    parser.add_argument("--extraire-depuis", type=Path, help="Extraire les 20 références d'une mesure existante, sans lancer Godot")
    parser.add_argument("--conserver-copie", action="store_true", help="Garder projet et profils isolés dans le dossier de sortie")
    args = parser.parse_args()
    args.sortie = args.sortie.resolve()
    args.projet = args.projet.resolve()
    if args.sortie == args.projet or args.projet in args.sortie.parents:
        parser.error("Le dossier de sortie doit être extérieur au projet Godot source")
    args.sortie.mkdir(parents=True, exist_ok=True)
    if args.extraire_depuis:
        try:
            references = extraire_references(json.loads(args.extraire_depuis.read_text()), args.pistes)
        except (ValueError, KeyError) as erreur:
            parser.error(str(erreur))
        references["mesures_source"] = str(args.extraire_depuis.resolve())
        ecrire_json(args.sortie / "references_1000cc_initial.json", references)
        return 0
    temporaire = None
    if args.conserver_copie:
        espace = args.sortie / "isolation"
        espace.mkdir(exist_ok=False)
    else:
        temporaire = tempfile.TemporaryDirectory(prefix="ggk-quatuor-")
        espace = Path(temporaire.name)
    bilans = []
    try:
        with verrou_mesure():
            copie = espace / "projet"
            avant = empreintes(args.projet)
            shutil.copytree(args.projet, copie, ignore=shutil.ignore_patterns(".godot"))
            copie_hash = empreintes(copie)
            apres = empreintes(args.projet)
            if avant != copie_hash or copie_hash != apres:
                raise RuntimeError("Des fichiers ont changé pendant la copie ; relancer pour un instantané cohérent")
            profil = espace / "profils"
            code, version = executer([args.godot, "--headless", "--audio-driver", "Dummy", "--version"], profil / "version", 30)
            if code:
                raise RuntimeError(version)
            manifeste = {"date_utc": datetime.now(timezone.utc).isoformat(), "source": str(args.projet),
                         "copie": str(copie), "copie_conservee": args.conserver_copie, "moteur": version.strip(),
                         "reel": args.reel, "cc": args.cc, "pistes": args.pistes, "departs": args.departs,
                         "sha256": copie_hash, "commandes": []}
            ecrire_json(args.sortie / "manifeste.json", manifeste)
            code, texte = executer(["nice", "-n", "15", args.godot, "--headless", "--audio-driver", "Dummy", "--path", str(copie),
                                    "--editor", "--import", "--quit"], profil / "import", 300)
            (args.sortie / "imports.log").write_text(texte)
            if not code and ("SCRIPT ERROR" in texte or "ERROR:" in texte):
                # Sur une copie sans cache, les thèmes peuvent être ouverts avant
                # l'import des polices. Garder la preuve, puis vérifier à cache chaud.
                (args.sortie / "imports-bootstrap.log").write_text(texte)
                code, texte = executer(["nice", "-n", "15", args.godot, "--headless", "--audio-driver", "Dummy", "--path", str(copie),
                                        "--editor", "--import", "--quit"], profil / "import", 300)
                (args.sortie / "imports.log").write_text(texte)
            if code or "SCRIPT ERROR" in texte or "ERROR:" in texte:
                raise RuntimeError("Échec de l'import isolé : voir imports.log")
            for piste, cc, depart in itertools.product(args.pistes, args.cc, args.departs):
                nom = f"{piste}-quatuor-{cc}-{depart}"
                commande = commande_mesure(args.godot, copie, piste, cc, depart, args.reel)
                manifeste["commandes"].append(commande)
                ecrire_json(args.sortie / "manifeste.json", manifeste)
                code, texte = executer(commande, profil / nom, 360 if args.reel else 180)
                (args.sortie / (nom + ".log")).write_text(texte)
                bilan = lire_bilan(texte, code, piste, cc, depart, args.reel)
                bilan.update(log=nom + ".log", moteur=version.strip())
                bilans.append(bilan)
                ecrire_json(args.sortie / "mesures.json", bilans)
                print(f"{nom}: valide={bilan['valide']} erreurs={bilan['erreurs']}", flush=True)
            fin_hash = empreintes(args.projet)
            manifeste["fichiers_source_modifies_pendant_mesures"] = sorted(
                p for p in set(fin_hash) | set(copie_hash) if fin_hash.get(p) != copie_hash.get(p))
            manifeste["source_modifiee_pendant_mesures"] = fin_hash != copie_hash
            ecrire_json(args.sortie / "manifeste.json", manifeste)
    finally:
        if temporaire:
            temporaire.cleanup()
    return 0 if bilans and all(b["valide"] for b in bilans) else 1


if __name__ == "__main__":
    raise SystemExit(main())
