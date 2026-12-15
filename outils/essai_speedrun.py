"""Course locale Godot et vrai service HTTP, sans toucher aux records du Pi."""
import json
import os
from pathlib import Path
import socket
import subprocess
import sys
import tempfile
import threading
import time
from unittest.mock import Mock
from compte_essai import compte, demander, ticket

racine = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(racine))


def essai():
    with tempfile.TemporaryDirectory() as dossier:
        os.environ["RUNTIME_DIRECTORY"] = dossier
        from salons import lobby

        lobby.BASE = Path(dossier) / "speedrun.sqlite3"
        lobby.initialiser()
        # Vérifier la création rapide sans lancer un second moteur en parallèle.
        # Seul le démarrage du nouveau processus est simulé.
        def demarrer(arguments, env):
            statut = Path(arguments[arguments.index("--statut") + 1])
            statut.write_text(json.dumps(dict(horodatage=time.time(), joueurs=0, etat="attente")))
            return Mock()

        lobby.subprocess = Mock()
        lobby.subprocess.Popen.side_effect = demarrer
        with lobby.ThreadingHTTPServer(("127.0.0.1", 0), lobby.API) as serveur:
            threading.Thread(target=serveur.serve_forever, daemon=True).start()
            env = dict(os.environ, GOOGOO_PORT_ANNUAIRE=str(serveur.server_port),
                       GOOGOO_SPEEDRUN=lobby.JETON, XDG_DATA_HOME=dossier)
            vue = ["--resolution", "1152x648"] if env.get("GGK_CAPTURES") else ["--headless"]

            session = compte(serveur.server_port, "Camille")
            env["GGK_SESSION"] = session
            if "--or" in sys.argv:
                for n, piste in enumerate(lobby.PISTES, 1):
                    env["GGK_TICKET"] = ticket(serveur.server_port, session)
                    env["GGK_ETAPE"] = str(n)
                    affichage = vue if n in (2, len(lobby.PISTES)) else ["--headless"]
                    commande = ["godot", *affichage, "--max-fps", "60", "--audio-driver", "Dummy", "--path", racine / "goo-goo-kart",
                                "-s", "tests/essai_or.gd", "--", "--mode", "course", "--piste", lobby.PISTES[piste][1],
                                "--cylindree", "1000", "--bots", "0", "--fantomes", "--balade", "0"]
                    resultat = subprocess.run(commande, env=env, timeout=120, stdout=subprocess.PIPE,
                                              stderr=subprocess.STDOUT, text=True)
                    print(resultat.stdout, flush=True)
                    assert resultat.returncode == 0 and "ERROR:" not in resultat.stdout and "Défi or validé" in resultat.stdout
                    assert lobby.progression("Camille")["debloque"] == (n == len(lobby.PISTES))
                with socket.socket() as reserve:
                    reserve.bind(("127.0.0.1", 0))
                    env["GGK_PORT_TEST"] = str(reserve.getsockname()[1])
                commande = ["godot", "--headless", "--audio-driver", "Dummy", "--path", racine / "goo-goo-kart",
                            "-s", "tests/essai_or_reseau.gd", "--", "--mode", "course", "--piste", lobby.PISTES["googoo"][1],
                            "--cylindree", "1000", "--bots", "0", "--fantomes", "--balade", "0"]
                env["GGK_TICKET"] = ticket(serveur.server_port, session)
                resultat = subprocess.run(commande, env=env, timeout=40, stdout=subprocess.PIPE,
                                          stderr=subprocess.STDOUT, text=True)
                print(resultat.stdout, flush=True)
                assert resultat.returncode == 0 and "ERROR:" not in resultat.stdout
                assert not lobby.progression("Inconnu")["circuits"]
                serveur.shutdown()
                return
            for piste, (_, scene) in lobby.PISTES.items():
                env["GGK_TICKET"] = ticket(serveur.server_port, session)
                if env.get("GGK_CAPTURES"):
                    # Données de démonstration limitées à la base jetable des captures.
                    for i, nom in enumerate(["Sam", "Malo", "Nina", "Inès", "Alex", "Lou", "Samir", "Anna", "Eli"]):
                        tour = 35250 + 457*i
                        lobby.classement(piste, 300, nom, dict(pilote=["googoo", "remy", "carbo"][i%3],
                                                               passages=[tour+100, 2*tour+100, 3*tour+307]))
                bots = ["--bots", "0"] if env.get("GGK_CAPTURES") else ["--bots", "2", "--bot-or"]
                commande = ["godot", *vue, "--audio-driver", "Dummy", "--path", racine / "goo-goo-kart",
                            "-s", "tests/essai_speedrun.gd", "--", "--mode", "course", "--piste", scene,
                            "--speedrun", *bots, "--balade", "0"]
                resultat = subprocess.run(commande, env=env, timeout=60, stdout=subprocess.PIPE,
                                          stderr=subprocess.STDOUT, text=True)
                print(resultat.stdout, flush=True)
                assert resultat.returncode == 0 and "ERROR:" not in resultat.stdout
                route = f"/api/classement?piste={piste}&cylindree=300&pseudo=Usurpation"
                assert demander(serveur.server_port, route)["personnel"] is None
                donnees = demander(serveur.server_port, route, jeton=session)
                if not env.get("GGK_CAPTURES"):
                    assert [e["pseudo"] for e in donnees["top"]] == ["Camille"]
                record = donnees["personnel"]
                assert record["pilote"] == "hmigo" and record["temps"] == record["passages"][-1]
                assert 0 < record["meilleur"] <= record["temps"]
                arguments = lobby.subprocess.Popen.call_args.args[0]
                assert "--speedrun" in arguments and "--bot-or" not in arguments
                assert arguments[arguments.index("--bots")+1] == "0"
                assert arguments[arguments.index("--joueurs-max")+1] == "1"
                assert "GOOGOO_EMPREINTE" in lobby.subprocess.Popen.call_args.kwargs["env"]
                print("OK", piste, "• replacement valide, bots et déconnexion exclus, accès privé prêt")
                if env.get("GGK_CAPTURES"):
                    break
                invite = dict(env, GGK_TICKET="", GGK_SESSION="")
                resultat = subprocess.run(commande, env=invite, timeout=60, capture_output=True, text=True)
                sortie = resultat.stdout + resultat.stderr
                print(sortie, flush=True)
                assert resultat.returncode == 0 and "ERROR:" not in sortie
                assert "Speedrun invité terminé" in sortie
                assert demander(serveur.server_port, route, jeton=session) == donnees
            serveur.shutdown()


if __name__ == "__main__":
    essai()
