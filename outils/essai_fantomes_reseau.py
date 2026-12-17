"""Quatuor via API réelle, SQLite jetable et vrais pairs WebSocket Godot locaux."""
import argparse
import json
import os
from pathlib import Path
import socket
import sqlite3
import subprocess
import sys
import tempfile
import threading
from types import SimpleNamespace
from urllib.request import Request, urlopen

from compte_essai import compte, demander, ticket

RACINE = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(RACINE))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--pistes", nargs="+", default=["googoo", "hmigo", "blocus_2", "alpinus", "voie_lardon"])
    parser.add_argument("--sortie", type=Path, default=RACINE / "captures/fantomes-reseau")
    parser.add_argument("--projet", type=Path, default=RACINE / "goo-goo-kart")
    parser.add_argument("--repetitions", type=int, default=1)
    parser.add_argument("--cylindree", type=int, choices=(300, 500, 1000), default=1000)
    args = parser.parse_args()
    args.sortie.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="ggk-quatuor-reseau-") as dossier:
        os.environ["RUNTIME_DIRECTORY"] = dossier
        from salons import lobby

        lobby.BASE = Path(dossier) / "records.sqlite3"
        lobby.ETATS = Path(dossier)
        lobby.initialiser()
        with lobby.ServeurHTTP(("127.0.0.1", 0), lobby.API) as backend:
            threading.Thread(target=backend.serve_forever, daemon=True).start()
            session = compte(backend.server_port, "Camille")
            processus = []
            fichiers = []

            def lancer_local(commande, env):
                # L'API construit les vrais réglages de production. Seuls le pack Pi
                # et sa scène principale sont remplacés par le banc de pairs local.
                env.update(GOOGOO_PORT_ANNUAIRE=str(backend.server_port), XDG_DATA_HOME=dossier,
                           GGK_SESSION=session, GGK_TICKET=ticket(backend.server_port, session),
                           GGK_SECRET_TEST="privé" if mode == "speedrun" else "")
                with socket.socket() as reserve:
                    reserve.bind(("127.0.0.1", 0))
                    env["GGK_PORT_TEST"] = str(reserve.getsockname()[1])
                env["GGK_STATUT_TEST"] = str(Path(dossier) / "statut-test.json")
                sortie = (args.sortie / f"{piste}-{mode}-{repetition}.log").open("w")
                fichiers.append(sortie)
                jeu = subprocess.Popen(["godot", "--headless", "--audio-driver", "Dummy", "--max-fps", "90",
                                        "--path", str(args.projet), "-s", "tests/essai_fantomes_reseau.gd",
                                        *commande[commande.index("--"):]], env=env, stdout=sortie, stderr=subprocess.STDOUT)
                processus.append(jeu)
                return jeu

            lobby.subprocess = SimpleNamespace(Popen=lancer_local)
            try:
                for piste, repetition in ((p, r) for p in args.pistes for r in range(args.repetitions)):
                    for mode in ("course", "speedrun"):
                        lobby.salons.clear()
                        lobby.creations.clear()
                        with sqlite3.connect(lobby.BASE) as db:
                            db.execute("DELETE FROM records")
                            db.execute("DELETE FROM traces")
                        options = dict(nom="Quatuor réseau", mode="Course", piste=piste, cylindree=args.cylindree,
                                       max=2, bots=1, fantomes=True, pilotes_uniques=True)
                        if mode == "speedrun":
                            options.update(speedrun=True, max=1, bots=0, mot_de_passe="privé", fantomes=False)
                        requete = Request(f"http://127.0.0.1:{backend.server_port}/api/salons",
                                          data=json.dumps(options).encode(), headers={"Content-Type": "application/json"})
                        with urlopen(requete, timeout=5) as reponse:
                            assert reponse.status == 201
                            entree = json.load(reponse)
                        assert entree["fantomes"] and entree["bots"] == options["bots"]
                        jeu = processus[-1]
                        try:
                            jeu.wait(timeout=50)
                        finally:
                            if jeu.poll() is None:
                                jeu.kill()
                                jeu.wait()
                        fichiers[-1].close()
                        texte = (args.sortie / f"{piste}-{mode}-{repetition}.log").read_text()
                        print(texte, flush=True)
                        assert jeu.returncode == 0 and "ERROR:" not in texte and "QUATUOR RÉSEAU VALIDÉ" in texte
                        statut = json.loads(Path(dossier, "statut-test.json").read_text())
                        assert statut["joueurs"] == 1 and statut["bots"] == (1 if mode == "course" else 0)
                        assert statut["max"] == options["max"] and statut["fantomes"]
                        progression = demander(backend.server_port, "/api/or", jeton=session)
                        assert not progression["circuits"] and not progression["debloque"]
                        records = demander(backend.server_port, f"/api/classement?piste={piste}&cylindree={args.cylindree}", jeton=session)
                        assert [e["pseudo"] for e in records["top"]] == (["Camille"] if mode == "speedrun" else [])
            finally:
                for jeu in processus:
                    if jeu.poll() is None:
                        jeu.kill()
                        jeu.wait()
                for fichier in fichiers:
                    fichier.close()
                backend.shutdown()
    print("OK : API réelle, quatuor hors quota, arrivée tardive, relance, immunités et comptes")


if __name__ == "__main__":
    main()
