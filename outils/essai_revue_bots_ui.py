"""Parcours depuis le vrai menu sur cinq circuits, invité puis compte local.

Exécuter depuis une copie importée du projet sous Xvfb ou dans un affichage.
Par défaut la relance est vérifiée depuis la pause. --bilan attend les arrivées.
"""
import argparse
from concurrent.futures import ThreadPoolExecutor
from itertools import product
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import threading

from compte_essai import demander

RACINE = Path(__file__).resolve().parents[1]
PISTES = ("googoo", "hmigo", "blocus_2", "alpinus", "voie_lardon")
MEDAILLES = ("diamant", "or", "argent", "bronze")


def essai():
    arguments = argparse.ArgumentParser(description=__doc__)
    arguments.add_argument("--captures", type=Path, required=True)
    arguments.add_argument("--piste", choices=PISTES, action="append")
    arguments.add_argument("--bilan", action="store_true")
    arguments.add_argument("--jobs", type=int, default=1)
    args = arguments.parse_args()
    args.captures.mkdir(parents=True, exist_ok=True)
    sys.path.insert(0, str(RACINE))

    with tempfile.TemporaryDirectory(prefix="ggk-revue-bots-") as temporaire:
        os.environ["RUNTIME_DIRECTORY"] = temporaire
        from salons import lobby

        lobby.BASE = Path(temporaire) / "speedrun.sqlite3"
        lobby.initialiser()
        with lobby.ThreadingHTTPServer(("127.0.0.1", 0), lobby.API) as serveur:
            threading.Thread(target=serveur.serve_forever, daemon=True).start()
            port = serveur.server_port
            demander(port, "/api/compte/inscription", {"pseudo": "Camille", "mot_de_passe": "MotDePasseLocal12"})

            def verifier(scenario):
                i, (piste, connecte) = scenario
                etat = "connecte" if connecte else "invite"
                destination = args.captures / piste / etat
                destination.mkdir(parents=True, exist_ok=True)
                profil = Path(temporaire) / f"profil-{i}"
                env = dict(os.environ, XDG_DATA_HOME=str(profil), XDG_CONFIG_HOME=str(profil),
                           XDG_CACHE_HOME=str(profil), GOOGOO_PORT_ANNUAIRE=str(port),
                           GGK_UI_URL=f"http://127.0.0.1:{port}/api/salons",
                           GGK_UI_CAPTURES=str(destination.resolve()), GGK_UI_CONNECTE="1" if connecte else "",
                           GGK_UI_PARCOURS="" if args.bilan else "1")
                taille = "1152x648" if connecte else "640x360"
                commande = ["godot", "--audio-driver", "Dummy", "--resolution", taille, "--max-fps", "60",
                            "--path", str(RACINE / "goo-goo-kart"), "-s", "tests/essai_revue.gd", "--",
                            piste, "4" if args.bilan else "2", MEDAILLES[i % len(MEDAILLES)]]
                journal = destination / "essai.log"
                with journal.open("w") as sortie:
                    try:
                        resultat = subprocess.run(commande, env=env, stdout=sortie, stderr=subprocess.STDOUT,
                                                  timeout=420 if args.bilan else 200)
                        reussi = resultat.returncode == 0
                    except subprocess.TimeoutExpired:
                        reussi = False
                contenu = journal.read_text()
                reussi &= "REVUE OK" in contenu and "ERROR:" not in contenu
                print(f"{piste} {etat} {taille} : {'OK' if reussi else 'ÉCHEC'}", flush=True)
                return None if reussi else f"{piste}/{etat}"

            scenarios = enumerate(product(args.piste or PISTES, (False, True)))
            with ThreadPoolExecutor(max_workers=args.jobs) as pool:
                echecs = [echec for echec in pool.map(verifier, scenarios) if echec]
            serveur.shutdown()
            if echecs:
                raise SystemExit("Échecs : " + ", ".join(echecs))


if __name__ == "__main__":
    essai()
