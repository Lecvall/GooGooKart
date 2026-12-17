"""Tests Godot du redémarrage avec annuaire et préférences jetables, sans import."""
import os
from pathlib import Path
import socket
import subprocess
import sys
import tempfile
import threading
import time
from compte_essai import compte, ticket

racine = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(racine))


def essai():
    with tempfile.TemporaryDirectory() as dossier:
        os.environ["RUNTIME_DIRECTORY"] = dossier
        from salons import lobby

        lobby.BASE = Path(dossier) / "speedrun.sqlite3"
        lobby.initialiser()
        classement = lobby.classement
        arrivees = []

        def reponse_differee(piste, cc, pseudo, course=None, **options):
            resultat = classement(piste, cc, pseudo, course, **options)
            if course is not None:
                arrivees.append(course)
                time.sleep(.2)  # La relance doit rejeter ce bilan devenu ancien.
            return resultat

        lobby.classement = reponse_differee
        with lobby.ThreadingHTTPServer(("127.0.0.1", 0), lobby.API) as serveur:
            threading.Thread(target=serveur.serve_forever, daemon=True).start()
            env = dict(os.environ, GOOGOO_PORT_ANNUAIRE=str(serveur.server_port),
                       GOOGOO_SPEEDRUN=lobby.JETON, XDG_DATA_HOME=dossier)
            env["GGK_SESSION"] = compte(serveur.server_port, "Relance")
            for mode in ("speedrun", "course", "bataille", "reseau"):
                env["GGK_TICKET"] = ticket(serveur.server_port, env["GGK_SESSION"])
                options = ["--mode", "course", "--piste", lobby.PISTES["googoo"][1],
                           "--cylindree", "500"] if mode != "bataille" else []
                if mode in ("speedrun", "reseau"):
                    options += ["--speedrun"]
                if mode == "reseau":
                    with socket.socket() as reserve:
                        reserve.bind(("127.0.0.1", 0))
                        env["GGK_PORT_TEST"] = str(reserve.getsockname()[1])
                script = "essai_redemarrage_reseau" if mode == "reseau" else "essai_redemarrage_speedrun"
                commande = ["godot", "--headless", "--max-fps", "60", "--audio-driver", "Dummy",
                            "--path", str(racine / "goo-goo-kart"), "-s",
                            f"tests/{script}.gd", "--", *options,
                            "--bots", "0" if mode == "reseau" else "1", "--balade", "7"]
                resultat = subprocess.run(commande, env=env, timeout=40, capture_output=True, text=True)
                sortie = resultat.stdout + resultat.stderr
                print(sortie, flush=True)
                attendu = "Redémarrage réseau :" if mode == "reseau" else "Redémarrage : OK"
                assert resultat.returncode == 0 and "ERROR:" not in sortie and attendu in sortie
                if mode == "speedrun":
                    assert len(arrivees) == 2, "Seules les deux courses terminées doivent être envoyées"
                    with lobby.comptes.connexion(lobby.BASE) as db:
                        compte_id = db.execute("SELECT id FROM comptes WHERE pseudo=?", ("Relance",)).fetchone()[0]
                    record = classement("googoo", 500, "Relance", compte_id=compte_id)["personnel"]
                    assert record["pilote"] == "hmigo"
                    assert record["temps"] == arrivees[0]["passages"][-1]
                    assert len(classement("googoo", 500, "Relance")["top"]) == 1
                    assert classement("googoo", 300, "Relance", compte_id=compte_id)["personnel"] is None
                    # Chaque mode repart avec les commandes par défaut.
                    for preferences in Path(dossier).rglob("reglages.cfg"):
                        preferences.unlink()
            serveur.shutdown()
        print("OK : Speedrun, course ordinaire et bataille ; base et préférences isolées")


if __name__ == "__main__":
    essai()
