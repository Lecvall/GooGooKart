"""Record humain enregistré puis revu depuis Classements, sur un annuaire jetable.

1. Un kart humain (conduit par le bot Or) court un Speedrun à 1000 cc sur googoo :
   le serveur Godot envoie le record et sa trace à l'annuaire, puis la revue la
   rejoue et retrouve les mêmes passages (tests/essai_trace_record.gd).
2. Le vrai menu ouvre Classements, lance la revue du record et revient
   (tests/essai_revue_record.gd). Fenêtré : lancer avec DISPLAY ou sous Xvfb.

    TMPDIR=/var/tmp nice -n 10 python3 outils/essai_revue_record.py
"""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import threading
from compte_essai import compte, demander, ticket

racine = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(racine))


def lancer(commande, env, delai):
    resultat = subprocess.run(commande, env=env, timeout=delai, stdout=subprocess.PIPE,
                              stderr=subprocess.STDOUT, text=True)
    print(resultat.stdout, flush=True)
    assert resultat.returncode == 0, resultat.returncode
    assert "SCRIPT ERROR" not in resultat.stdout and "ÉCHEC" not in resultat.stdout
    return resultat.stdout


def essai():
    with tempfile.TemporaryDirectory() as dossier:
        os.environ["RUNTIME_DIRECTORY"] = dossier
        from salons import lobby

        lobby.BASE = Path(dossier) / "speedrun.sqlite3"
        lobby.initialiser()
        with lobby.ThreadingHTTPServer(("127.0.0.1", 0), lobby.API) as serveur:
            threading.Thread(target=serveur.serve_forever, daemon=True).start()
            port = serveur.server_port
            env = dict(os.environ, GOOGOO_PORT_ANNUAIRE=str(port), GOOGOO_SPEEDRUN=lobby.JETON,
                       XDG_DATA_HOME=dossier, XDG_CONFIG_HOME=dossier, XDG_CACHE_HOME=dossier)
            session = compte(port, "Camille")
            sortie = Path(dossier) / "record.json"
            lancer(["godot", "--headless", "--audio-driver", "Dummy", "--path", racine / "goo-goo-kart",
                    "-s", "tests/essai_trace_record.gd", "--", "--mode", "course",
                    "--piste", lobby.PISTES["googoo"][1], "--speedrun", "--cylindree", "1000",
                    "--balade", "0", "--bots", "0"],
                   dict(env, GGK_TICKET=ticket(port, session), GGK_TRACE_SORTIE=str(sortie), GGK_VITESSE="1"), 240)
            record = json.loads(sortie.read_text())
            # Le serveur Godot a bien enregistré la trace qu'il a mesurée.
            servie = demander(port, "/api/trace?piste=googoo&cylindree=1000&pseudo=Camille")
            assert servie["trace"] == record["trace"] and servie["temps"] == record["temps"], "trace stockée"
            assert servie["passages"] == record["passages"] and servie["pilote"] == record["pilote"]
            top = demander(port, "/api/classement?piste=googoo&cylindree=1000")["top"]
            assert [(e["pseudo"], e["revue"]) for e in top] == [("Camille", True)], top
            print("OK trace enregistrée par le serveur :", len(record["trace"]), "caractères base64")
            # Même trace à 300 cc pour l'affichage du tableau sans repères, et un record sans trace.
            lobby.classement("googoo", 300, "Camille", dict(pilote=record["pilote"], passages=record["passages"],
                                                            trace=record["trace"]))
            lobby.classement("hmigo", 1000, "Lou", dict(pilote="remy", passages=[40000, 80000, 120000]))
            lancer(["godot", "--audio-driver", "Dummy", "--resolution", os.environ.get("GGK_UI_RESOLUTION", "1152x648"), "--path", racine / "goo-goo-kart",
                    "-s", "tests/essai_revue_record.gd"],
                   dict(env, GGK_API=f"http://127.0.0.1:{port}/api", GGK_TEMPS=str(record["temps"])), 420)
            serveur.shutdown()
            print("REVUE DU RECORD OK")


if __name__ == "__main__":
    essai()
