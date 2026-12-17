"""Quatuor de fantômes : création locale, raccourci privé et vrais rendus Godot."""
import argparse
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import os
from pathlib import Path
import subprocess
import tempfile
import threading
import time
from urllib.parse import urlparse

RACINE = Path(__file__).resolve().parents[1]


def essayer():
    arguments = argparse.ArgumentParser(description=__doc__)
    arguments.add_argument("--captures", type=Path, default=RACINE / "captures/fantomes")
    args = arguments.parse_args()
    creations = []

    class API(BaseHTTPRequestHandler):
        def log_message(self, *_):
            pass

        def repondre(self, donnees, statut=200):
            corps = json.dumps(donnees).encode()
            self.send_response(statut)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(corps)))
            self.end_headers()
            self.wfile.write(corps)

        def do_GET(self):
            if urlparse(self.path).path == "/api/salons":
                self.repondre([dict(nom="Défi quatuor", adresse="ws://127.0.0.1:19999", etat="attente", mode="Course",
                                    piste_id="googoo", arene="Circuit GooGoo", speedrun=True,
                                    fantomes=True, max=1, joueurs=1, cylindree=1000)])
            elif urlparse(self.path).path == "/api/classement":
                top = [dict(rang=i+1, pseudo="WWWWWWWWWWWWWWWWWWWWWWWW", pilote="dj_alpinus",
                            temps=19000+i*1500, meilleur=6000+i*500, date="2026-12-15") for i in range(10)]
                connecte = self.headers.get("Authorization") == "Bearer session-ui-locale"
                if connecte:
                    top[4]["pseudo"] = "Camille"
                self.repondre(dict(top=top, personnel=top[4] if connecte else None))
            elif urlparse(self.path).path == "/api/or":
                self.repondre(dict(circuits=["googoo"], total=5, debloque=False))
            else:
                self.repondre(dict(erreur="Route inconnue."), 404)

        def do_POST(self):
            if self.path == "/api/compte/connexion":
                self.rfile.read(int(self.headers["Content-Length"]))
                return self.repondre(dict(pseudo="Camille", jeton="session-ui-locale", expiration=int(time.time()) + 600))
            if self.path == "/api/compte/deconnexion":
                self.rfile.read(int(self.headers["Content-Length"]))
                return self.repondre({})
            assert self.path == "/api/salons", self.path
            data = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
            creations.append(data)
            self.repondre(dict(adresse="ws://127.0.0.1:19999", mode="Course", fantomes=data["fantomes"]), 201)

    args.captures.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="ggk-quatuor-") as temporaire:
        with ThreadingHTTPServer(("127.0.0.1", 0), API) as serveur:
            fil = threading.Thread(target=serveur.serve_forever, daemon=True)
            fil.start()
            env = dict(os.environ, XDG_DATA_HOME=temporaire, XDG_CONFIG_HOME=temporaire, XDG_CACHE_HOME=temporaire, GGK_UI_URL=f"http://127.0.0.1:{serveur.server_port}/api/salons",
                       GGK_UI_CAPTURES=str(args.captures.resolve()))
            commande = ["godot", "--resolution", "1152x648", "--max-fps", "60", "--audio-driver", "Dummy",
                        "--path", str(RACINE / "goo-goo-kart"), "-s", "tests/essai_fantomes_ui.gd"]
            resultat = subprocess.run(commande, env=env, timeout=240, capture_output=True, text=True)
            print(resultat.stdout, resultat.stderr, sep="", end="")
            assert resultat.returncode == 0 and "ERROR:" not in resultat.stderr
            assert "QUATUOR UI OK" in resultat.stdout
            assert len(creations) == 4, creations
            assert [d["fantomes"] for d in creations] == [False, True, True, True]
            assert [d["max"] for d in creations] == [2,2,2,1]
            assert all(d["bots"] == 0 for d in creations)
            assert all("bot_medaille" not in d and "bot_or" not in d for d in creations)
            assert creations[2]["speedrun"] and creations[3]["speedrun"]
            print("HTTP local : Course avec et sans fantômes, Speedrun et privé max=1 ; zéro bot ordinaire ajouté et aucune place augmentée.")
            serveur.shutdown()
            fil.join()


if __name__ == "__main__":
    essayer()
